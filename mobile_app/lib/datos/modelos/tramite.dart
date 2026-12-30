import 'package:cloud_firestore/cloud_firestore.dart';

/// Trámites y citas. Misma forma que el panel (panel_nodex/lib/tramites.ts):
/// los nombres de campo y los valores de estado no se cambian.

enum Modalidad {
  enLinea('en_linea', 'En línea', 'Se resuelve sin ir a la oficina.'),
  mixta(
    'mixta',
    'Pides en la app y recoges',
    'Lo solicitas aquí y pasas por él con tu folio.',
  ),
  cita(
    'cita',
    'Con cita',
    'Tienes que ir en persona (firma, entrevista o ceremonia).',
  );

  const Modalidad(this.clave, this.nombre, this.ayuda);
  final String clave;
  final String nombre;
  final String ayuda;

  static Modalidad de(Object? v) =>
      values.where((m) => m.clave == v).firstOrNull ?? Modalidad.mixta;
}

class Tramite {
  const Tramite({
    required this.id,
    required this.dependencia,
    required this.nombre,
    required this.descripcion,
    required this.requisitos,
    required this.costo,
    required this.modalidad,
    required this.dias,
    this.paraPaisanos = false,
  });

  final String id;
  final String dependencia;
  final String nombre;
  final String descripcion;
  final List<String> requisitos;

  /// En pesos; 0 = gratuito.
  final num costo;
  final Modalidad modalidad;

  /// Días hábiles para tenerlo listo.
  final int dias;

  /// Lo puede recoger un familiar con carta poder.
  final bool paraPaisanos;

  bool get conCita => modalidad == Modalidad.cita;

  /// null cuando el panel lo tiene inactivo o le falta lo básico.
  static Tramite? desdeMapa(String id, Map<String, dynamic> m) {
    if (m['activo'] == false) return null;
    final nombre = m['nombre'];
    final dependencia = m['dependencia'];
    if (nombre is! String || dependencia is! String) return null;
    return Tramite(
      id: id,
      dependencia: dependencia,
      nombre: nombre,
      descripcion: (m['descripcion'] as String?) ?? '',
      requisitos: [
        for (final r in (m['requisitos'] as List?) ?? const [])
          if (r is String && r.trim().isNotEmpty) r,
      ],
      costo: (m['costo'] as num?) ?? 0,
      modalidad: Modalidad.de(m['modalidad']),
      dias: (m['dias'] as num?)?.toInt() ?? 0,
      paraPaisanos: m['paraPaisanos'] == true,
    );
  }
}

/// Horario de citas de una dependencia, en hora del municipio.
class Agenda {
  const Agenda({
    required this.dependencia,
    this.dias = const [1, 2, 3, 4, 5],
    this.inicio = '09:00',
    this.fin = '14:00',
    this.minutos = 20,
    this.ventanillas = 1,
    this.inhabiles = const [],
  });

  final String dependencia;

  /// Como en el panel: 0 = domingo … 6 = sábado.
  final List<int> dias;
  final String inicio;
  final String fin;
  final int minutos;

  /// Cuántas citas caben a la misma hora.
  final int ventanillas;

  /// Días sin servicio, «AAAA-MM-DD».
  final List<String> inhabiles;

  factory Agenda.desdeMapa(Map<String, dynamic> m) => Agenda(
    dependencia: (m['dependencia'] as String?) ?? '',
    dias: [
      for (final d in (m['dias'] as List?) ?? const [1, 2, 3, 4, 5])
        if (d is num) d.toInt(),
    ],
    inicio: (m['inicio'] as String?) ?? '09:00',
    fin: (m['fin'] as String?) ?? '14:00',
    minutos: ((m['minutos'] as num?)?.toInt() ?? 20).clamp(5, 240),
    ventanillas: ((m['ventanillas'] as num?)?.toInt() ?? 1).clamp(1, 20),
    inhabiles: [
      for (final d in (m['inhabiles'] as List?) ?? const [])
        if (d is String) d,
    ],
  );

