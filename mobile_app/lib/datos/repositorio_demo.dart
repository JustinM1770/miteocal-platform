import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/painting.dart' show Color;
import 'package:latlong2/latlong.dart';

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
import 'catalogo_tiendas.dart';
import 'qboard.dart';
import 'simulador_camion.dart';

/// Datos de ejemplo de Teocaltiche para correr la app sin Firebase.
///
/// Las 17 colonias son las reales (backend/seed/config.json). Los centroides,
/// horarios de agua, pozos y dias de basura son APROXIMADOS para el demo:
/// los reales los captura el municipio en el panel.
class RepositorioDemo implements Repositorio {
  RepositorioDemo({this.latencia = const Duration(milliseconds: 250)});

  /// Simula la red para que los estados de carga se vean como en la vida real.
  final Duration latencia;

  final List<Reporte> reportes = [];

  final _cambioReportes = StreamController<void>.broadcast();

  /// Para que «Mis reportes» enseñe las tres etapas sin tener que esperar.
  late List<Reporte> _reportesEjemplo = () {
    final hoy = DateTime.now();
    DateTime hace(int horas) => hoy.subtract(Duration(hours: horas));
    return [
      Reporte(
        id: 'ejemplo-1',
        folio: 'TEC-4821',
        tipo: TipoReporte.fuga,
        colonia: 'Teocaltiche Centro',
        estado: 'en_proceso',
        creadoEn: hace(20),
        descripcion: 'Sale agua de la banqueta, frente a la tienda.',
        respuesta: 'La cuadrilla va mañana a primera hora.',
        historial: [
          PasoReporte(
            estado: EstadoReporte.enProceso,
            fecha: hace(16),
            mensaje: 'La cuadrilla va mañana a primera hora.',
          ),
        ],
      ),
      Reporte(
        id: 'ejemplo-2',
        folio: 'TEC-3307',
        tipo: TipoReporte.luminaria,
        colonia: 'Teocaltiche Centro',
        estado: 'resuelto',
        creadoEn: hace(24 * 9),
        descripcion: 'La lámpara de la esquina no prende.',
        respuesta: 'Se cambió el foco. Gracias por avisar.',
        historial: [
          PasoReporte(
            estado: EstadoReporte.enProceso,
            fecha: hace(24 * 8),
            mensaje: 'Ya lo tiene Alumbrado.',
          ),
          PasoReporte(
            estado: EstadoReporte.resuelto,
            fecha: hace(24 * 7),
            mensaje: 'Se cambió el foco. Gracias por avisar.',
          ),
        ],
      ),
    ];
  }();

  @override
  Stream<List<Reporte>> misReportes() async* {
    List<Reporte> todos() => [...reportes.reversed, ..._reportesEjemplo];
    yield todos();
    yield* _cambioReportes.stream.map((_) => todos());
  }

  // ── Trámites (catálogo sugerido del panel, en memoria)
  static const tramitesDeEjemplo = [
    Tramite(
      id: 'tr1',
      dependencia: 'Registro Civil',
      nombre: 'Copia certificada de acta de nacimiento',
      descripcion: 'Copia de un nacimiento registrado en este municipio.',
      requisitos: ['INE de quien solicita', 'CURP de la persona registrada'],
      costo: 160,
      modalidad: Modalidad.mixta,
      dias: 2,
      paraPaisanos: true,
    ),
    Tramite(
      id: 'tr2',
      dependencia: 'Registro Civil',
      nombre: 'Matrimonio civil',
      descripcion: 'Celebración del matrimonio en oficina o a domicilio.',
      requisitos: [
        'Actas de nacimiento de ambos',
        'INE de ambos',
        'INE de 2 testigos por contrayente',
        'Certificado médico prenupcial',
      ],
      costo: 850,
      modalidad: Modalidad.cita,
      dias: 10,
    ),
    Tramite(
      id: 'tr3',
      dependencia: 'Secretaría General',
      nombre: 'Constancia de residencia',
      descripcion: 'Para trámites escolares, laborales o migratorios.',
      requisitos: ['INE', 'Comprobante de domicilio reciente'],
      costo: 120,
      modalidad: Modalidad.mixta,
      dias: 1,
    ),
    Tramite(
      id: 'tr4',
      dependencia: 'DIF',
      nombre: 'Consulta psicológica',
      descripcion: 'Atención psicológica individual y familiar.',
      requisitos: ['CURP', 'INE del tutor si es menor'],
      costo: 0,
      modalidad: Modalidad.cita,
      dias: 2,
    ),
    Tramite(
      id: 'tr5',
      dependencia: 'Catastro',
      nombre: 'Constancia de no adeudo predial',
      descripcion: 'Para escrituración o venta de inmueble.',
      requisitos: ['Número de cuenta predial', 'INE del propietario'],
      costo: 180,
      modalidad: Modalidad.enLinea,
      dias: 1,
      paraPaisanos: true,
    ),
  ];

  final solicitudes = <Solicitud>[];
  final _cambioSolicitudes = StreamController<void>.broadcast();
  final _citasApartadas = <String>{};

  @override
  Future<List<Tramite>> tramites() => _tras(tramitesDeEjemplo);

  @override
  Future<Agenda> agendaDe(String dependencia) =>
      _tras(Agenda.base(dependencia));

  @override
  Future<Set<DateTime>> turnosOcupados(Agenda agenda, DateTime dia) async {
    await Future.delayed(latencia);
    return {
      for (final t in agenda.turnos(dia))
        if (List.generate(
          agenda.ventanillas,
          (v) => idCita(agenda.dependencia, t, v + 1),
        ).every(_citasApartadas.contains))
          t,
    };
  }

