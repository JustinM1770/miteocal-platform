import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../nucleo/servicios/conexion.dart';
import '../nucleo/servicios/push.dart';
import 'modelos/agua.dart';
import 'modelos/aviso.dart';
import 'modelos/colonia.dart';
import 'modelos/contacto.dart';
import 'modelos/contenido.dart';
import 'modelos/encuesta.dart';
import 'modelos/municipio.dart';
import 'modelos/noticia.dart';
import 'modelos/pedido.dart';
import 'modelos/perfil.dart';
import 'modelos/propuesta.dart';
import 'modelos/regalo.dart';
import 'modelos/reporte.dart';
import 'repositorio.dart';
import 'catalogo_tiendas.dart';
import 'qboard.dart';
import 'repositorio_demo.dart';
import 'simulador_camion.dart';

/// Toda consulta parte de municipios/{municipioId}. Una consulta sin
/// municipio es una fuga de datos entre clientes — checklist de PRs,
/// seccion 8 del documento de arquitectura.
class RepositorioFirestore implements Repositorio {
  RepositorioFirestore({
    FirebaseFirestore? bd,
    String id = municipioId,
    Future<String> Function()? uidDeSesion,
  }) : _bd = bd ?? FirebaseFirestore.instance,
       _id = id,
       _sesionDePrueba = uidDeSesion != null,
       _uidDeSesion = uidDeSesion ?? _sesionAnonima;

  /// true cuando las pruebas ponen el uid: no se toca Firebase Auth.
  final bool _sesionDePrueba;

  /// uid con el que se firman las escrituras del vecino (reportes). Las
  /// reglas exigen que el campo `uid` sea el del usuario con sesion; el vecino
  /// entra con sesion anonima de Firebase, que se conserva en el telefono.
  final Future<String> Function() _uidDeSesion;