  /// El horario base del panel para las dependencias sin agenda guardada.
  factory Agenda.base(String dependencia) => Agenda(
    dependencia: dependencia,
    minutos: dependencia == 'DIF' ? 45 : 20,
    ventanillas: dependencia == 'Registro Civil' ? 2 : 1,
  );

  /// Los turnos del día [dia] (fecha del municipio: solo cuentan año, mes y
  /// día). Cada turno es un instante real (UTC), para guardarlo tal cual.
  List<DateTime> turnos(DateTime dia) {
    final clave = claveDia(dia);
    // DateTime.weekday: 1 = lunes … 7 = domingo; el panel usa 0 = domingo
    if (!dias.contains(dia.weekday % 7) || inhabiles.contains(clave)) {
      return const [];
    }
    final (hi, mi) = _hora(inicio);
    final (hf, mf) = _hora(fin);
    final fin_ = hf * 60 + mf;
    return [
      for (var t = hi * 60 + mi; t + minutos <= fin_; t += minutos)
        instanteMunicipio(dia.year, dia.month, dia.day, t ~/ 60, t % 60),
    ];
  }

  static (int, int) _hora(String s) {
    final p = s.split(':');
    return (
      int.tryParse(p.first) ?? 9,
      p.length > 1 ? int.tryParse(p[1]) ?? 0 : 0,
    );
  }
}

/// Teocaltiche está en UTC−6 todo el año (México quitó el horario de verano
/// en 2022). Una hora «de reloj» del municipio → instante real.
DateTime instanteMunicipio(int a, int m, int d, int h, int min) =>
    DateTime.utc(a, m, d, h + 6, min);

/// Instante real → hora de reloj del municipio (como UTC «falso»: leer solo
/// year/month/day/hour/minute).
DateTime relojMunicipio(DateTime instante) =>
    instante.toUtc().subtract(const Duration(hours: 6));