  @override
  Future<Solicitud> enviarSolicitud(NuevaSolicitud nueva, Perfil autor) async {
    await Future.delayed(latencia * 3);
    final t = nueva.tramite;
    if (nueva.cita case final c?) {
      final agenda = Agenda.base(t.dependencia);
      final libre = [
        for (var v = 1; v <= agenda.ventanillas; v++)
          idCita(t.dependencia, c, v),
      ].where((id) => !_citasApartadas.contains(id)).firstOrNull;
      if (libre == null) throw const CitaOcupada();
      _citasApartadas.add(libre);
    }
    final s = Solicitud(
      id: 'sol-${DateTime.now().microsecondsSinceEpoch}',
      folio: nuevoFolio('TRM'),
      tramiteId: t.id,
      tramite: t.nombre,
      dependencia: t.dependencia,
      estado: EstadoSolicitud.recibida,
      documentos: [
        for (final (i, r) in t.requisitos.indexed)
          DocumentoSolicitud(
            nombre: r,
            url: i < nueva.fotos.length && nueva.fotos[i] != null
                ? 'demo'
                : null,
          ),
      ],
      creadoEn: DateTime.now(),
      cita: nueva.cita,
      costo: t.costo > 0 ? t.costo : null,
      entrega: nueva.entrega,
    );
    solicitudes.insert(0, s);
    _cambioSolicitudes.add(null);
    return s;
  }

  @override
  Stream<List<Solicitud>> misSolicitudes() async* {
    yield [...solicitudes];
    yield* _cambioSolicitudes.stream.map((_) => [...solicitudes]);
  }

  @override
  Future<void> corregirDocumentos(
    Solicitud s,
    Map<int, List<int>> fotos,
  ) async {
    await Future.delayed(latencia * 2);
    final i = solicitudes.indexWhere((x) => x.id == s.id);
    if (i < 0) return;
    solicitudes[i] = Solicitud(
      id: s.id,
      folio: s.folio,
      tramiteId: s.tramiteId,
      tramite: s.tramite,
      dependencia: s.dependencia,
      estado: EstadoSolicitud.recibida,
      documentos: [
        for (final (k, d) in s.documentos.indexed)
          fotos.containsKey(k)
              ? DocumentoSolicitud(nombre: d.nombre, url: 'demo')
              : d,
      ],
      creadoEn: s.creadoEn,
      cita: s.cita,
      costo: s.costo,
      entrega: s.entrega,
    );
    _cambioSolicitudes.add(null);
  }

  @override
  Future<void> cerrarSesion() async {}

  @override
  Future<void> anotarTelefonoEnReportes(String telefono) async {}

  @override
  Future<void> borrarMisDatos() async {
    await Future.delayed(latencia * 3);
    reportes.clear();
    solicitudes.clear();
    _cambioSolicitudes.add(null);
    pases.clear();
    _reportesEjemplo = const [];
    _cambioReportes.add(null);
    _propuestas = [];
    _cambioPropuestas.add(null);
  }

  final _cambioPropuestas = StreamController<void>.broadcast();

  /// Una publicada y una que no procedió, para ver los dos finales.
  late List<Propuesta> _propuestas = [
    Propuesta(
      id: 'prop-1',
      tipo: TipoPropuesta.clasificado,
      titulo: 'Bicicleta rodada 26',
      estado: EstadoPropuesta.publicada,
      creadoEn: DateTime.now().subtract(const Duration(days: 2)),
    ),
    Propuesta(
      id: 'prop-2',
      tipo: TipoPropuesta.vacante,
      titulo: 'Ayudante general',
      estado: EstadoPropuesta.rechazada,
      creadoEn: DateTime.now().subtract(const Duration(days: 5)),
      motivo: 'Falta el nombre del negocio. Agrégalo y vuelve a enviarla.',
    ),
  ];

  @override
  Stream<List<Propuesta>> misPropuestas() async* {
    yield List.of(_propuestas);
    yield* _cambioPropuestas.stream.map((_) => List.of(_propuestas));
  }

  @override
  Future<void> enviarPropuesta(NuevaPropuesta nueva, Perfil autor) async {
    await Future.delayed(latencia * 3);
    _propuestas.insert(
      0,
      Propuesta(
        id: 'prop-${DateTime.now().microsecondsSinceEpoch}',
        tipo: nueva.tipo,
        titulo: nueva.titulo,
        estado: EstadoPropuesta.pendiente,
        creadoEn: DateTime.now(),
      ),
    );
    _cambioPropuestas.add(null);
  }

  final _votos = <String, int>{};

  @override
  Future<LeySeca> leySeca() => _tras(LeySeca.ninguna);

  @override
  Future<Veda> veda() => _tras(Veda.ninguna);

  /// Avisos «No tengo agua» de esta sesión (demo: en memoria).
  final avisosSinAgua = <AvisoSinAgua>[];

  @override
  Future<AvisoSinAgua> avisarSinAgua(String coloniaId) async {
    await Future.delayed(latencia);
    final ahora = DateTime.now();
    if (avisosSinAgua.any(
      (a) => ahora.difference(a.creadoEn) < const Duration(minutes: 30),
    )) {
      throw const AvisoSinAguaReciente();
    }
    final a = AvisoSinAgua(
      id: 'agua-${ahora.millisecondsSinceEpoch}',
      coloniaId: coloniaId,
      creadoEn: ahora,
    );
    avisosSinAgua.add(a);
    return a;
  }

  @override
  Future<void> yaRegresoElAgua(AvisoSinAgua aviso) async {
    await Future.delayed(latencia);
    avisosSinAgua.removeWhere((a) => a.id == aviso.id);
  }

  /// Demo: otros 4 vecinos simulados de la colonia, más los propios.
  @override
  Stream<int> vecinosSinAgua(String coloniaId) => Stream.value(
    4 + avisosSinAgua.where((a) => a.coloniaId == coloniaId).length,
  );

  @override
  Future<List<Encuesta>> encuestas() => _tras([
    Encuesta(
      id: 'demo-calle',
      pregunta: '¿Qué calle rehabilitamos primero en 2027?',
      opciones: const ['Hidalgo', 'Morelos', 'Zaragoza', 'Juárez'],
      cierraEn: DateTime.now().add(const Duration(days: 9)),
    ),
  ]);

  @override
  Future<int?> miVotoEncuesta(String encuestaId) async {
    await Future.delayed(latencia);
    return _votos[encuestaId];
  }

  @override
  Future<void> votarEncuesta(
    String encuestaId,
    int opcion, {
    String? colonia,
  }) async {
    await Future.delayed(latencia);
    if (_votos.containsKey(encuestaId)) {
      throw StateError('Ya votaste en esta encuesta.');
    }
    _votos[encuestaId] = opcion;
  }