  static Future<String> _sesionAnonima() async {
    final auth = FirebaseAuth.instance;
    final actual = auth.currentUser;
    if (actual != null) return actual.uid;
    try {
      final cred = await auth.signInAnonymously();
      return cred.user!.uid;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'operation-not-allowed') {
        throw StateError(
          'Falta habilitar el acceso anonimo en Firebase Authentication.',
        );
      }
      rethrow;
    }
  }

  final FirebaseFirestore _bd;
  String _id;
  String get id => _id;

  @override
  void cambiarMunicipio(String nuevoId) {
    _id = nuevoId;
  }

  @override
  Future<List<Municipio>> municipiosDisponibles() async {
    try {
      final q = await _bd.collection('municipios').get();
      if (q.docs.isNotEmpty) {
        return q.docs.map((d) => Municipio.desdeMapa(d.id, d.data())).toList();
      }
    } catch (_) {}
    return const [
      Municipio(
        id: 'teocaltiche',
        nombre: 'Teocaltiche',
        estado: 'Jalisco',
        activo: true,
        modulos: {
          'agua': true,
          'noticias': true,
          'reportes': true,
          'basura': true,
          'feria': true,
          'cierres': true,
          'escuelas': true,
          'paisanos': true,
          'comercio': true,
        },
        tema: TemaMunicipio(
          primary: Color(0xFF1552E0),
          primarySoft: Color(0xFFEDF2FE),
          success: Color(0xFF12A150),
          danger: Color(0xFFD93A3A),
        ),
      ),
    ];
  }

  DocumentReference<Map<String, dynamic>> get _raiz =>
      _bd.collection('municipios').doc(id);

  /// El municipio es legible sin sesion: la app necesita nombre, escudo y
  /// tema antes de que nadie se registre.
  @override
  Stream<Municipio?> municipio() {
    return _raiz.snapshots().map(
      (s) => s.exists ? Municipio.desdeMapa(s.id, s.data()!) : null,
    );
  }

  @override
  Stream<EstadoAgua?> aguaDeHoy({Colonia? colonia}) {
    return _raiz.collection('agua').doc(hoy()).snapshots().map((s) {
      if (!s.exists) return null;
      final d = s.data()!;
      Map<String, dynamic>? de(String campo, String? clave) {
        final m = d[campo];
        if (clave == null || m is! Map || m[clave] is! Map) return null;
        return Map<String, dynamic>.from(m[clave] as Map);
      }

      // Lo de su colonia gana a lo de su pozo, y eso a lo general
      return EstadoAgua.desdeMapa({
        ...d,
        ...?de('pozos', colonia?.pozo.isEmpty ?? true ? null : colonia!.pozo),
        ...?de('colonias', colonia?.nombre),
      });
    });
  }

  Future<List<Map<String, dynamic>>> _lista(String doc) async {
    final s = await _raiz.collection('config').doc(doc).get();
    final lista = (s.data()?['lista'] as List?) ?? const [];
    return lista
        .whereType<Map>()
        .map((m) => m.cast<String, dynamic>())
        .toList();
  }

  @override
  Future<List<Colonia>> colonias() async =>
      (await _lista('colonias')).map(Colonia.desdeMapa).toList();

  @override
  Future<List<ContactoEmergencia>> emergencias() async =>
      (await _lista('emergencias')).map(ContactoEmergencia.desdeMapa).toList();

  /// Publicaciones públicas ya visibles, de la más nueva a la más vieja. Las
  /// reglas solo dejan leer esas, así que la consulta pide exactamente eso
  /// (índice canal + publicarEn).
  Query<Map<String, dynamic>> _visibles({DateTime? desde, int max = 60}) {
    var q = _raiz
        .collection('publicaciones')
        .where('canal', isEqualTo: 'publico')
        .where('publicarEn', isLessThanOrEqualTo: Timestamp.now());
    if (desde != null) {
      q = q.where('publicarEn', isGreaterThan: Timestamp.fromDate(desde));
    }
    return q.orderBy('publicarEn', descending: true).limit(max);
  }

  /// La regla exige `publicarEn <= ahora`, y un listener fija ese «ahora» al
  /// abrirse: lo publicado después nunca entraría. Por eso se vuelve a
  /// consultar cada pocos segundos, pero solo lo nuevo: releer todo gastaba
  /// la cuota gratuita de Firestore en un rato.
  @override
  Stream<List<Aviso>> avisos() {
    late final StreamController<List<Aviso>> c;
    Timer? reloj;
    final vistos = <String, Map<String, dynamic>>{};
    DateTime? ultima;
    var ocupado = false;

    Future<void> consultar() async {
      if (ocupado) return;
      ocupado = true;
      try {
        // Dos minutos de margen por si el reloj del panel va atrasado
        final q = await _visibles(
          desde: ultima?.subtract(const Duration(minutes: 2)),
        ).get();
        for (final d in q.docs) {
          vistos[d.id] = d.data();
          final f = (d.data()['publicarEn'] as Timestamp?)?.toDate();
          if (f != null && (ultima == null || f.isAfter(ultima!))) ultima = f;
        }
        final ahora = DateTime.now();
        if (c.isClosed) return;
        final avisos = [
          for (final MapEntry(:key, :value) in vistos.entries)
            if (Aviso.desdeMapa(key, value) case final a?)
              if (a.vigenteEn(ahora)) a,
        ]..sort((a, b) => b.publicadoEn.compareTo(a.publicadoEn));
        c.add(avisos);
      } on FirebaseException catch (e) {
        if (!c.isClosed) c.addError(e);
      } finally {
        ocupado = false;
      }
    }

    c = StreamController<List<Aviso>>(
      onListen: () {
        consultar();
        reloj = Timer.periodic(const Duration(seconds: 10), (_) => consultar());
      },
      onCancel: () => reloj?.cancel(),
    );
    return c.stream;
  }

  @override
  Stream<List<Noticia>> noticias({int max = 10}) {
    return _raiz
        .collection('noticias')
        .orderBy('publicadaEn', descending: true)
        .limit(max)
        .snapshots()
        .map(
          (q) => q.docs.map((d) => Noticia.desdeMapa(d.id, d.data())).toList(),
        );
  }

  /// Escribe con la forma que lee el panel (normalizarReporte en
  /// panel_nodex/lib/datos.ts). Las reglas exigen `uid` == usuario con sesion
  /// y `estado` == 'recibido'.
  ///
  /// El vecino no necesita el claim `municipioId`: las reglas aceptan una
  /// sesion anonima siempre que el municipio exista.
  @override
  Future<Reporte> enviarReporte(NuevoReporte nuevo, Perfil autor) async {
    // Sin señal sale de la copia del teléfono; si ni eso hay, prefijo genérico
    final mun = await _raiz.get().then<DocumentSnapshot<Map<String, dynamic>>?>(
      (d) => d,
      onError: (_) => null,
    );
    final prefijo = mun != null && mun.exists
        ? Municipio.desdeMapa(mun.id, mun.data()!).prefijoFolio
        : 'MUN';
    final folio = '$prefijo-${1000 + Random().nextInt(9000)}';
    final colonias = await this.colonias();
    final colonia = colonias.where((c) => c.id == nuevo.coloniaId).firstOrNull;
    final uid = await _uidDeSesion();
    final foto = nuevo.fotoJpeg == null
        ? null
        : await _subirFoto(uid, folio, nuevo.fotoJpeg!);

    // Sin señal Firestore guarda el reporte en el teléfono y lo manda solo
    // al volver la señal; esperar a que el servidor confirme dejaría al
    // vecino viendo la ruedita. Por eso se espera un rato y nada más.
    final ref = _raiz.collection('reportes').doc();
    final escritura = ref.set({
      'folio': folio,
      'uid': uid,
      'nombre': autor.nombre,
      'telefono': autor.telefono,
      'tipo': nuevo.tipo.name,
      'descripcion': nuevo.descripcion,
      'colonia': colonia?.nombre ?? nuevo.coloniaId,
      'direccion': autor.direccion,
      if (nuevo.lat != null && nuevo.lng != null)
        'geo': GeoPoint(nuevo.lat!, nuevo.lng!),
      'foto': ?foto,
      'estado': 'recibido',
      'historial': <Map<String, dynamic>>[],
      'creadoEn': FieldValue.serverTimestamp(),
    });
    // Un rechazo del servidor (reglas) sí debe llegar al vecino
    final rechazo = Completer<Object?>();
    unawaited(escritura.then((_) => null, onError: (Object e) => e).then((e) {
      if (!rechazo.isCompleted) rechazo.complete(e);
    }));
    final error = await rechazo.future.timeout(
      const Duration(seconds: 12),
      onTimeout: () => null, // sin señal: queda en cola
    );
    if (error != null) throw error;

    return Reporte(
      id: ref.id,
      folio: folio,
      tipo: nuevo.tipo,
      colonia: colonia?.nombre ?? nuevo.coloniaId,
      estado: 'recibido',
      creadoEn: DateTime.now(),
      descripcion: nuevo.descripcion,
      foto: nuevo.fotoJpeg == null ? null : Uint8List.fromList(nuevo.fotoJpeg!),
    );
  }

  /// Sube la foto a Storage (municipios/{mid}/reportes/{uid}/{folio}.jpg) y
  /// regresa su URL, que el panel pinta tal cual. Si Storage falla (sin
  /// señal estable, reglas sin publicar), la foto va dentro del reporte como
  /// antes: mejor un documento más pesado que perder la foto.
  Future<String> _subirFoto(String uid, String folio, List<int> jpeg) async {
    final bytes = Uint8List.fromList(jpeg);
    if (!_sesionDePrueba && Conexion.instancia.enLinea.value) {
      try {
        final ref = FirebaseStorage.instance.ref(
          'municipios/$_id/reportes/$uid/$folio.jpg',
        );
        await ref
            .putData(bytes, SettableMetadata(contentType: 'image/jpeg'))
            .timeout(const Duration(seconds: 30));
        return await ref.getDownloadURL();
      } catch (_) {}
    }
    return 'data:image/jpeg;base64,${base64Encode(bytes)}';
  }

  /// uid con sesión en este momento, y cada vez que cambia. Solo mira: abrir
  /// «Mis reportes» no crea una sesión.
  Stream<String?> get _uids => _sesionDePrueba
      ? Stream.fromFuture(_uidDeSesion())
      : FirebaseAuth.instance.authStateChanges().map((u) => u?.uid);

  Query<Map<String, dynamic>> _reportesDe(String uid) =>
      _raiz.collection('reportes').where('uid', isEqualTo: uid);

  Query<Map<String, dynamic>> _propuestasDe(String uid) =>
      _raiz.collection('propuestas').where('uid', isEqualTo: uid);

  /// Lo que envió quien tiene la sesión; vacío si todavía no hay.
  Stream<List<T>> _delVecino<T>(
    Query<Map<String, dynamic>> Function(String uid) consultaDe,
    List<T> Function(QuerySnapshot<Map<String, dynamic>>) leer,
  ) {
    late final StreamController<List<T>> salida;
    StreamSubscription<String?>? sesion;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? consulta;

    salida = StreamController(
      onListen: () {
        sesion = _uids.distinct().listen((uid) {
          consulta?.cancel();
          consulta = null;
          if (uid == null) {
            salida.add(const []);
            return;
          }
          consulta = consultaDe(uid).snapshots().listen(
            (q) => salida.add(leer(q)),
            onError: salida.addError,
          );
        }, onError: salida.addError);
      },
      onCancel: () async {
        await sesion?.cancel();
        await consulta?.cancel();
      },
    );
    return salida.stream;
  }

  // Se ordena aquí para no pedir un índice compuesto
  @override
  Stream<List<Reporte>> misReportes() => _delVecino(
    _reportesDe,
    (q) =>
        q.docs.map((d) => Reporte.desdeMapa(d.id, d.data())).toList()
          ..sort((a, b) => b.creadoEn.compareTo(a.creadoEn)),
  );

  @override
  Stream<List<Propuesta>> misPropuestas() => _delVecino(
    _propuestasDe,
    (q) =>
        [for (final d in q.docs) ?Propuesta.desdeMapa(d.id, d.data())]
          ..sort((a, b) => b.creadoEn.compareTo(a.creadoEn)),
  );

  @override
  Future<void> enviarPropuesta(NuevaPropuesta nueva, Perfil autor) async {
    final uid = await _uidDeSesion();
    await _raiz
        .collection('propuestas')
        .add({
          'uid': uid,
          'tipo': nueva.tipo.clave,
          'titulo': nueva.titulo,
          'mensaje': nueva.mensaje,
          'datos': nueva.datos,
          'nombre': autor.nombre,
          'telefono': autor.telefono,
          'estado': EstadoPropuesta.pendiente.name,
          'creadoEn': FieldValue.serverTimestamp(),
        })
        // Sin red Firestore la guardaría para después sin decir nada
        .timeout(const Duration(seconds: 15));
  }

  @override
  Future<LeySeca> leySeca() async {
    final d = await _raiz.collection('config').doc('leySeca').get();
    return LeySeca.desdeMapa(d.data());
  }

  @override
  Future<List<Encuesta>> encuestas() async {
    final q = await _raiz
        .collection('encuestas')
        .where('activa', isEqualTo: true)
        .limit(10)
        .get();
    final ahora = DateTime.now();
    return [
      for (final d in q.docs)
        if (Encuesta.desdeMapa(d.id, d.data()) case final e?)
          if (e.abiertaEn(ahora)) e,
    ]..sort((a, b) => b.id.compareTo(a.id));
  }

  @override
  Future<int?> miVotoEncuesta(String encuestaId) async {
    final uid = await _uidDeSesion();
    final d = await _raiz
        .collection('encuestas')
        .doc(encuestaId)
        .collection('votos')
        .doc(uid)
        .get();
    return d.data()?['opcion'] as int?;
  }

  @override
  Future<void> votarEncuesta(
    String encuestaId,
    int opcion, {
    String? colonia,
  }) async {
    final uid = await _uidDeSesion();
    await _raiz
        .collection('encuestas')
        .doc(encuestaId)
        .collection('votos')
        .doc(uid)
        .set({
          'opcion': opcion,
          if (colonia != null && colonia.isNotEmpty) 'colonia': colonia,
          'creadoEn': FieldValue.serverTimestamp(),
        })
        .timeout(const Duration(seconds: 15));
  }

  @override
  Future<void> quitarPropuesta(Propuesta p) async {
    const espera = Duration(seconds: 15);
    final anuncio = p.publicacionId;
    if (p.estado == EstadoPropuesta.publicada && anuncio != null) {
      // Primero el anuncio: la regla comprueba que la propuesta sea suya
      if (p.tipo == TipoPropuesta.negocio) {
        await _raiz
            .collection('comercios')
            .doc(anuncio)
            .update({'activo': false, 'whatsapp': '', 'direccion': ''})
            .timeout(espera);
      } else {
        await _raiz
            .collection('publicaciones')
            .doc(anuncio)
            .update({
              'caducaEn': FieldValue.serverTimestamp(),
              'datos': <String, String>{},
              'mensaje': '',
            })
            .timeout(espera);
        _cachePublicadas = null;
      }
    }
    await _raiz.collection('propuestas').doc(p.id).delete().timeout(espera);
  }

  @override
  Future<void> cerrarSesion() async {
    if (_sesionDePrueba) return;
    await Push.instancia.olvidar();
    await FirebaseAuth.instance.signOut();
  }

  @override
  Future<void> borrarMisDatos() async {
    const espera = Duration(seconds: 15);
    final usuario = _sesionDePrueba ? null : FirebaseAuth.instance.currentUser;
    final uid = _sesionDePrueba ? await _uidDeSesion() : usuario?.uid;
    if (uid == null) return; // nunca envió nada: todo está en el teléfono

    // Del servidor, no de la copia local: sin internet debe fallar, no decir
    // que borró
    final q = await _reportesDe(
      uid,
    ).get(const GetOptions(source: Source.server)).timeout(espera);
    for (final d in q.docs) {
      await d.reference
          .update({
            'nombre': 'Cuenta eliminada',
            'telefono': '',
            'direccion': '',
          })
          .timeout(espera);
    }

    final propuestas = await _propuestasDe(
      uid,
    ).get(const GetOptions(source: Source.server)).timeout(espera);
    for (final d in propuestas.docs) {
      final p = Propuesta.desdeMapa(d.id, d.data());
      if (p != null) await quitarPropuesta(p);
    }

    // El perfil de notificaciones (usuarios/{uid}): las reglas no dejan
    // borrarlo, pero sí vaciar lo personal.
    if (!_sesionDePrueba) await Push.instancia.olvidar();
    final perfil = _bd.doc('usuarios/$uid');
    if ((await perfil.get(const GetOptions(source: Source.server)).timeout(espera))
        .exists) {
      await perfil
          .update({
            'nombre': 'Cuenta eliminada',
            'telefono': '',
            'colonia': '',
            'fcmTokens': <String>[],
            // Para que el panel ya no la cuente como vecino
            'eliminada': true,
          })
          .timeout(espera);
    }

    try {
      await usuario?.delete();
    } on FirebaseAuthException {
      // Firebase pide sesión reciente para borrar el acceso; ya no tiene
      // ningún dato, así que basta con salir.
      await FirebaseAuth.instance.signOut();
    }
  }

  // ── Pantallas de contenido. Las colecciones que ya publica el panel se
  // leen; las demas devuelven vacio hasta que el panel las tenga (la pantalla
  // muestra su estado vacio).

  Future<List<String>> _slugsQboard() async {
    try {
      final q = await _raiz.collection('comercios').limit(300).get();
      return [
        for (final d in q.docs)
          if (d.data()['activo'] != false)
            ?slugQboard((d.data()['qboard'] as Map?)?['tienda']),
      ];
    } catch (_) {
      return const [];
    }
  }

  Future<List<T>> _coleccion<T>(
    String nombre,
    T Function(String, Map<String, dynamic>) crear, {
    int max = 50,
  }) async {
    final q = await _raiz.collection(nombre).limit(max).get();
    return q.docs.map((d) => crear(d.id, d.data())).toList();
  }

  /// Los negocios reales de qboard.mx (menú en vivo) y, después, los de
  /// ejemplo. Cuáles son de este municipio lo dice el panel: los comercios
  /// con tienda en qboard (comercios/{id}.qboard.tienda).
  @override
  Future<List<Tienda>> tiendasEnLinea() async => [
    ...await tiendasQboard(slugs: await _slugsQboard()),
    ...tiendasDeEjemplo,
  ];

  /// Mientras el municipio no carga regalos propios (o las reglas aún no
  /// abren la colección), se muestra el catálogo de ejemplo: el pago es
  /// simulado y los negocios también.
  @override
  Future<List<Regalo>> regalos() async {
    try {
      final q = await _raiz
          .collection('regalos')
          .limit(200)
          .get()
          .timeout(const Duration(seconds: 8));
      final propios = [
        for (final d in q.docs)
          if (d.data()['activo'] != false) Regalo.desdeMapa(d.id, d.data()),
      ];
      if (propios.isNotEmpty) return propios;
    } catch (_) {
      // Sin permiso o sin red: el de ejemplo
    }
    return RepositorioDemo.regalosDeEjemplo;
  }

  @override
  Future<List<Comercio>> comercios() =>
      _negocios(_raiz.collection('comercios').limit(300));

  // Aparte, para que Inicio no lea todo el directorio cada vez que se abre
  @override
  Future<List<Comercio>> destacados() async => [
    for (final c in await _negocios(
      _raiz
          .collection('comercios')
          .where('destacado', isEqualTo: true)
          .limit(30),
    ))
      if (c.destacado) c,
  ];

  Future<List<Comercio>> _negocios(Query<Map<String, dynamic>> consulta) async {
    final q = await consulta.get();
    return [
        for (final d in q.docs)
          // Los que el panel ocultó no salen
          if (d.data()['activo'] != false) Comercio.desdeMapa(d.id, d.data()),
      ].where((c) => c.nombre.isNotEmpty).toList()
      ..sort((a, b) => a.nombre.compareTo(b.nombre));
  }

  @override
  Future<List<EventoFeria>> eventosFeria() async =>
      (await _raiz.collection('eventos').limit(300).get()).docs
          // Los borradores del panel no salen en la app
          .where((d) => d.data()['publicado'] != false)
          .map((d) => EventoFeria.desdeMapa(d.id, d.data()))
          .toList()
        ..sort((a, b) => a.fecha.compareTo(b.fecha));

  @override
  Future<List<Cierre>> cierres() => _coleccion('obras', Cierre.desdeMapa);

  // Lo que el municipio captura y lo que aprobó de los vecinos llega por el
  // mismo camino: publicaciones/.
  Future<List<T>> _anuncios<T>(
    String tipo,
    T Function(Map<String, dynamic>) crear,
  ) async => (await _publicadas(tipo)).map(crear).toList();

  @override
  Future<List<AvisoParroquial>> avisosParroquiales() =>
      _anuncios('parroquia', AvisoParroquial.desdeMapa);
  @override
  Future<List<Esquela>> esquelas() => _anuncios('esquela', Esquela.desdeMapa);
  @override
  Future<List<Vacante>> vacantes() => _anuncios('vacante', Vacante.desdeMapa);
  @override
  Future<List<Clasificado>> clasificados() =>
      _anuncios('clasificado', Clasificado.desdeMapa);
  @override
  Future<List<TramitePaisano>> tramitesPaisanos() =>
      _anuncios('paisanos', TramitePaisano.desdeMapa);

  // Compra SIMULADA: sin pasarela de pago todavía, el pase se guarda en el
  // teléfono. TODO(feria): cuando el vecino tenga sesión de Firebase Auth,
  // escribir también en pagos/ con canal 'simulacion' para que lo vea la
  // taquilla del panel.
  static const _clavePases = 'pases_feria';

  @override
  Future<Pase> comprarBoleto(EventoFeria evento, Perfil comprador) async {
    final mun = await _raiz.get();
    final prefijo = mun.exists
        ? Municipio.desdeMapa(mun.id, mun.data()!).prefijoFolio
        : 'MUN';
    final pase = Pase(
      evento: evento,
      folio: '$prefijo-${1000 + Random().nextInt(9000)}',
      pagoId: 'sim-${DateTime.now().millisecondsSinceEpoch}',
      municipioId: _id,
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_clavePases, [
      jsonEncode({
        'eventoId': evento.id,
        'folio': pase.folio,
        'pagoId': pase.pagoId,
      }),
      ...prefs.getStringList(_clavePases) ?? const [],
    ]);
    return pase;
  }

  @override
  Future<List<Pase>> misPases(Perfil vecino) async {
    final prefs = await SharedPreferences.getInstance();
    final guardados = prefs.getStringList(_clavePases) ?? const [];
    if (guardados.isEmpty) return const [];
    final eventos = {for (final e in await eventosFeria()) e.id: e};
    return [
      for (final g in guardados.map((x) => jsonDecode(x) as Map))
        if (eventos[g['eventoId']] case final evento?)
          Pase(
            evento: evento,
            folio: g['folio'] as String,
            pagoId: g['pagoId'] as String,
            municipioId: _id,
          ),
    ];
  }

  @override
  Future<List<Candidata>> candidatas(String certamen) async {
    // El panel nombra al certamen infantil «miss_chiquitita»; la app, «miss»
    final enPanel = certamen == 'miss' ? 'miss_chiquitita' : certamen;
    final q = await _raiz
        .collection('candidatas')
        .where('certamen', isEqualTo: enPanel)
        .get();
    return q.docs
        .map(
          (d) => Candidata.desdeMapa(d.id, {...d.data(), 'certamen': certamen}),
        )
        .toList();
  }

  /// votos/{certamen}_{uid}: el id fijo garantiza un voto por vecino.
  /// Las reglas exigen sesión de Firebase Auth; mientras no la haya, el voto
  /// se guarda en el teléfono para que la pantalla funcione igual.
  @override
  Future<void> votar(Candidata candidata, Perfil vecino) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('voto_${candidata.certamen}', candidata.id);
    try {
      final enPanel = candidata.certamen == 'miss'
          ? 'miss_chiquitita'
          : candidata.certamen;
      await _raiz.collection('votos').doc('${enPanel}_${vecino.uid}').set({
        'certamen': enPanel,
        'candidataId': candidata.id,
        'uid': vecino.uid,
        'colonia': vecino.coloniaId,
        'creadoEn': FieldValue.serverTimestamp(),
      });
    } on FirebaseException {
      // Sin sesión todavía: queda el voto local
    }
  }

  @override
  Future<String?> miVoto(String certamen, Perfil vecino) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('voto_$certamen');
  }

  @override
  Future<Transmision?> transmisionEnVivo() async {
    final q = await _raiz
        .collection('transmisiones')
        .where('estado', isEqualTo: 'en_vivo')
        .limit(1)
        .get();
    return q.docs.isEmpty ? null : Transmision.desdeMapa(q.docs.first.data());
  }

  @override
  Future<ComunidadPaisana?> comunidadPaisana() async => null;

  @override
  Future<List<PasoBitacora>> bitacoraAgua({Colonia? colonia}) async {
    final s = await _raiz.collection('agua').doc(hoy()).get();
    final incidencias = (s.data()?['incidencias'] as List?) ?? const [];
    bool leToca(Map i) {
      final pozo = i['pozo'] as String?, col = i['colonia'] as String?;
      if (pozo == null && col == null) return true;
      if (colonia == null) return true;
      return pozo == colonia.pozo || col == colonia.nombre;
    }

    return [
      for (final i in incidencias.whereType<Map>().where(leToca))
        PasoBitacora(
          hora: (i['hora'] as String?) ?? '',
          titulo: (i['titulo'] as String?) ?? '',
          detalle: (i['mensaje'] as String?) ?? '',
        ),
    ];
  }

  @override
  Future<List<CorteProgramado>> cortesProgramados() async {
    final hoy = DateTime.now();
    final cortes = <CorteProgramado>[];
    for (final m in await _publicadas('corte')) {
      final datos = (m['datos'] as Map?) ?? const {};
      final fecha = DateTime.tryParse('${datos['fecha'] ?? ''}');
      if (fecha == null ||
          fecha.isBefore(DateTime(hoy.year, hoy.month, hoy.day))) {
        continue;
      }
      cortes.add(
        CorteProgramado(
          fecha: fecha,
          titulo: '${datos['titulo'] ?? m['titulo'] ?? 'Corte programado'}',
          horario: '${datos['horario'] ?? ''}',
        ),
      );
    }
    return cortes..sort((a, b) => a.fecha.compareTo(b.fecha));
  }

  (DateTime, String, Future<List<Map<String, dynamic>>>)? _cachePublicadas;

  /// Una sola lectura para todas las secciones de una pantalla. Dura poco:
  /// al jalar para actualizar ya trae lo nuevo.
  Future<List<Map<String, dynamic>>> _todasPublicadas() {
    final ahora = DateTime.now();
    if (_cachePublicadas case (
      final hora,
      final municipio,
      final datos,
    ) when municipio == _id && ahora.difference(hora).inSeconds < 20) {
      return datos;
    }
    final datos = _visibles(max: 200).get().then(
      (q) => [
        for (final d in q.docs) {...d.data(), 'id': d.id},
      ],
    );
    _cachePublicadas = (ahora, _id, datos);
    return datos;
  }

  /// Publicaciones vigentes de un tipo.
  Future<List<Map<String, dynamic>>> _publicadas(String tipo) async {
    try {
      final ahora = DateTime.now();
      return [
        for (final m in await _todasPublicadas())
          if (m['tipo'] == tipo &&
              !((m['caducaEn'] as Timestamp?)?.toDate().isBefore(ahora) ??
                  false))
            m,
      ];
    } on FirebaseException {
      _cachePublicadas = null;
      return const [];
    }
  }

  static String _slug(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[áà]'), 'a')
      .replaceAll(RegExp('[éè]'), 'e')
      .replaceAll(RegExp('[íì]'), 'i')
      .replaceAll(RegExp('[óò]'), 'o')
      .replaceAll(RegExp('[úù]'), 'u')
      .replaceAll(RegExp('[^a-z0-9]+'), '-');

  @override
  Future<RutaBasura?> rutaBasura(String coloniaId) async {
    final colonia = (await colonias())
        .where((c) => c.id == coloniaId)
        .firstOrNull;
    final casa = LatLng(colonia?.lat ?? 21.4271, colonia?.lng ?? -102.5764);
    final estado = SimuladorCamion.en(DateTime.now());

    // La ruta que trazó el municipio en el panel para esta colonia, si existe
    try {
      final q = await _raiz.collection('rutasBasura').get();
      for (final d in q.docs) {
        final m = d.data();
        final cols = (m['colonias'] as List?)?.cast<String>() ?? const [];
        if (m['activa'] == false ||
            colonia == null ||
            !cols.contains(colonia.nombre)) {
          continue;
        }
        List<LatLng> puntos(dynamic v) => [
          for (final p in (v as List?) ?? const [])
            if (p is Map)
              LatLng(
                (p['lat'] as num).toDouble(),
                (p['lng'] as num).toDouble(),
              ),
        ];
        final trazo = puntos(m['trazo']).length >= 2
            ? puntos(m['trazo'])
            : puntos(m['puntos']);
        const letras = {'L': 1, 'M': 2, 'X': 3, 'J': 4, 'V': 5, 'S': 6, 'D': 7};
        final dias = [
          for (final x in (m['dias'] as List?) ?? const []) ?letras[x],
        ];
        final hoyPasa = dias.contains(DateTime.now().weekday);
        return RutaBasura(
          nombre: (m['nombre'] as String?) ?? 'Ruta',
          unidad: (m['unidad'] as String?) ?? SimuladorCamion.unidad,
          minutos: hoyPasa ? estado.minutos : null,
          cuadras: estado.cuadras,
          avanzaPor: estado.calle,
          dias: dias,
          llegaA: colonia.nombre,
          trazo: trazo.length >= 2 ? trazo : SimuladorCamion.rutaHacia(casa),
        );
      }
    } on FirebaseException {
      // Sin permiso o sin red: se usa la ruta de demostración
    }

    // Demo del hackathon: sin ruta capturada, el camión simulado pasa todos los días
    return RutaBasura(
      nombre:
          'Ruta ${colonia?.zona.startsWith('Centro') == true ? 'Centro' : 'Colonias'}',
      unidad: SimuladorCamion.unidad,
      minutos: estado.minutos,
      cuadras: estado.cuadras,
      avanzaPor: estado.calle,
      dias: const [1, 2, 3, 4, 5, 6, 7],
      llegaA: colonia?.nombre ?? '',
      trazo: SimuladorCamion.rutaHacia(casa),
    );
  }

  @override
  Future<List<Escuela>> escuelas() async {
    final s = await _raiz.collection('config').doc('catalogos').get();
    final nombres = <String>{
      ...((s.data()?['escuelas'] as List?) ?? const []).whereType<String>(),
      for (final m in await _publicadas('escuela'))
        if ((m['datos'] as Map?)?['escuela'] is String)
          (m['datos'] as Map)['escuela'] as String,
    };
    return [
      for (final n in nombres) Escuela(id: _slug(n), nombre: n, nivel: ''),
    ];
  }

  @override
  Future<List<AvisoEscolar>> avisosEscolares() async => [
    for (final m in await _publicadas('escuela'))
      AvisoEscolar(
        escuelaId: _slug('${(m['datos'] as Map?)?['escuela'] ?? ''}'),
        tipo: switch ('${(m['datos'] as Map?)?['categoria'] ?? ''}') {
          final c when c.startsWith('Suspensi') => TipoAvisoEscolar.suspension,
          final c when c.startsWith('Examen') => TipoAvisoEscolar.examen,
          _ => TipoAvisoEscolar.aviso,
        },
        texto: '${m['mensaje'] ?? ''}',
        fecha: (m['publicarEn'] as Timestamp?)?.toDate() ?? DateTime.now(),
      ),
  ];
}