String claveDia(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Id del apartado de una cita: uno por ventanilla y hora, así dos vecinos
/// no pueden quedarse con el mismo lugar.
String idCita(String dependencia, DateTime turno, int ventanilla) {
  final r = relojMunicipio(turno);
  final dep = dependencia
      .toLowerCase()
      .replaceAll(RegExp('[áàä]'), 'a')
      .replaceAll(RegExp('[éèë]'), 'e')
      .replaceAll(RegExp('[íìï]'), 'i')
      .replaceAll(RegExp('[óòö]'), 'o')
      .replaceAll(RegExp('[úùü]'), 'u')
      .replaceAll('ñ', 'n')
      .replaceAll(RegExp('[^a-z0-9]+'), '-');
  final hora =
      '${claveDia(r).replaceAll('-', '')}${r.hour.toString().padLeft(2, '0')}${r.minute.toString().padLeft(2, '0')}';
  return '${dep}_${hora}_$ventanilla';
}

enum EstadoSolicitud {
  recibida('recibida', 'Recibida', 'Recibimos tu solicitud.'),
  enRevision('en_revision', 'En revisión', 'Están revisando tus documentos.'),
  faltaDocumento(
    'falta_documento',
    'Falta un documento',
    'Corrige o sube de nuevo un documento.',
  ),
  lista('lista', 'Lista para recoger', 'Pasa por tu trámite con tu folio.'),
  entregada('entregada', 'Entregada', 'Trámite entregado.'),
  rechazada('rechazada', 'Rechazada', 'Tu solicitud no procede.');

  const EstadoSolicitud(this.clave, this.nombre, this.aviso);
  final String clave;
  final String nombre;
  final String aviso;

  static EstadoSolicitud de(Object? v) =>
      values.where((e) => e.clave == v).firstOrNull ?? EstadoSolicitud.recibida;

  bool get cerrada => this == entregada || this == rechazada;
}

enum Entrega {
  oficina('oficina', 'Recojo en la oficina'),
  familiar('familiar', 'Lo recoge un familiar con carta poder'),
  paqueteria('paqueteria', 'Envío por paquetería');

  const Entrega(this.clave, this.nombre);
  final String clave;
  final String nombre;

  static Entrega de(Object? v) =>
      values.where((e) => e.clave == v).firstOrNull ?? Entrega.oficina;
}

class DocumentoSolicitud {
  const DocumentoSolicitud({
    required this.nombre,
    this.url,
    this.estado = 'pendiente',
    this.motivo,
  });

  final String nombre;
  final String? url;

  /// pendiente | aceptado | rechazado
  final String estado;
  final String? motivo;

  bool get rechazado => estado == 'rechazado';

  Map<String, dynamic> aMapa() => {
    'nombre': nombre,
    'url': url,
    'estado': estado,
    if (motivo != null) 'motivo': motivo,
  };

  factory DocumentoSolicitud.desdeMapa(Map m) => DocumentoSolicitud(
    nombre: '${m['nombre'] ?? ''}',
    url: m['url'] as String?,
    estado: (m['estado'] as String?) ?? 'pendiente',
    motivo: m['motivo'] as String?,
  );
}

class Solicitud {
  const Solicitud({
    required this.id,
    required this.folio,
    required this.tramiteId,
    required this.tramite,
    required this.dependencia,
    required this.estado,
    required this.documentos,
    required this.creadoEn,
    this.cita,
    this.costo,
    this.pagado = false,
    this.entrega = Entrega.oficina,
    this.notas = const [],
  });

  final String id;
  final String folio;
  final String tramiteId;
  final String tramite;
  final String dependencia;
  final EstadoSolicitud estado;
  final List<DocumentoSolicitud> documentos;
  final DateTime creadoEn;
  final DateTime? cita;
  final num? costo;
  final bool pagado;
  final Entrega entrega;

  /// Solo las notas que el personal marcó como visibles para el vecino.
  final List<String> notas;

  factory Solicitud.desdeMapa(String id, Map<String, dynamic> m) {
    final pago = m['pago'];
    return Solicitud(
      id: id,
      folio: (m['folio'] as String?) ?? id,
      tramiteId: (m['tramiteId'] as String?) ?? '',
      tramite: (m['tramite'] as String?) ?? 'Trámite',
      dependencia: (m['dependencia'] as String?) ?? '',
      estado: EstadoSolicitud.de(m['estado']),
      documentos: [
        for (final d in (m['documentos'] as List?) ?? const [])
          if (d is Map) DocumentoSolicitud.desdeMapa(d),
      ],
      creadoEn: _fecha(m['creadoEn']) ?? DateTime.now(),
      cita: _fecha(m['cita']),
      costo: pago is Map ? pago['monto'] as num? : null,
      pagado: pago is Map && pago['estado'] == 'pagado',
      entrega: Entrega.de(m['entrega']),
      notas: [
        for (final n in (m['notas'] as List?) ?? const [])
          if (n is Map && n['publica'] == true && n['texto'] is String)
            n['texto'] as String,
      ],
    );
  }

  static DateTime? _fecha(Object? v) => switch (v) {
    Timestamp t => t.toDate(),
    DateTime d => d,
    _ => null,
  };
}

/// Lo que el vecino llena en la app antes de enviar.
class NuevaSolicitud {
  const NuevaSolicitud({
    required this.tramite,
    required this.fotos,
    this.cita,
    this.entrega = Entrega.oficina,
  });

  final Tramite tramite;

  /// Foto (JPEG) por requisito, en el mismo orden; null = lo lleva en papel.
  final List<List<int>?> fotos;
  final DateTime? cita;
  final Entrega entrega;
}

/// La cita ya la tomó alguien más mientras el vecino llenaba la solicitud.
class CitaOcupada implements Exception {
  const CitaOcupada();
}