  @override
  Future<void> quitarPropuesta(Propuesta p) async {
    await Future.delayed(latencia);
    _propuestas.removeWhere((x) => x.id == p.id);
    _cambioPropuestas.add(null);
  }

  @override
  Future<List<TramitePaisano>> tramitesPaisanos() => _tras(const [
    TramitePaisano(
      titulo: 'Pago de predial desde el extranjero',
      detalle:
          'Ten a la mano tu número de cuenta predial. Un familiar puede '
          'recoger el recibo en Tesorería.',
      categoria: 'Predial',
    ),
    TramitePaisano(
      titulo: 'Acta de nacimiento',
      detalle: 'Se tramita en línea con tu CURP y llega a tu correo en PDF.',
      categoria: 'Actas',
      enlace: 'https://www.gob.mx/ActaNacimiento/',
    ),
    TramitePaisano(
      titulo: 'Apostilla de documentos',
      detalle:
          'La hace el Gobierno de Jalisco. Puedes autorizar a un familiar '
          'con una carta poder.',
      categoria: 'Pasaportes y apostillas',
    ),
  ]);

  final List<Pase> pases = [];

  /// certamen → id de candidata
  final Map<String, String> votos = {};

  static const _municipioTeocaltiche = Municipio(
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
      'tramites': true,
    },
    // Paleta del logo de la administración 2024–2027
    tema: TemaMunicipio(
      primary: Color(0xFF1C99D7),
      primarySoft: Color(0xFFE8F5FC),
      success: Color(0xFF49AB35),
      danger: Color(0xFFE30913),
    ),
    prefijoFolio: 'TEC',
  );

  // Por ahora la app solo atiende Teocaltiche.
  Municipio get _municipio => _municipioTeocaltiche;

  final StreamController<Municipio?> _controladorMunicipio =
      StreamController<Municipio?>.broadcast();

  @override
  void cambiarMunicipio(String id) {
    _controladorMunicipio.add(_municipio);
  }

  @override
  Future<List<Municipio>> municipiosDisponibles() =>
      _tras([_municipioTeocaltiche]);

  static const _colonias = [
    Colonia(
      id: 'teocaltiche-centro',
      nombre: 'Teocaltiche Centro',
      zona: 'Centro y zonas tradicionales',
      lat: 21.4271,
      lng: -102.5764,
      horarioAgua: '6:00 – 14:00 hrs',
      pozo: 'El Salitre',
      basura: 'Martes y viernes, 7:00 hrs',
      escuelas: 4,
    ),
    Colonia(
      id: 'el-nejayote',
      nombre: 'El Nejayote',
      zona: 'Centro y zonas tradicionales',
      tipo: 'Barrio tradicional',
      lat: 21.4296,
      lng: -102.5798,
      horarioAgua: '6:00 – 14:00 hrs',
      pozo: 'El Salitre',
      basura: 'Martes y viernes, 8:00 hrs',
      escuelas: 1,
    ),
    Colonia(
      id: 'el-tanque',
      nombre: 'El Tanque',
      zona: 'Centro y zonas tradicionales',
      tipo: 'Barrio tradicional',
      lat: 21.4236,
      lng: -102.5812,
      horarioAgua: '8:00 – 16:00 hrs',
      pozo: 'El Tanque',
      basura: 'Lunes y jueves, 7:30 hrs',
      escuelas: 1,
    ),
    Colonia(
      id: 'el-santuario',
      nombre: 'El Santuario',
      zona: 'Centro y zonas tradicionales',
      tipo: 'Barrio tradicional',
      lat: 21.4249,
      lng: -102.5728,
      horarioAgua: '6:00 – 12:00 hrs',
      pozo: 'El Salitre',
      basura: 'Martes y viernes, 9:00 hrs',
      escuelas: 2,
    ),
    Colonia(
      id: 'bellavista',
      nombre: 'Bellavista',
      zona: 'Colonias y fraccionamientos',
      lat: 21.4318,
      lng: -102.5731,
      horarioAgua: '10:00 – 18:00 hrs',
      pozo: 'San Miguel',
      basura: 'Miércoles y sábado, 7:00 hrs',
      escuelas: 1,
    ),
    Colonia(
      id: 'ctm-los-organos',
      nombre: 'CTM (Los Órganos)',
      zona: 'Colonias y fraccionamientos',
      lat: 21.4342,
      lng: -102.5826,
      horarioAgua: '12:00 – 20:00 hrs',
      pozo: 'Los Órganos',
      basura: 'Lunes y jueves, 9:00 hrs',
      escuelas: 2,
    ),
    Colonia(
      id: 'colinas-de-la-cruz',
      nombre: 'Colinas de la Cruz',
      zona: 'Colonias y fraccionamientos',
      lat: 21.4207,
      lng: -102.5853,
      horarioAgua: '12:00 – 20:00 hrs',
      pozo: 'El Tanque',
      basura: 'Miércoles y sábado, 8:30 hrs',
      escuelas: 1,
    ),
    Colonia(
      id: 'san-miguel-norte',
      nombre: 'San Miguel Norte',
      zona: 'Colonias y fraccionamientos',
      lat: 21.4313,
      lng: -102.5702,
      horarioAgua: '8:00 – 16:00 hrs',
      pozo: 'San Miguel',
      basura: 'Martes y viernes, 10:00 hrs',
      escuelas: 2,
    ),
    Colonia(
      id: 'san-miguel-sur',
      nombre: 'San Miguel Sur',
      zona: 'Colonias y fraccionamientos',
      lat: 21.4281,
      lng: -102.5689,
      horarioAgua: '8:00 – 16:00 hrs',
      pozo: 'San Miguel',
      basura: 'Martes y viernes, 10:30 hrs',
      escuelas: 1,
    ),
    Colonia(
      id: 'tavares',
      nombre: 'Tavares',
      zona: 'Colonias y fraccionamientos',
      lat: 21.4228,
      lng: -102.5671,
      horarioAgua: '10:00 – 18:00 hrs',
      pozo: 'San Miguel',
      basura: 'Lunes y jueves, 10:00 hrs',
      escuelas: 1,
    ),
    Colonia(
      id: 'los-angeles',
      nombre: 'Los Ángeles',
      zona: 'Colonias y fraccionamientos',
      lat: 21.4359,
      lng: -102.5759,
      horarioAgua: '6:00 – 12:00 hrs',
      pozo: 'Los Órganos',
      basura: 'Miércoles y sábado, 9:00 hrs',
      escuelas: 1,
    ),
    Colonia(
      id: 'los-arcos',
      nombre: 'Los Arcos',
      zona: 'Colonias y fraccionamientos',
      lat: 21.4189,
      lng: -102.5776,
      horarioAgua: '10:00 – 18:00 hrs',
      pozo: 'El Tanque',
      basura: 'Lunes y jueves, 8:00 hrs',
      escuelas: 1,
    ),
    Colonia(
      id: 'maravillas',
      nombre: 'Maravillas',
      zona: 'Colonias y fraccionamientos',
      lat: 21.4262,
      lng: -102.5882,
      horarioAgua: '12:00 – 20:00 hrs',
      pozo: 'El Tanque',
      basura: 'Miércoles y sábado, 10:00 hrs',
      escuelas: 0,
    ),
    Colonia(
      id: 'arboledas',
      nombre: 'Arboledas',
      zona: 'Colonias y fraccionamientos',
      tipo: 'Fraccionamiento',
      lat: 21.4378,
      lng: -102.5704,
      horarioAgua: '6:00 – 14:00 hrs',
      pozo: 'San Miguel',
      basura: 'Martes y viernes, 11:00 hrs',
      escuelas: 1,
    ),
    Colonia(
      id: 'magisterial',
      nombre: 'Magisterial',
      zona: 'Colonias y fraccionamientos',
      lat: 21.4221,
      lng: -102.5739,
      horarioAgua: '6:00 – 14:00 hrs',
      pozo: 'El Salitre',
      basura: 'Lunes y jueves, 7:00 hrs',
      escuelas: 2,
    ),
    Colonia(
      id: 'san-pedro',
      nombre: 'San Pedro',
      zona: 'Colonias y fraccionamientos',
      lat: 21.4172,
      lng: -102.5712,
      horarioAgua: '8:00 – 16:00 hrs',
      pozo: 'El Salitre',
      basura: 'Miércoles y sábado, 7:30 hrs',
      escuelas: 1,
    ),
    Colonia(
      id: 'lomas-de-teocaltiche',
      nombre: 'Lomas de Teocaltiche',
      zona: 'Colonias y fraccionamientos',
      tipo: 'Fraccionamiento',
      lat: 21.4398,
      lng: -102.5808,
      horarioAgua: '12:00 – 20:00 hrs',
      pozo: 'Los Órganos',
      basura: 'Lunes y jueves, 11:00 hrs',
      escuelas: 1,
    ),
  ];

  Future<T> _tras<T>(T valor) => Future.delayed(latencia, () => valor);

  /// Cada suscriptor recibe su propio stream, igual que un snapshots() de
  /// Firestore: un widget puede volver a escuchar sin "already listened".
  Stream<T> _flujo<T>(T Function() valor) => Stream.multi((c) {
    _tras(valor()).then((v) {
      c.add(v);
      c.close();
    });
  });

  @override
  Stream<Municipio?> municipio() => Stream.multi((c) {
    _tras(_municipio).then((v) {
      if (!c.isClosed) c.add(v);
      final sub = _controladorMunicipio.stream.listen((m) {
        if (!c.isClosed) c.add(m);
      });
      c.onCancel = () => sub.cancel();
    });
  });

  @override
  Stream<EstadoAgua?> aguaDeHoy({Colonia? colonia}) => _flujo(
    // Demo: falla en el pozo Los Órganos; el resto del municipio tiene agua
    () => colonia?.pozo == 'Los Órganos'
        ? EstadoAgua(
            horario: colonia?.horarioAgua ?? '',
            presion: 0.6,
            calidad: 'Óptima',
            cobertura: '64%',
            activo: false,
            mensaje:
                'Falla en la bomba del pozo Los Órganos. Cuadrilla en sitio desde las 11:40.',
            horaEstimada: '16:00',
            actualizadoEn: DateTime.now().subtract(const Duration(minutes: 12)),
          )
        : EstadoAgua(
            horario: colonia?.horarioAgua ?? '6:00 – 14:00 hrs',
            presion: 2.4,
            calidad: 'Óptima',
            cobertura: '98%',
            activo: true,
            actualizadoEn: DateTime.now().subtract(const Duration(minutes: 35)),
          ),
  );

  @override
  Future<List<Colonia>> colonias() => _tras(_colonias);

  @override
  Stream<List<Aviso>> avisos() {
    final ahora = DateTime.now();
    DateTime hoyA(int h, [int m = 0]) =>
        DateTime(ahora.year, ahora.month, ahora.day, h, m);
    return _flujo(
      () => [
        Aviso(
          id: 'a1',
          servicio: Servicio.agua,
          tipo: 'agua',
          titulo: 'Sin servicio de agua',
          mensaje:
              'Falla en la bomba del pozo Los Órganos. Cuadrilla en sitio desde las 11:40.',
          colonia: 'CTM (Los Órganos)',
          estado: 'sin_servicio',
          horaEstimada: '16:00',
          publicadoEn: ahora.subtract(const Duration(minutes: 12)),
          caducaEn: hoyA(23, 59),
        ),
        Aviso(
          id: 'a2',
          servicio: Servicio.basura,
          tipo: 'basura',
          titulo: 'El camión va con 30 minutos de retraso',
          mensaje: 'La Ruta Centro salió tarde por carga de combustible.',
          colonia: 'Teocaltiche Centro',
          publicadoEn: ahora.subtract(const Duration(minutes: 40)),
          caducaEn: hoyA(12),
        ),
        Aviso(
          id: 'a3',
          servicio: Servicio.cierres,
          tipo: 'cierre',
          titulo: 'Calle Herrera I. Cairo cerrada',
          mensaje:
              'Entre Morelos e Hidalgo por cambio de tubería. Usa Morelos como ruta alterna.',
          publicadoEn: ahora.subtract(const Duration(hours: 5)),
          caducaEn: ahora.add(const Duration(days: 9)),
        ),
        Aviso(
          id: 'pc1',
          servicio: Servicio.proteccionCivil,
          tipo: 'alerta',
          titulo: 'Calor de 38 °C esta tarde',
          mensaje: 'Temperatura máxima entre las 14:00 y las 17:00 hrs.',
          publicadoEn: ahora.subtract(const Duration(minutes: 25)),
          caducaEn: hoyA(23, 59),
          datos: const {
            'nivel': 'Aviso',
            'categoria': 'Calor extremo',
            'recomendacion':
                'Toma agua seguido, evita el sol de 12 a 17 hrs y revisa a los adultos mayores.',
          },
        ),
        Aviso(
          id: 'a4',
          servicio: Servicio.escuelas,
          tipo: 'escuela',
          titulo: 'CBTIS 247 · Suspensión de clases',
          mensaje: 'Viernes sin clases por junta de consejo técnico escolar.',
          publicadoEn: ahora.subtract(const Duration(hours: 3)),
          caducaEn: ahora.add(const Duration(days: 2)),
        ),
        Aviso(
          id: 'a5',
          servicio: Servicio.agua,
          tipo: 'corte',
          // Misma fecha que el primer corte de cortesProgramados().
          titulo:
              'Corte programado · ${_diaCorto(_ahora.add(const Duration(days: 4)))}',
          mensaje:
              'De 8:00 a 16:00 hrs por cambio de tubería en calle Zaragoza. Junta agua desde un día antes.',
          colonia: 'Teocaltiche Centro',
          publicadoEn: ahora.subtract(const Duration(days: 1)),
          caducaEn: _ahora.add(const Duration(days: 5)),
        ),
      ],
    );
  }

  @override
  Stream<List<Noticia>> noticias({int max = 10}) {
    final ahora = DateTime.now();
    return _flujo(
      () => [
        Noticia(
          id: 'n1',
          categoria: 'Cultura',
          fuente: 'Casa de la Cultura',
          titulo:
              'Abren inscripciones a los talleres de música, danza y pintura',
          cuerpo:
              'Para niños desde 6 años, jóvenes y adultos. Las clases son por la tarde y no tienen costo. '
              'Inscríbete en la Casa de la Cultura con una copia de tu CURP.',
          publicadaEn: ahora.subtract(const Duration(hours: 1)),
        ),
        Noticia(
          id: 'n2',
          categoria: 'Obras',
          fuente: 'Obras Públicas',
          titulo: 'Calle Zaragoza lleva 40 % de avance en su rehabilitación',
          cuerpo:
              'Faltan dos semanas de trabajo. La calle sigue cerrada entre Juárez e Hidalgo; '
              'consulta la ruta alterna en Cierres y obras.',
          publicadaEn: ahora.subtract(const Duration(hours: 3)),
        ),
        Noticia(
          id: 'n3',
          categoria: 'Salud',
          fuente: 'DIF Municipal',
          titulo: 'Jornada de vacunación gratuita este sábado en el DIF',
          cuerpo:
              'De 9:00 a 14:00 hrs. Lleva tu cartilla de vacunación y una identificación.',
          publicadaEn: ahora.subtract(const Duration(hours: 6)),
        ),
      ].take(max).toList(),
    );
  }

  /// Solo 911 es real. El resto queda pendiente hasta que el ayuntamiento
  /// confirme cada numero (backend/seed/config.json).
  @override
  Future<List<ContactoEmergencia>> emergencias() => _tras(const [
    ContactoEmergencia(id: 'policia', nombre: 'Policía Municipal'),
    ContactoEmergencia(id: 'cruz-roja', nombre: 'Cruz Roja'),
    ContactoEmergencia(id: 'proteccion', nombre: 'Protección Civil'),
    ContactoEmergencia(id: 'sapas', nombre: 'Agua Potable · SAPAS'),
    ContactoEmergencia(
      id: 'emergencias',
      nombre: 'Emergencias',
      telefono: '911',
    ),
  ]);

  @override
  Future<Reporte> enviarReporte(NuevoReporte nuevo, Perfil autor) async {
    await Future.delayed(latencia * 3);
    final colonia = _colonias.where((c) => c.id == nuevo.coloniaId).firstOrNull;
    final folio = nuevoFolio('TEC');
    final reporte = Reporte(
      id: folio,
      folio: folio,
      tipo: nuevo.tipo,
      colonia: colonia?.nombre ?? nuevo.coloniaId,
      estado: 'recibido',
      creadoEn: DateTime.now(),
      descripcion: nuevo.descripcion,
      foto: nuevo.fotoJpeg == null ? null : Uint8List.fromList(nuevo.fotoJpeg!),
    );
    reportes.add(reporte);
    _cambioReportes.add(null);
    return reporte;
  }

  // ── Contenido de ejemplo para las pantallas 02–16. Nombres de personas,
  // negocios y eventos INVENTADOS para el demo.

  DateTime get _ahora => DateTime.now();

  @override
  Future<List<AvisoParroquial>> avisosParroquiales() => _tras(const [
    AvisoParroquial(
      titulo: 'Misa dominical · 7:00 hrs',
      detalle: 'Parroquia de San Miguel Arcángel',
    ),
    AvisoParroquial(
      titulo: 'Rosario · 19:00 hrs',
      detalle: 'Santuario de Guadalupe, de lunes a sábado',
    ),
  ]);

  @override
  Future<List<Esquela>> esquelas() => _tras([
    Esquela(
      nombre: 'Sr. Juan Pérez Ramírez',
      fallecio: _ahora.subtract(const Duration(days: 1)),
      misa: 'Misa de cuerpo presente · Hoy 18:00 hrs',
      lugar: 'Parroquia de San Miguel Arcángel',
    ),
  ]);

  @override
  Future<List<Tienda>> tiendasEnLinea() async => [
    // Los reales de qboard primero; si no hay red, solo los de ejemplo
    ...await tiendasQboard(),
    ...await _tras(tiendasDeEjemplo),
  ];

  @override
  Future<List<Regalo>> regalos() => _tras(regalosDeEjemplo);

  /// Negocios de ejemplo para la demo (también los usa Firebase mientras el
  /// municipio no cargue los suyos).
  static const regalosDeEjemplo = [
    Regalo(
      id: 'r1',
      nombre: 'Ramo de 24 rosas',
      negocio: 'Florería Primavera',
      detalle: 'Con follaje y moño · plaza principal',
      mxn: 690,
      categoria: 'Flores',
      color: 0xFFDE5D6F,
      opciones: {
        'Color': ['Rojas', 'Rosas', 'Blancas'],
      },
      festivo: true,
    ),
    Regalo(
      id: 'r2',
      nombre: 'Pastel tres leches',
      negocio: 'Pastelería La Esperanza',
      detalle: '20 personas · calle Hidalgo',
      mxn: 525,
      categoria: 'Pasteles',
      color: 0xFFECB87E,
      opciones: {
        'Sabor': ['Fresa', 'Durazno', 'Chocolate'],
      },
      festivo: true,
    ),
    Regalo(
      id: 'r3',
      nombre: 'Despensa completa',
      negocio: 'Abarrotes Don Chuy',
      detalle: 'Arroz, frijol, aceite, azúcar, café y 13 cosas más',
      mxn: 995,
      categoria: 'Despensa',
      color: 0xFF72A867,
      dedicatoria: false,
    ),
    Regalo(
      id: 'r4',
      nombre: 'Birria para 6',
      negocio: 'Birriería El Güero',
      detalle: '1.5 kg con consomé y tortillas',
      mxn: 760,
      categoria: 'Comida',
      color: 0xFFB25B3A,
      opciones: {
        'Carne': ['Res', 'Chivo'],
      },
    ),
    Regalo(
      id: 'r5',
      nombre: 'Girasoles en jarrón',
      negocio: 'Florería Primavera',
      detalle: '12 girasoles · el jarrón se queda',
      mxn: 450,
      categoria: 'Flores',
      color: 0xFFE9B949,
      festivo: true,
    ),
    Regalo(
      id: 'r6',
      nombre: 'Pastel de chocolate',
      negocio: 'Pastelería La Esperanza',
      detalle: '15 personas · calle Hidalgo',
      mxn: 480,
      categoria: 'Pasteles',
      color: 0xFF7B4B3A,
      festivo: true,
    ),
    Regalo(
      id: 'r7',
      nombre: 'Pozole para 4',
      negocio: 'Cocina Doña Mary',
      detalle: 'Rojo, con tostadas · solo fines de semana',
      mxn: 380,
      categoria: 'Comida',
      color: 0xFFC2452D,
      disponible: false,
    ),
  ];

  static const _comercios = [
    Comercio(
      id: 'c1',
      nombre: 'Farmacia del Centro',
      categoria: 'Salud',
      direccion: 'Hidalgo 12, Centro',
      calificacion: 4.8,
      resenas: 89,
      destacado: true,
    ),
    Comercio(
      id: 'c2',
      nombre: 'Tacos El Portal',
      categoria: 'Restaurantes',
      direccion: 'Morelos 8, El Tanque',
      calificacion: 4.9,
      resenas: 212,
    ),
    Comercio(
      id: 'c3',
      nombre: 'Abarrotes Don Chuy',
      categoria: 'Tiendas',
      direccion: 'Juárez 30, San Miguel Norte',
      calificacion: 4.5,
      resenas: 41,
    ),
    Comercio(
      id: 'c4',
      nombre: 'Taller Mecánico Hermanos',
      categoria: 'Servicios',
      direccion: 'Carretera a Villa Hidalgo km 1',
      calificacion: 4.6,
      resenas: 27,
    ),
    Comercio(
      id: 'c5',
      nombre: 'Muebles Teocaltiche',
      categoria: 'Tiendas',
      direccion: 'Zaragoza 51, Centro',
      calificacion: 4.7,
      resenas: 64,
      descripcion:
          'Envía muebles a tu familia, entrega a domicilio en el municipio.',
      aceptaUsd: true,
      enviosAlExtranjero: true,
    ),
    Comercio(
      id: 'c6',
      nombre: 'Florería Primavera',
      categoria: 'Tiendas',
      direccion: 'Plaza principal, Centro',
      calificacion: 4.9,
      resenas: 103,
      descripcion:
          'Arreglos y flores a domicilio. Pago con tarjeta internacional.',
      aceptaUsd: true,
      enviosAlExtranjero: true,
      qboard: 'https://qboard.mx',
      destacado: true,
    ),
  ];

  @override
  Future<List<Comercio>> comercios() => _tras(_comercios);

  @override
  Future<List<Comercio>> destacados() =>
      _tras(_comercios.where((c) => c.destacado).toList());

  @override
  Future<List<Vacante>> vacantes() => _tras(const [
    Vacante(
      puesto: 'Cajero/a de tienda',
      empresa: 'Abarrotes Don Chuy',
      jornada: 'Tiempo completo',
      sueldo: '\$6,500 / mes',
      requisitos: 'Experiencia en caja y trato amable. De lunes a sábado.',
    ),
    Vacante(
      puesto: 'Auxiliar administrativo',
      empresa: 'Despacho contable (demo)',
      jornada: 'Medio tiempo',
      sueldo: '\$5,000 / mes',
    ),
  ]);

  @override
  Future<List<Clasificado>> clasificados() => _tras([
    Clasificado(
      titulo: 'Camioneta 2019 en buen estado',
      precio: '\$185,000',
      categoria: 'Vehículo',
      descripcion: 'Un solo dueño, factura original y tenencias al día.',
      publicado: _ahora.subtract(const Duration(days: 2)),
    ),
    Clasificado(
      titulo: 'Se renta casa, 3 recámaras, Centro',
      precio: '\$4,500 / mes',
      categoria: 'Inmueble',
      descripcion: 'A dos cuadras de la plaza. Agua y luz aparte.',
      publicado: _ahora.subtract(const Duration(days: 1)),
    ),
  ]);

  /// Feria del 30 de octubre al 16 de noviembre de 2026.
  /// Programa oficial de la Feria de Teocaltiche 2026 (30 oct – 12 nov),
  /// dado por el municipio. Los precios de la Plaza de Toros aún no se
  /// publican: precio null = "por confirmar".
  static final _eventos = <EventoFeria>[
    _plaza(
      'e01',
      30,
      'Inauguración · Certamen Srita. Teocaltiche',
      artista: 'Mario Bautista',
      tipo: 'Certamen',
      descripcion:
          'Arranca la feria con la elección de Srita. Teocaltiche 2026 y la presentación de Mario Bautista.',
    ),
    _plaza(
      'e02',
      31,
      'Certamen Miss Chiquitita',
      artista: 'Tributo Las Guerreras del K-pop',
      tipo: 'Certamen',
      descripcion:
          'Las niñas del municipio compiten por la corona de Miss Chiquitita. Después, tributo a Las Guerreras del K-pop.',
    ),
    _plaza(
      'e03',
      1,
      'Los Cadetes de Linares',
      descripcion: 'Música norteña en la plaza principal.',
    ),
    _plaza(
      'e04',
      2,
      'Talentos Locales',
      tipo: 'Cultural',
      descripcion: _talentos,
    ),
    _plaza(
      'e05',
      3,
      'Talentos Locales',
      tipo: 'Cultural',
      descripcion: _talentos,
    ),
    _plaza(
      'e06',
      4,
      'Talentos Locales',
      tipo: 'Cultural',
      descripcion: _talentos,
    ),
    _toros(
      'e07',
      5,
      'Jaripeo con Ulises Quintero',
      tipo: 'Jaripeo',
      descripcion: 'Jaripeo y música en la Plaza de Toros.',
    ),
    _toros(
      'e08',
      6,
      'Lenin Ramírez',
      descripcion: 'Concierto en la Plaza de Toros.',
    ),
    _toros(
      'e09',
      7,
      'La Adictiva',
      descripcion: 'Banda sinaloense en la Plaza de Toros.',
    ),
    _toros(
      'e10',
      8,
      'La Arrolladora Banda El Limón',
      descripcion: 'Banda sinaloense en la Plaza de Toros.',
    ),
    _plaza(
      'e11',
      9,
      'La Sonora Dinamita',
      descripcion: 'Cumbia en la plaza principal.',
    ),
    _plaza(
      'e12',
      10,
      'Banda La Fresa',
      descripcion: 'Banda en la plaza principal.',
    ),
    _plaza(
      'e13',
      11,
      'Joss Favela',
      descripcion: 'Concierto en la plaza principal.',
    ),
    _plaza(
      'e14',
      12,
      'Talentos Locales',
      tipo: 'Cultural',
      descripcion: 'Cierre de la feria con artistas de Teocaltiche.',
    ),
  ];

  static const _talentos =
      'Artistas de Teocaltiche en el escenario de la plaza.';

  static DateTime _dia(int d) => DateTime(2026, d >= 30 ? 10 : 11, d);

  /// Gratuito en la plaza.
  static EventoFeria _plaza(
    String id,
    int dia,
    String titulo, {
    String artista = '',
    String tipo = 'Musical',
    String descripcion = '',
  }) => EventoFeria(
    id: id,
    titulo: titulo,
    artista: artista,
    tipo: tipo,
    descripcion: descripcion,
    fecha: _dia(dia),
    hora: '',
    lugar: 'Plaza principal',
    escenario: 'Plaza principal',
    precio: 0,
  );

  /// Con costo en la Plaza de Toros.
  static EventoFeria _toros(
    String id,
    int dia,
    String titulo, {
    String tipo = 'Musical',
    String descripcion = '',
  }) => EventoFeria(
    id: id,
    titulo: titulo,
    tipo: tipo,
    descripcion: descripcion,
    fecha: _dia(dia),
    hora: '',
    lugar: 'Plaza de Toros',
    escenario: 'Plaza de Toros',
    precio: null,
  );

  @override
  Future<List<EventoFeria>> eventosFeria() => _tras(_eventos);

  @override
  Future<Pase> comprarBoleto(EventoFeria evento, Perfil comprador) async {
    await Future.delayed(latencia * 3);
    final pase = Pase(
      evento: evento,
      folio: nuevoFolio('TEC'),
      pagoId: 'demo-${DateTime.now().millisecondsSinceEpoch}',
      municipioId: _municipio.id,
    );
    pases.insert(0, pase);
    return pase;
  }

  @override
  Future<List<Pase>> misPases(Perfil vecino) => _tras(List.of(pases));

  /// Candidatas reales de la Feria 2026 (dadas por el municipio).
  static const _candidatas = [
    Candidata(id: 'r1', nombre: 'Nicole Ramírez', certamen: 'reina'),
    Candidata(id: 'r2', nombre: 'Allison Ramírez', certamen: 'reina'),
    Candidata(id: 'r3', nombre: 'Alondra Ruvalcaba', certamen: 'reina'),
    Candidata(id: 'r4', nombre: 'Daira Espinola', certamen: 'reina'),
    Candidata(id: 'm1', nombre: 'Alexa', certamen: 'miss'),
    Candidata(id: 'm2', nombre: 'Paulina', certamen: 'miss'),
    Candidata(id: 'm3', nombre: 'Geisel', certamen: 'miss'),
    Candidata(id: 'm4', nombre: 'Victoria', certamen: 'miss'),
    Candidata(id: 'm5', nombre: 'Irlanda', certamen: 'miss'),
  ];

  @override
  Future<List<Candidata>> candidatas(String certamen) =>
      _tras(_candidatas.where((c) => c.certamen == certamen).toList());

  @override
  Future<void> votar(Candidata candidata, Perfil vecino) async {
    await _tras(null);
    votos[candidata.certamen] = candidata.id;
  }

  @override
  Future<String?> miVoto(String certamen, Perfil vecino) =>
      _tras(votos[certamen]);

  @override
  Future<Transmision?> transmisionEnVivo() {
    // Al aire solo los domingos de 18 a 21 hrs; el resto de la semana se
    // anuncia la próxima. Antes decía «en vivo» siempre.
    final a = _ahora;
    final alAire = a.weekday == DateTime.sunday && a.hour >= 18 && a.hour < 21;
    return _tras(
      Transmision(
        titulo: 'Serenata dominical · Plaza principal',
        lugar: alAire
            ? 'Transmisión desde Teocaltiche'
            : 'Cada domingo a las 18:00 hrs',
        espectadores: 412,
        enVivo: alAire,
      ),
    );
  }

  @override
  Future<ComunidadPaisana?> comunidadPaisana() => _tras(
    const ComunidadPaisana(
      conectados: 2341,
      estados: ['California', 'Illinois', 'Texas'],
    ),
  );

  @override
  Future<List<PasoBitacora>> bitacoraAgua({Colonia? colonia}) => _tras(const [
    PasoBitacora(
      hora: '06:00',
      titulo: 'Servicio iniciado',
      detalle: 'El pozo comenzó a bombear a la red.',
    ),
    PasoBitacora(
      hora: '09:30',
      titulo: 'Presión estable',
      detalle: 'Lectura de 2.4 bar en la red.',
    ),
    PasoBitacora(
      hora: '14:00',
      titulo: 'Fin del turno',
      detalle: 'Hora estimada de cierre del servicio.',
      estimado: true,
    ),
  ]);

  @override
  Future<List<CorteProgramado>> cortesProgramados() => _tras([
    CorteProgramado(
      fecha: _ahora.add(const Duration(days: 4)),
      titulo: 'Cambio de tubería · calle Zaragoza',
      horario: '8:00 a 16:00 hrs',
    ),
    CorteProgramado(
      fecha: _ahora.add(const Duration(days: 11)),
      titulo: 'Mantenimiento del pozo El Salitre',
      horario: '6:00 a 12:00 hrs',
    ),
  ]);

  @override
  Future<RutaBasura?> rutaBasura(String coloniaId) {
    final c = _colonias.where((c) => c.id == coloniaId).firstOrNull;
    final dias = _diasDeBasura(c?.basura ?? '');
    final hoyPasa = dias.contains(_ahora.weekday);
    final e = SimuladorCamion.en(DateTime.now());
    return _tras(
      RutaBasura(
        nombre:
            'Ruta ${c?.zona.startsWith('Centro') == true ? 'Centro' : 'Colonias'}',
        unidad: SimuladorCamion.unidad,
        minutos: hoyPasa ? e.minutos : null,
        cuadras: e.cuadras,
        avanzaPor: e.calle,
        dias: dias,
        llegaA: c?.nombre ?? '',
        trazo: SimuladorCamion.rutaHacia(
          LatLng(c?.lat ?? 21.4271, c?.lng ?? -102.5764),
        ),
        enVivo: true,
      ),
    );
  }

  /// «viernes 25»
  static String _diaCorto(DateTime d) =>
      '${const ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'][d.weekday - 1]} ${d.day}';

  /// "Martes y viernes, 7:00 hrs" → [2, 5]
  static List<int> _diasDeBasura(String texto) {
    const nombres = {
      'lunes': 1,
      'martes': 2,
      'miércoles': 3,
      'jueves': 4,
      'viernes': 5,
      'sábado': 6,
      'domingo': 7,
    };
    final t = texto.toLowerCase();
    return [
      for (final e in nombres.entries)
        if (t.contains(e.key)) e.value,
    ];
  }

  @override
  Future<List<Cierre>> cierres() => _tras([
    Cierre(
      id: 'o1',
      tipo: TipoCierre.total,
      calle: 'Calle Zaragoza',
      detalle: 'Entre Juárez e Hidalgo, por rehabilitación de pavimento.',
      vigencia: 'Hasta el ${fechaLarga(_ahora.add(const Duration(days: 14)))}',
      distanciaM: 350,
      rutaAlterna: 'Toma Morelos y regresa por Hidalgo.',
      trazo: const [LatLng(21.4277, -102.5790), LatLng(21.4277, -102.5764)],
    ),
    Cierre(
      id: 'o2',
      tipo: TipoCierre.obra,
      calle: 'Av. Juárez',
      detalle: 'Un carril cerrado en dirección norte, de 8:00 a 18:00 hrs.',
      vigencia: 'Hasta el ${fechaLarga(_ahora.add(const Duration(days: 23)))}',
      distanciaM: 700,
      rutaAlterna: 'Usa el carril sur con precaución.',
      trazo: const [LatLng(21.4300, -102.5752), LatLng(21.4300, -102.5722)],
    ),
    Cierre(
      id: 'o3',
      tipo: TipoCierre.temporal,
      calle: 'Calles del centro',
      detalle: 'Cierre por evento cultural en la plaza principal.',
      vigencia:
          '${_diaCorto(_ahora.add(const Duration(days: 3)))}, 10:00 a 14:00',
      distanciaM: 900,
      rutaAlterna: 'Circula por el libramiento.',
      trazo: const [LatLng(21.4262, -102.5771), LatLng(21.4249, -102.5771)],
    ),
  ]);

  @override
  Future<List<Escuela>> escuelas() => _tras(const [
    Escuela(
      id: 'prepa',
      nombre: 'Preparatoria Regional',
      nivel: 'Bachillerato',
    ),
    Escuela(
      id: 'secu',
      nombre: 'Secundaria Técnica',
      nivel: 'Educación secundaria',
    ),
    Escuela(
      id: 'prim',
      nombre: 'Primaria Benito Juárez',
      nivel: 'Educación primaria',
    ),
    Escuela(
      id: 'kinder',
      nombre: 'Jardín de Niños Rosaura Zapata',
      nivel: 'Preescolar',
    ),
  ]);

  @override
  Future<List<AvisoEscolar>> avisosEscolares() => _tras([
    AvisoEscolar(
      escuelaId: 'prepa',
      tipo: TipoAvisoEscolar.suspension,
      texto:
          'Viernes: no hay clases por junta de consejo técnico escolar. Se reanudan el lunes.',
      fecha: _ahora.subtract(const Duration(hours: 3)),
    ),
    AvisoEscolar(
      escuelaId: 'secu',
      tipo: TipoAvisoEscolar.aviso,
      texto: 'Entrega de boletas el lunes de 9:00 a 13:00 hrs en cada aula.',
      fecha: _ahora.subtract(const Duration(days: 1)),
    ),
    AvisoEscolar(
      escuelaId: 'prepa',
      tipo: TipoAvisoEscolar.examen,
      texto: 'El examen de ingreso será el próximo lunes a las 8:00 hrs.',
      fecha: _ahora.subtract(const Duration(days: 2)),
    ),
  ]);
}
