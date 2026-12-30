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
import '../nucleo/servicios/notificaciones.dart';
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
import 'modelos/sin_agua.dart';
import 'modelos/tramite.dart';
import 'repositorio.dart';
import 'qboard.dart';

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
    if (nuevoId == _id) return;
    _id = nuevoId;
    // Los avisos que se escuchaban eran del municipio anterior
    _ultimosAvisos = null;
    _docsAvisos = const [];
    if (_vivo != null) {
      _pararAvisos();
      _arrancarAvisos();
    }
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

  /// Listas de config/ (colonias, emergencias). Se guarda una copia en el
  /// teléfono: sin señal, los teléfonos de emergencia y la colonia del
  /// reporte deben seguir ahí.
  Future<List<Map<String, dynamic>>> _lista(String doc) async {
    final llave = 'lista_${_id}_$doc';
    final prefs = await SharedPreferences.getInstance();
    if (_sinSenal) {
      if (prefs.getString(llave) case final copia?) return _deCopia(copia);
    }
    try {
      final s = await _raiz
          .collection('config')
          .doc(doc)
          .get()
          .timeout(const Duration(seconds: 8));
      final lista = ((s.data()?['lista'] as List?) ?? const [])
          .whereType<Map>()
          .map((m) => m.cast<String, dynamic>())
          .toList();
      if (lista.isNotEmpty) {
        try {
          await prefs.setString(llave, jsonEncode(lista));
        } catch (_) {
          // Algún valor que no es JSON (GeoPoint…): sin copia, nada más
        }
      }
      return lista;
    } catch (e) {
      final copia = prefs.getString(llave);
      if (copia == null) rethrow;
      return _deCopia(copia);
    }
  }

  static List<Map<String, dynamic>> _deCopia(String copia) =>
      (jsonDecode(copia) as List)
          .whereType<Map>()
          .map((m) => m.cast<String, dynamic>())
          .toList();

  /// Sin señal se va directo a las copias, sin esperar a que venzan las
  /// consultas al servidor.
  bool get _sinSenal => !_sesionDePrueba && !Conexion.instancia.enLinea.value;

  @override
  Future<List<Colonia>> colonias() async =>
      (await _lista('colonias')).map(Colonia.desdeMapa).toList();

  @override
  Future<List<ContactoEmergencia>> emergencias() async =>
      (await _lista('emergencias')).map(ContactoEmergencia.desdeMapa).toList();

  /// Publicaciones públicas ya visibles, de la más nueva a la más vieja. Las
  /// reglas solo dejan leer esas, así que la consulta pide exactamente eso
  /// (índice canal + publicarEn) con un tope que no pase la hora del
  /// servidor: si el reloj del teléfono va adelantado, [_margenReloj] crece.
  Query<Map<String, dynamic>> _visibles({
    DateTime? desde,
    DateTime? hasta,
    int max = 60,
  }) {
    var q = _raiz
        .collection('publicaciones')
        .where('canal', isEqualTo: 'publico')
        .where(
          'publicarEn',
          isLessThanOrEqualTo: Timestamp.fromDate(
            hasta ?? DateTime.now().subtract(_margenReloj),
          ),
        );
    if (desde != null) {
      q = q.where('publicarEn', isGreaterThan: Timestamp.fromDate(desde));
    }
    return q.orderBy('publicarEn', descending: true).limit(max);
  }

  /// Cuánto se resta a la hora del teléfono para no pedir publicaciones
  /// «del futuro» (las reglas lo niegan entero). Sube con cada rechazo.
  Duration _margenReloj = Duration.zero;

  static bool _negado(Object e) =>
      e is FirebaseException && e.code == 'permission-denied';

  void _subirMargen() {
    const pasos = [
      Duration(minutes: 2),
      Duration(minutes: 15),
      Duration(hours: 2),
      Duration(days: 1),
    ];
    _margenReloj = pasos.firstWhere(
      (p) => p > _margenReloj,
      orElse: () => pasos.last,
    );
  }

  // ── Avisos en vivo, compartidos ──
  // Inicio, Avisos, Agua y las notificaciones piden avisos() a la vez; antes
  // cada uno consultaba cada 10 s. Ahora hay un solo motor mientras alguien
  // escuche, y cada nuevo oyente recibe de inmediato lo último que se vio.
  final _oyentesAvisos = <StreamController<List<Aviso>>>{};
  List<Aviso>? _ultimosAvisos;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _vivo;
  Timer? _relojAvisos;
  var _buscandoNuevos = false;

  /// Hasta dónde llega el listener. Nunca más tarde que la hora del
  /// servidor: o es la hora del teléfono menos el margen, o la fecha de una
  /// publicación que el servidor ya dejó leer.
  DateTime? _cota;

  @override
  Stream<List<Aviso>> avisos() {
    late final StreamController<List<Aviso>> c;
    c = StreamController<List<Aviso>>(
      onListen: () {
        _oyentesAvisos.add(c);
        if (_ultimosAvisos case final l?) c.add(l);
        if (_oyentesAvisos.length == 1) _arrancarAvisos();
      },
      onCancel: () {
        _oyentesAvisos.remove(c);
        if (_oyentesAvisos.isEmpty) _pararAvisos();
      },
    );
    return c.stream;
  }

  void _arrancarAvisos() {
    _escucharHasta(DateTime.now().subtract(_margenReloj));
    // Lo que se publica (o se programó y ya llegó su hora) después de la
    // cota no entra al listener: una consulta barata cada minuto lo busca y,
    // si hay algo, se reabre el listener más adelante.
    _relojAvisos = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _buscarNuevos(),
    );
  }

  void _pararAvisos() {
    _vivo?.cancel();
    _vivo = null;
    _relojAvisos?.cancel();
    _relojAvisos = null;
  }

  /// El listener ve también los cambios a lo ya publicado: un aviso retirado
  /// desde el panel (caducaEn = ahora) desaparece al momento.
  void _escucharHasta(DateTime cota) {
    _cota = cota;
    _vivo?.cancel();
    _vivo = _visibles(hasta: cota).snapshots().listen(
      (q) {
        _docsAvisos = [
          for (final d in q.docs) ?Aviso.desdeMapa(d.id, d.data()),
        ];
        _emitirAvisos();
      },
      onError: (Object e) {
        if (_negado(e) && _margenReloj < const Duration(days: 1)) {
          // El reloj del teléfono va adelantado: se pide un poco más atrás
          _subirMargen();
          _escucharHasta(DateTime.now().subtract(_margenReloj));
          return;
        }
        for (final o in [..._oyentesAvisos]) {
          o.addError(e);
        }
      },
    );
  }

  List<Aviso> _docsAvisos = const [];

  /// Solo los vigentes a esta hora; se repite cada minuto para que un aviso
  /// que caduca solo (sin cambio en Firestore) también se quite.
  void _emitirAvisos() {
    final ahora = DateTime.now();
    final l = [
      for (final a in _docsAvisos)
        if (a.vigenteEn(ahora)) a,
    ]..sort((a, b) => b.publicadoEn.compareTo(a.publicadoEn));
    final antes = _ultimosAvisos;
    if (antes != null &&
        antes.length == l.length &&
        identical(_fuenteUltimos, _docsAvisos)) {
      return;
    }
    _ultimosAvisos = l;
    _fuenteUltimos = _docsAvisos;
    for (final o in [..._oyentesAvisos]) {
      o.add(l);
    }
  }

  List<Aviso>? _fuenteUltimos;

  Future<void> _buscarNuevos() async {
    if (_docsAvisos.isNotEmpty) _emitirAvisos();
    final cota = _cota;
    if (cota == null || _buscandoNuevos) return;
    _buscandoNuevos = true;
    try {
      final q = await _visibles(desde: cota, max: 20).get();
      if (q.docs.isEmpty || _vivo == null) return;
      // Esas fechas ya pasaron para el servidor: sirven de cota segura
      final nueva = q.docs
          .map((d) => (d.data()['publicarEn'] as Timestamp?)?.toDate())
          .whereType<DateTime>()
          .fold(cota, (a, b) => b.isAfter(a) ? b : a);
      if (nueva.isAfter(cota)) _escucharHasta(nueva);
    } catch (e) {
      if (_negado(e)) _subirMargen();
      // Sin red: lo intenta al minuto siguiente
    } finally {
      _buscandoNuevos = false;
    }
  }

  @override
  Stream<List<Noticia>> noticias({int max = 10}) {
    // Las programadas ya tienen su copia aquí con fecha futura: no salen
    // antes de su hora. La veda se escucha en vivo para que al activarla
    // desaparezcan de inmediato las noticias que ya no se permiten.
    late final StreamController<List<Noticia>> salida;
    StreamSubscription<Object?>? subNoticias, subVeda;
    List<Noticia>? todas;
    var veda = _veda ?? Veda.ninguna;
    // Sin una lectura de la veda no se muestra nada: así no se asoma una
    // noticia que la veda oculta mientras llega config/veda.
    var vedaLista = _veda != null;
    void emitir() {
      if (todas == null || !vedaLista) return;
      final ahora = DateTime.now();
      salida.add([
        for (final n in todas!)
          if (!n.publicadaEn.isAfter(ahora) && veda.permiteNoticia(n.categoria))
            n,
      ]);
    }

    salida = StreamController<List<Noticia>>(
      onListen: () {
        subVeda = _raiz
            .collection('config')
            .doc('veda')
            .snapshots()
            .listen(
              (d) {
                veda = Veda.desdeMapa(d.data());
                vedaLista = true;
                _veda = veda;
                _vedaLeida = DateTime.now();
                emitir();
              },
              // Sin poder leerla, se queda la última conocida
              onError: (_) {
                vedaLista = true;
                emitir();
              },
            );
        subNoticias = _raiz
            .collection('noticias')
            .where('publicadaEn', isLessThanOrEqualTo: Timestamp.now())
            .orderBy('publicadaEn', descending: true)
            .limit(max)
            .snapshots()
            .listen((q) {
              todas = [
                for (final d in q.docs) Noticia.desdeMapa(d.id, d.data()),
              ];
              emitir();
            }, onError: salida.addError);
      },
      onCancel: () async {
        await subNoticias?.cancel();
        await subVeda?.cancel();
      },
    );
    return salida.stream;
  }

  Veda? _veda;
  DateTime _vedaLeida = DateTime(2000);

  /// La veda cambia pocas veces al año: se relee cada 5 minutos. Si no se
  /// puede leer, se queda con la última conocida.
  Future<Veda> _vedaVigente() async {
    if (_veda != null &&
        DateTime.now().difference(_vedaLeida) < const Duration(minutes: 5)) {
      return _veda!;
    }
    try {
      final d = await _raiz
          .collection('config')
          .doc('veda')
          .get()
          .timeout(const Duration(seconds: 5));
      _veda = Veda.desdeMapa(d.data());
      _vedaLeida = DateTime.now();
    } catch (_) {
      // Sin red: la última conocida (o ninguna)
    }
    return _veda ?? Veda.ninguna;
  }

  @override
  Future<Veda> veda() => _vedaVigente();

  @override
  Future<AvisoSinAgua> avisarSinAgua(String coloniaId) async {
    if (_sinSenal) throw const SinSenalParaTramite();
    final uid = await _uidDeSesion();
    final ref = _raiz.collection('sinAgua').doc();
    final lote = _bd.batch()
      ..set(_raiz.collection('limites').doc('${uid}_agua'), {
        'ultimo': FieldValue.serverTimestamp(),
      })
      ..set(ref, {
        'uid': uid,
        'colonia': coloniaId,
        'creadoEn': FieldValue.serverTimestamp(),
        'regresoEn': null,
      });
    try {
      await lote.commit().timeout(const Duration(seconds: 15));
    } on FirebaseException catch (e) {
      // La única regla que puede frenar a un vecino con sesión es el límite
      if (e.code == 'permission-denied') throw const AvisoSinAguaReciente();
      rethrow;
    }
    return AvisoSinAgua(
      id: ref.id,
      coloniaId: coloniaId,
      creadoEn: DateTime.now(),
    );
  }

  @override
  Future<void> yaRegresoElAgua(AvisoSinAgua aviso) => _raiz
      .collection('sinAgua')
      .doc(aviso.id)
      .update({'regresoEn': FieldValue.serverTimestamp()})
      .timeout(const Duration(seconds: 15));

  @override
  Stream<int> vecinosSinAgua(String coloniaId) => _raiz
      .collection('sinAgua')
      .where('colonia', isEqualTo: coloniaId)
      .where(
        'creadoEn',
        isGreaterThanOrEqualTo: Timestamp.fromDate(
          DateTime.now().subtract(const Duration(hours: 1)),
        ),
      )
      .snapshots()
      .map((q) => q.docs.where((d) => d.data()['regresoEn'] == null).length);

  /// Escribe con la forma que lee el panel (normalizarReporte en
  /// panel_nodex/lib/datos.ts). Las reglas exigen `uid` == usuario con sesion
  /// y `estado` == 'recibido'.
  ///
  /// El vecino no necesita el claim `municipioId`: las reglas aceptan una
  /// sesion anonima siempre que el municipio exista.
  @override
  Future<Reporte> enviarReporte(NuevoReporte nuevo, Perfil autor) async {
    // Sin señal sale de la copia del teléfono; si ni eso hay, prefijo genérico
    final mun = await _raiz
        .get(_sinSenal ? const GetOptions(source: Source.cache) : null)
        .timeout(const Duration(seconds: 5))
        .then<DocumentSnapshot<Map<String, dynamic>>?>(
          (d) => d,
          onError: (_) => null,
        );
    final prefijo = mun != null && mun.exists
        ? Municipio.desdeMapa(mun.id, mun.data()!).prefijoFolio
        : 'MUN';
    final folio = nuevoFolio(prefijo);
    final uid = await _uidDeSesion();
    final limite = _raiz.collection('limites').doc(uid);
    await _revisarEspera(limite);
    // Sin señal y sin copia: el reporte sale con el id de la colonia
    final colonias = await this.colonias().catchError((_) => <Colonia>[]);
    final colonia = colonias.where((c) => c.id == nuevo.coloniaId).firstOrNull;
    final foto = nuevo.fotoJpeg == null
        ? null
        : await _subirFoto(uid, folio, nuevo.fotoJpeg!);

    // Sin señal Firestore guarda el reporte en el teléfono y lo manda solo
    // al volver la señal; esperar a que el servidor confirme dejaría al
    // vecino viendo la ruedita. Por eso se espera un rato y nada más.
    final ref = _raiz.collection('reportes').doc();
    // En el mismo lote que la marca del límite: las reglas exigen las dos
    final lote = _bd.batch()
      ..set(limite, {'ultimo': FieldValue.serverTimestamp()});
    lote.set(ref, {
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
    final escritura = lote.commit();
    // Un rechazo del servidor (reglas) sí debe llegar al vecino
    final rechazo = Completer<Object?>();
    var enCola = false;
    unawaited(
      escritura.then((_) => null, onError: (Object e) => e).then((e) {
        if (!rechazo.isCompleted) rechazo.complete(e);
        // Ya se le dijo «enviado» y luego lo rechazaron (p. ej. al volver la
        // señal, por el límite de un reporte por minuto): se le avisa
        if (enCola && e != null) {
          unawaited(Notificaciones.instancia.reporteNoEnviado(folio));
        }
      }),
    );
    final error = await rechazo.future.timeout(
      const Duration(seconds: 12),
      onTimeout: () {
        enCola = true; // sin señal: queda en cola
        return null;
      },
    );
    if (error != null) throw error;
    // Solo si no lo rechazaron: un rechazo no debe hacerlo esperar
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(
      _llaveUltimoReporte,
      DateTime.now().millisecondsSinceEpoch,
    );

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

  static const _llaveUltimoReporte = 'ultimo_reporte_ms';

  /// Corta antes de subir nada si el último reporte fue hace menos de
  /// [esperaEntreReportes]. Mira la copia local (sirve sin señal, cuando el
  /// anterior sigue en cola) y la marca del servidor (por si reinstaló).
  Future<void> _revisarEspera(
    DocumentReference<Map<String, dynamic>> limite,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final local = prefs.getInt(_llaveUltimoReporte);
    DateTime? ultimo = local == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(local);
    // Sin señal basta la copia local
    if (!_sinSenal) {
      try {
        final d = await limite.get().timeout(const Duration(seconds: 4));
        final t = d.data()?['ultimo'];
        if (t is Timestamp && (ultimo == null || t.toDate().isAfter(ultimo))) {
          ultimo = t.toDate();
        }
      } catch (_) {
        // Falló la consulta: igual, la copia local
      }
    }
    if (ultimo == null) return;
    final falta = esperaEntreReportes - DateTime.now().difference(ultimo);
    if (falta > Duration.zero) throw EsperaParaReportar(falta);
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
  Stream<List<Reporte>> misReportes() {
    // Los de su sesión y, si verificó su número, los que mandó antes con
    // otra sesión (anotados con telefonoVerificado)
    late final StreamController<List<Reporte>> salida;
    StreamSubscription<String?>? sesion;
    final consultas =
        <StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>[];
    final porConsulta = <int, Map<String, Reporte>>{};

    void emitir() {
      final todos = <String, Reporte>{
        for (final m in porConsulta.values) ...m,
      }.values.toList()..sort((a, b) => b.creadoEn.compareTo(a.creadoEn));
      salida.add(todos);
    }

    salida = StreamController(
      onListen: () {
        sesion = _uids.distinct().listen((uid) {
          for (final c in consultas) {
            c.cancel();
          }
          consultas.clear();
          porConsulta.clear();
          if (uid == null) {
            salida.add(const []);
            return;
          }
          final tel = _sesionDePrueba
              ? null
              : FirebaseAuth.instance.currentUser?.phoneNumber;
          final qs = [
            _reportesDe(uid),
            if (tel != null && tel.isNotEmpty)
              _raiz
                  .collection('reportes')
                  .where('telefonoVerificado', isEqualTo: tel),
          ];
          for (final (i, q) in qs.indexed) {
            consultas.add(
              q.snapshots().listen((r) {
                porConsulta[i] = {
                  for (final d in r.docs)
                    d.id: Reporte.desdeMapa(d.id, d.data()),
                };
                emitir();
              }, onError: salida.addError),
            );
          }
        }, onError: salida.addError);
      },
      onCancel: () async {
        await sesion?.cancel();
        for (final c in consultas) {
          await c.cancel();
        }
      },
    );
    return salida.stream;
  }

  @override
  Future<void> anotarTelefonoEnReportes(String telefono) async {
    if (_sesionDePrueba) return;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    const espera = Duration(seconds: 10);
    final q = await _reportesDe(
      uid,
    ).get(const GetOptions(source: Source.server)).timeout(espera);
    final lote = _bd.batch();
    var cambios = 0;
    for (final d in q.docs) {
      if (d.data()['telefonoVerificado'] == telefono) continue;
      lote.update(d.reference, {'telefonoVerificado': telefono});
      cambios++;
    }
    if (cambios > 0) await lote.commit().timeout(espera);
  }

  // ── Trámites y citas ──

  @override
  Future<List<Tramite>> tramites() async {
    // Las reglas solo dejan leer los activos: la consulta pide eso
    final q = await _raiz
        .collection('tramites')
        .where('activo', isEqualTo: true)
        .get()
        .timeout(const Duration(seconds: 10));
    return [for (final d in q.docs) ?Tramite.desdeMapa(d.id, d.data())]..sort(
      (a, b) => a.dependencia.compareTo(b.dependencia) != 0
          ? a.dependencia.compareTo(b.dependencia)
          : a.nombre.compareTo(b.nombre),
    );
  }

  @override
  Future<Agenda> agendaDe(String dependencia) async {
    try {
      final q = await _raiz
          .collection('agendas')
          .where('dependencia', isEqualTo: dependencia)
          .limit(1)
          .get()
          .timeout(const Duration(seconds: 8));
      if (q.docs.isNotEmpty) return Agenda.desdeMapa(q.docs.first.data());
    } catch (_) {
      // Sin agenda guardada o sin red: el horario base del panel
    }
    return Agenda.base(dependencia);
  }

  /// Apartados de citas de un día (todas las dependencias: filtrar por
  /// dependencia aquí evita pedir un índice compuesto).
  Future<Set<String>> _apartados(DateTime dia) async {
    await _uidDeSesion(); // las reglas piden sesión para verlos
    final inicio = instanteMunicipio(dia.year, dia.month, dia.day, 0, 0);
    final q = await _raiz
        .collection('citas')
        .where('inicio', isGreaterThanOrEqualTo: Timestamp.fromDate(inicio))
        .where(
          'inicio',
          isLessThan: Timestamp.fromDate(inicio.add(const Duration(days: 1))),
        )
        .get(const GetOptions(source: Source.server))
        .timeout(const Duration(seconds: 10));
    return {for (final d in q.docs) d.id};
  }

  @override
  Future<Set<DateTime>> turnosOcupados(Agenda agenda, DateTime dia) async {
    final tomados = await _apartados(dia);
    return {
      for (final t in agenda.turnos(dia))
        if (List.generate(
          agenda.ventanillas,
          (v) => idCita(agenda.dependencia, t, v + 1),
        ).every(tomados.contains))
          t,
    };
  }

  /// Documentos a Storage (privados: solo el vecino y el personal). Si
  /// Storage aún no está encendido, el documento queda «pendiente» y lo
  /// lleva en papel: nunca se mete la foto en el documento de Firestore,
  /// que con varias fotos pasaría del límite de 1 MB.
  Future<String?> _subirDocumento(
    String uid,
    String solicitudId,
    int i,
    List<int> jpeg,
  ) async {
    if (_sesionDePrueba || _sinSenal) return null;
    try {
      final ref = FirebaseStorage.instance.ref(
        'municipios/$_id/solicitudes/$uid/$solicitudId/'
        '$i-${DateTime.now().millisecondsSinceEpoch}.jpg',
      );
      await ref
          .putData(
            Uint8List.fromList(jpeg),
            SettableMetadata(contentType: 'image/jpeg'),
          )
          .timeout(const Duration(seconds: 40));
      return await ref.getDownloadURL();
    } catch (_) {
      return null;
    }
  }

  static const _llaveUltimaSolicitud = 'ultima_solicitud_ms';

  @override
  Future<Solicitud> enviarSolicitud(NuevaSolicitud nueva, Perfil autor) async {
    final t = nueva.tramite;
    // Apartar una cita necesita al servidor en ese momento: en cola, dos
    // vecinos podrían creer que tienen el mismo turno
    if (_sinSenal) throw const SinSenalParaTramite();
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getInt(_llaveUltimaSolicitud) case final ms?) {
      final falta =
          esperaEntreReportes -
          DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(ms));
      if (falta > Duration.zero) throw EsperaParaReportar(falta);
    }
    final uid = await _uidDeSesion();
    final ref = _raiz.collection('solicitudes').doc();
    final documentos = <DocumentoSolicitud>[
      for (final (i, r) in t.requisitos.indexed)
        DocumentoSolicitud(
          nombre: r,
          url: i < nueva.fotos.length && nueva.fotos[i] != null
              ? await _subirDocumento(uid, ref.id, i, nueva.fotos[i]!)
              : null,
        ),
    ];
    final folio = nuevoFolio('TRM');
    final cita = nueva.cita;

    Map<String, dynamic> datos(String? citaId) => {
      'folio': folio,
      'tramiteId': t.id,
      'tramite': t.nombre,
      'dependencia': t.dependencia,
      'uid': uid,
      'vecinoNombre': autor.nombre,
      'telefono': autor.telefono,
      'canal': 'app',
      'documentos': [for (final d in documentos) d.aMapa()],
      'estado': EstadoSolicitud.recibida.clave,
      // El pago en línea llega con la pasarela; por ahora en ventanilla
      'pago': t.costo > 0
          ? {'monto': t.costo, 'metodo': 'Ventanilla', 'estado': 'pendiente'}
          : null,
      'cita': cita == null ? null : Timestamp.fromDate(cita),
      'citaId': ?citaId,
      'entrega': nueva.entrega.clave,
      'notas': <Map<String, dynamic>>[],
      'creadoEn': FieldValue.serverTimestamp(),
      'actualizadoEn': FieldValue.serverTimestamp(),
    };

    WriteBatch lote(String? citaId) {
      final b = _bd.batch()
        ..set(_raiz.collection('limites').doc('${uid}_tramites'), {
          'ultimo': FieldValue.serverTimestamp(),
        })
        ..set(ref, datos(citaId));
      if (citaId != null) {
        b.set(_raiz.collection('citas').doc(citaId), {
          'dependencia': t.dependencia,
          'inicio': Timestamp.fromDate(cita!),
          'uid': uid,
          'solicitudId': ref.id,
          'creadoEn': FieldValue.serverTimestamp(),
        });
      }
      return b;
    }

    const espera = Duration(seconds: 15);
    if (cita == null) {
      await lote(null).commit().timeout(espera);
    } else {
      // Se prueba ventanilla por ventanilla: si otro vecino apartó la misma
      // en el camino, las reglas rechazan el lote (el apartado ya existe)
      final agenda = await agendaDe(t.dependencia);
      final tomados = await _apartados(relojMunicipio(cita));
      final libres = [
        for (var v = 1; v <= agenda.ventanillas; v++)
          if (!tomados.contains(idCita(t.dependencia, cita, v)))
            idCita(t.dependencia, cita, v),
      ];
      var apartada = false;
      for (final id in libres) {
        try {
          await lote(id).commit().timeout(espera);
          apartada = true;
          break;
        } on FirebaseException catch (e) {
          if (!_negado(e)) rethrow;
        }
      }
      if (!apartada) throw const CitaOcupada();
    }
    await prefs.setInt(
      _llaveUltimaSolicitud,
      DateTime.now().millisecondsSinceEpoch,
    );
    return Solicitud(
      id: ref.id,
      folio: folio,
      tramiteId: t.id,
      tramite: t.nombre,
      dependencia: t.dependencia,
      estado: EstadoSolicitud.recibida,
      documentos: documentos,
      creadoEn: DateTime.now(),
      cita: cita,
      costo: t.costo > 0 ? t.costo : null,
      entrega: nueva.entrega,
    );
  }

  @override
  Stream<List<Solicitud>> misSolicitudes() => _delVecino(
    (uid) => _raiz.collection('solicitudes').where('uid', isEqualTo: uid),
    (q) =>
        [for (final d in q.docs) Solicitud.desdeMapa(d.id, d.data())]
          ..sort((a, b) => b.creadoEn.compareTo(a.creadoEn)),
  );

  @override
  Future<void> corregirDocumentos(
    Solicitud s,
    Map<int, List<int>> fotos,
  ) async {
    if (_sinSenal) throw const SinSenalParaTramite();
    final uid = await _uidDeSesion();
    final documentos = <DocumentoSolicitud>[];
    for (final (i, d) in s.documentos.indexed) {
      final foto = fotos[i];
      if (foto == null) {
        documentos.add(d);
        continue;
      }
      final url = await _subirDocumento(uid, s.id, i, foto);
      if (url == null && !_sesionDePrueba) throw const DocumentoSinSubir();
      documentos.add(DocumentoSolicitud(nombre: d.nombre, url: url));
    }
    await _raiz
        .collection('solicitudes')
        .doc(s.id)
        .update({
          'documentos': [for (final d in documentos) d.aMapa()],
          'estado': EstadoSolicitud.recibida.clave,
          'actualizadoEn': FieldValue.serverTimestamp(),
        })
        .timeout(const Duration(seconds: 15));
  }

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
    // En veda no hay encuestas (las reglas tampoco dejan votar)
    if ((await _vedaVigente()).activa) return const [];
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
    final tel = usuario?.phoneNumber;
    final suyos = <String, QueryDocumentSnapshot<Map<String, dynamic>>>{
      for (final q in [
        _reportesDe(uid),
        if (tel != null && tel.isNotEmpty)
          _raiz
              .collection('reportes')
              .where('telefonoVerificado', isEqualTo: tel),
      ])
        for (final d
            in (await q
                    .get(const GetOptions(source: Source.server))
                    .timeout(espera))
                .docs)
          d.id: d,
    };
    for (final d in suyos.values) {
      final datos = d.data();
      // De lo resuelto se va también la foto y el punto GPS (pueden mostrar
      // su casa); de lo abierto se quedan: son lo que el municipio atiende.
      final resuelto = datos['estado'] == 'resuelto';
      await d.reference
          .update({
            'nombre': 'Cuenta eliminada',
            'telefono': '',
            'direccion': '',
            'telefonoVerificado': FieldValue.delete(),
            if (resuelto && datos.containsKey('foto'))
              'foto': FieldValue.delete(),
            if (resuelto && datos.containsKey('geo'))
              'geo': FieldValue.delete(),
          })
          .timeout(espera);
      final foto = datos['foto'];
      if (resuelto && foto is String && foto.startsWith('http')) {
        try {
          await FirebaseStorage.instance
              .refFromURL(foto)
              .delete()
              .timeout(espera);
        } catch (_) {
          // Foto de otra sesión o ya borrada: el reporte ya no la enlaza
        }
      }
    }

    final propuestas = await _propuestasDe(
      uid,
    ).get(const GetOptions(source: Source.server)).timeout(espera);
    for (final d in propuestas.docs) {
      final p = Propuesta.desdeMapa(d.id, d.data());
      if (p != null) await quitarPropuesta(p);
    }

    final solicitudes = await _raiz
        .collection('solicitudes')
        .where('uid', isEqualTo: uid)
        .get(const GetOptions(source: Source.server))
        .timeout(espera);
    for (final d in solicitudes.docs) {
      await d.reference
          .update({'vecinoNombre': 'Cuenta eliminada', 'telefono': ''})
          .timeout(espera);
    }

    // El perfil de notificaciones (usuarios/{uid}): las reglas no dejan
    // borrarlo, pero sí vaciar lo personal.
    if (!_sesionDePrueba) await Push.instancia.olvidar();
    final perfil = _bd.doc('usuarios/$uid');
    if ((await perfil
            .get(const GetOptions(source: Source.server))
            .timeout(espera))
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

  /// Solo los negocios reales de qboard.mx (menú en vivo); los de ejemplo
  /// viven en el modo demo y aquí se confundirían con negocios reales.
  /// Cuáles son de este municipio lo dice el panel: los comercios con
  /// tienda en qboard (comercios/{id}.qboard.tienda).
  /// Sin comercios dados de alta no hay tiendas: la de prueba (Curva) solo
  /// sale en el modo demo, no en un municipio real.
  @override
  Future<List<Tienda>> tiendasEnLinea() async {
    final slugs = await _slugsQboard();
    if (slugs.isEmpty) return const [];
    return tiendasQboard(slugs: slugs);
  }

  /// Solo los regalos que cargó el municipio. Sin catálogo la tarjeta de
  /// Familia se oculta y la tienda dice que aún no hay negocios.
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
      return propios;
    } catch (_) {
      // Sin permiso o sin red: vacío, nunca negocios inventados
      return const [];
    }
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
      folio: nuevoFolio(prefijo),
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
    // El uid de Firebase, no el id local del perfil: las reglas exigen que
    // el documento sea <certamen>_<uid de la sesión>
    final uid = await _uidDeSesion();
    if (!_sesionDePrueba &&
        (FirebaseAuth.instance.currentUser?.phoneNumber ?? '').isEmpty) {
      throw const VotoSinTelefono();
    }
    final enPanel = _certamenEnPanel(candidata.certamen);
    final ref = _raiz.collection('votos').doc('${enPanel}_$uid');
    final previo = await ref
        .get()
        .timeout(const Duration(seconds: 6))
        .then<bool?>((d) => d.exists, onError: (_) => null);
    final Future<void> escritura;
    if (previo == true) {
      // Cambiar el voto: las reglas solo dejan tocar la candidata y la hora
      escritura = ref.update({
        'candidataId': candidata.id,
        'creadoEn': FieldValue.serverTimestamp(),
      });
    } else {
      escritura = ref.set({
        'certamen': enPanel,
        'candidataId': candidata.id,
        'uid': uid,
        'colonia': vecino.coloniaId,
        'creadoEn': FieldValue.serverTimestamp(),
      });
    }
    try {
      // Sin señal queda en cola y sale solo; un rechazo sí se reporta
      await escritura.timeout(const Duration(seconds: 10));
    } on TimeoutException {
      // En cola
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') throw const VotoSinTelefono();
      rethrow;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('voto_${candidata.certamen}', candidata.id);
  }

  static String _certamenEnPanel(String certamen) =>
      certamen == 'miss' ? 'miss_chiquitita' : certamen;

  /// Primero el servidor (cuenta lo que de verdad llegó); sin señal, la
  /// copia del teléfono.
  @override
  Future<String?> miVoto(String certamen, Perfil vecino) async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final uid = await _uidDeSesion();
      final d = await _raiz
          .collection('votos')
          .doc('${_certamenEnPanel(certamen)}_$uid')
          .get()
          .timeout(const Duration(seconds: 6));
      final id = d.data()?['candidataId'] as String?;
      if (id != null) {
        await prefs.setString('voto_$certamen', id);
        return id;
      }
      if (d.exists == false && !d.metadata.isFromCache) {
        // El servidor no tiene voto: no se presume uno que no llegó
        await prefs.remove('voto_$certamen');
        return null;
      }
    } catch (_) {
      // Sin red o sin permiso: la copia local
    }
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
    Future<List<Map<String, dynamic>>> leer() => _visibles(max: 200).get().then(
      (q) => [
        for (final d in q.docs) {...d.data(), 'id': d.id},
      ],
    );
    final datos = leer().catchError((Object e) {
      if (!_negado(e)) throw e;
      _subirMargen();
      return leer();
    });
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

  /// La ruta que trazó el municipio en el panel para la colonia del vecino.
  /// Sin GPS en los camiones no hay minutos ni calle en vivo: solo la ruta y
  /// sus días. Sin ruta capturada, null (la pantalla lo dice tal cual).
  @override
  Future<RutaBasura?> rutaBasura(String coloniaId) async {
    final colonia = (await colonias())
        .where((c) => c.id == coloniaId)
        .firstOrNull;
    if (colonia == null) return null;
    try {
      final q = await _raiz.collection('rutasBasura').get();
      for (final d in q.docs) {
        final m = d.data();
        final cols = (m['colonias'] as List?)?.whereType<String>() ?? const [];
        if (m['activa'] == false || !cols.contains(colonia.nombre)) continue;
        List<LatLng> puntos(dynamic v) => [
          for (final p in (v as List?) ?? const [])
            if (p is Map && p['lat'] is num && p['lng'] is num)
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
        ]..sort();
        final hoyPasa = dias.contains(fechaMunicipio().weekday);
        return RutaBasura(
          nombre: (m['nombre'] as String?) ?? 'Ruta',
          unidad: (m['unidad'] as String?) ?? '',
          // 0 = «hoy pasa», sin hora estimada (no hay GPS)
          minutos: hoyPasa ? 0 : null,
          cuadras: 0,
          avanzaPor: '',
          dias: dias,
          llegaA: colonia.nombre,
          trazo: trazo,
        );
      }
    } on FirebaseException {
      // Sin permiso o sin red: sin ruta
    }
    return null;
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
