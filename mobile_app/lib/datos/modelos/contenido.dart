// Modelos de las pantallas de contenido (02, 03, 05, 06, 13, 14, 15, 16).
// Todos se construyen desde mapas tolerantes: un campo que falta no debe
// tumbar la pantalla, se muestra vacio.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:latlong2/latlong.dart';

DateTime _fecha(dynamic v) {
  if (v is Timestamp) return v.toDate();
  if (v is String) return DateTime.tryParse(v) ?? DateTime.now();
  return DateTime.now();
}

/// Categorías del panel → tipos de la app.
const _tipoDeCategoria = {
  'concierto': 'Musical',
  'toros': 'Jaripeo',
  'palenque': 'Musical',
  'religioso': 'Religioso',
  'cultural': 'Cultural',
  'infantil': 'Cultural',
  'certamen': 'Certamen',
  'hijos_ausentes': 'Cultural',
};

/// Campos propios de una publicación (`datos`), siempre como texto.
String _dato(Map<String, dynamic> m, String clave) {
  final d = m['datos'];
  return d is Map ? (d[clave]?.toString().trim() ?? '') : '';
}

/// Últimos 10 dígitos: el panel guarda +52…, la app marca sin prefijo.
String? _telefono(Object? v) {
  final d = (v?.toString() ?? '').replaceAll(RegExp(r'\D'), '');
  return d.length < 10 ? null : d.substring(d.length - 10);
}

const _mesesLargos = [
  'enero',
  'febrero',
  'marzo',
  'abril',
  'mayo',
  'junio',
  'julio',
  'agosto',
  'septiembre',
  'octubre',
  'noviembre',
  'diciembre',
];

/// "18 de diciembre, 18:00 hrs" a partir de AAAA-MM-DD y HH:MM
String _cuando(String fecha, String hora) {
  final f = DateTime.tryParse(fecha);
  return [
    if (f != null) '${f.day} de ${_mesesLargos[f.month - 1]}',
    if (hora.isNotEmpty) '$hora hrs',
  ].join(', ');
}

const _meses = [
  'enero',
  'febrero',
  'marzo',
  'abril',
  'mayo',
  'junio',
  'julio',
  'agosto',
  'septiembre',
  'octubre',
  'noviembre',
  'diciembre',
];

String _texto(Map<String, dynamic> m, String clave, [String otra = '']) =>
    (m[clave] as String?) ?? (otra.isEmpty ? '' : (m[otra] as String?) ?? '');

// ─── 02 · Noticias y comunidad ────────────────────────────────────────────

class AvisoParroquial {
  const AvisoParroquial({required this.titulo, required this.detalle});
  final String titulo;
  final String detalle;

  factory AvisoParroquial.desdeMapa(Map<String, dynamic> m) => AvisoParroquial(
    titulo: _texto(m, 'titulo'),
    detalle: [
      _dato(m, 'templo'),
      _cuando(_dato(m, 'fecha'), _dato(m, 'hora')),
      _texto(m, 'mensaje'),
    ].where((x) => x.isNotEmpty).join(' · '),
  );
}

class Esquela {
  const Esquela({
    required this.nombre,
    required this.fallecio,
    required this.misa,
    required this.lugar,
    this.mensaje = '',
  });
  final String nombre;
  final DateTime? fallecio;
  final String misa;
  final String lugar;
  final String mensaje;

  factory Esquela.desdeMapa(Map<String, dynamic> m) {
    final cuando = _cuando(_dato(m, 'fecha'), _dato(m, 'hora'));
    return Esquela(
      nombre: _texto(m, 'titulo'),
      fallecio: DateTime.tryParse(_dato(m, 'fallecio')),
      misa: cuando.isEmpty ? '' : 'Misa · $cuando',
      lugar: _dato(m, 'lugar'),
      mensaje: _texto(m, 'mensaje'),
    );
  }
}

// ─── 03 · Comercio y empleo ───────────────────────────────────────────────

class Comercio {
  const Comercio({
    required this.id,
    required this.nombre,
    required this.categoria,
    required this.direccion,
    this.abierto = true,
    this.calificacion = 0,
    this.resenas = 0,
    this.whatsapp,
    this.descripcion = '',
    this.aceptaUsd = false,
    this.enviosAlExtranjero = false,
    this.qboard,
    this.destacado = false,
    this.vendeAlcohol = false,
  });

  /// Licencia de venta de alcohol: +18 y se respeta la ley seca.
  final bool vendeAlcohol;

  final String id;
  final String nombre;

  /// 'Restaurantes' | 'Servicios' | 'Salud' | 'Tiendas'
  final String categoria;
  final String direccion;
  final bool abierto;
  final double calificacion;
  final int resenas;

  /// 10 digitos. null = el negocio no lo ha compartido.
  final String? whatsapp;
  final String descripcion;
  final bool aceptaUsd;

  /// Aparece en "Envía a tu familia" (06 · Paisanos).
  final bool enviosAlExtranjero;

  /// Enlace a su tienda en qboard.mx, si la tiene.
  final String? qboard;

  /// Paga por aparecer primero. En pantalla siempre dice «Patrocinado».
  final bool destacado;

  bool get enviaPedidos => qboard != null && qboard!.startsWith('http');

  factory Comercio.desdeMapa(String id, Map<String, dynamic> m) => Comercio(
    id: id,
    nombre: _texto(m, 'nombre'),
    categoria: _texto(m, 'categoria', 'giro'),
    direccion: _texto(m, 'direccion'),
    abierto: (m['abierto'] as bool?) ?? _abiertoAhora(m, DateTime.now()),
    calificacion: (m['calificacion'] as num?)?.toDouble() ?? 0,
    resenas: (m['resenas'] as num?)?.toInt() ?? 0,
    whatsapp: _telefono(m['whatsapp']),
    descripcion: _texto(m, 'descripcion'),
    aceptaUsd: (m['aceptaUsd'] as bool?) ?? false,
    enviosAlExtranjero:
        ((m['enviosAlExtranjero'] ?? m['enviaFamilia']) as bool?) ?? false,
    destacado: _destacadoHoy(m, DateTime.now()),
    vendeAlcohol:
        m['licencia'] is Map && (m['licencia'] as Map)['alcohol'] == true,
    qboard:
        (m['qboard'] is Map
                ? (m['qboard'] as Map)['tienda'] ?? (m['qboard'] as Map)['url']
                : m['qboard'])
            as String?,
  );

  /// Horario del panel: `abre`, `cierra` y `dias` (L M X J V S D). Sin
  /// horario se asume abierto, como antes.
  static bool _abiertoAhora(Map<String, dynamic> m, DateTime ahora) {
    final abre = _texto(m, 'abre'), cierra = _texto(m, 'cierra');
    if (abre.isEmpty || cierra.isEmpty) return true;
    final dias = m['dias'];
    if (dias is List &&
        dias.isNotEmpty &&
        !dias.contains(
          const ['L', 'M', 'X', 'J', 'V', 'S', 'D'][ahora.weekday - 1],
        )) {
      return false;
    }
    String dos(int n) => n.toString().padLeft(2, '0');
    final t = '${dos(ahora.hour)}:${dos(ahora.minute)}';
    bool desde = t.compareTo(abre) >= 0, hasta = t.compareTo(cierra) < 0;
    return cierra.compareTo(abre) > 0 ? desde && hasta : desde || hasta;
  }

  /// `destacadoHasta` (AAAA-MM-DD) es el último día pagado.
  static bool _destacadoHoy(Map<String, dynamic> m, DateTime ahora) {
    if (m['destacado'] != true) return false;
    // Quien vende alcohol no se anuncia, aunque pague: la app no sabe la edad
    final licencia = m['licencia'];
    if (licencia is Map && licencia['alcohol'] == true) return false;
    final hasta = DateTime.tryParse(_texto(m, 'destacadoHasta'));
    return hasta == null || ahora.isBefore(hasta.add(const Duration(days: 1)));
  }
}

/// Veda electoral (config/veda, solo la activa un administrador del panel).
/// Mientras dura, la ley suspende la propaganda de gobierno: la app solo
/// muestra noticias de salud y protección civil, y ninguna encuesta.
class Veda {
  const Veda({this.activa = false, this.motivo = ''});
  final bool activa;
  final String motivo;

  static const ninguna = Veda();

  /// Las mismas que deja publicar el panel en veda (CATEGORIAS_EN_VEDA).
  static const categoriasPermitidas = {'Salud', 'Seguridad'};

  /// Decide `activa`, igual que las reglas de Firestore; las fechas del
  /// panel son de referencia.
  factory Veda.desdeMapa(Map<String, dynamic>? m) => m == null
      ? ninguna
      : Veda(activa: m['activa'] == true, motivo: _texto(m, 'motivo'));

  bool permiteNoticia(String categoria) =>
      !activa || categoriasPermitidas.contains(categoria);
}

/// Ley seca del municipio (config/leySeca, la activa el panel).
class LeySeca {
  const LeySeca({this.activa = false, this.motivo = '', this.hasta = ''});
  final bool activa;
  final String motivo;

  /// AAAA-MM-DD, puede venir vacío
  final String hasta;

  static const ninguna = LeySeca();

  factory LeySeca.desdeMapa(Map<String, dynamic>? m) {
    if (m == null) return ninguna;
    final hasta = _texto(m, 'hasta');
    final fin = DateTime.tryParse(hasta);
    final vigente =
        fin == null ||
        DateTime.now().isBefore(fin.add(const Duration(days: 1)));
    return LeySeca(
      activa: m['activa'] == true && vigente,
      motivo: _texto(m, 'motivo'),
      hasta: hasta,
    );
  }

  /// «Ley seca hasta el 3 de nov · Elecciones»
  String get texto {
    final fin = DateTime.tryParse(hasta);
    const meses = [
      'ene',
      'feb',
      'mar',
      'abr',
      'may',
      'jun',
      'jul',
      'ago',
      'sep',
      'oct',
      'nov',
      'dic',
    ];
    return [
      fin == null
          ? 'Ley seca'
          : 'Ley seca hasta el ${fin.day} de ${meses[fin.month - 1]}',
      if (motivo.isNotEmpty) motivo,
    ].join(' · ');
  }
}

class Vacante {
  const Vacante({
    required this.puesto,
    required this.empresa,
    required this.jornada,
    required this.sueldo,
    this.contacto,
    this.requisitos = '',
  });
  final String puesto;
  final String empresa;
  final String jornada;
  final String sueldo;

  /// 10 dígitos
  final String? contacto;
  final String requisitos;

  factory Vacante.desdeMapa(Map<String, dynamic> m) => Vacante(
    puesto: _texto(m, 'titulo'),
    empresa: _dato(m, 'negocio'),
    jornada: _dato(m, 'categoria'),
    sueldo: _dato(m, 'salario'),
    contacto: _telefono(_dato(m, 'contacto')),
    requisitos: _texto(m, 'mensaje'),
  );
}

class Clasificado {
  const Clasificado({
    required this.titulo,
    required this.precio,
    required this.categoria,
    required this.publicado,
    this.contacto,
    this.descripcion = '',
  });
  final String titulo;
  final String precio;

  /// 'Vehículo' | 'Inmueble' | 'Servicio' | 'Otro'
  final String categoria;
  final DateTime publicado;

  /// 10 dígitos
  final String? contacto;
  final String descripcion;

  factory Clasificado.desdeMapa(Map<String, dynamic> m) => Clasificado(
    titulo: _texto(m, 'titulo'),
    precio: _dato(m, 'precio'),
    categoria: _dato(m, 'categoria'),
    publicado: _fecha(m['publicarEn']),
    contacto: _telefono(_dato(m, 'contacto')),
    descripcion: _texto(m, 'mensaje'),
  );
}

/// Trámite que se puede hacer desde Estados Unidos (06 · Paisanos).
class TramitePaisano {
  const TramitePaisano({
    required this.titulo,
    required this.detalle,
    this.categoria = '',
    this.enlace,
  });
  final String titulo;
  final String detalle;

  /// 'Predial' | 'Actas' | 'Pasaportes y apostillas' | 'Otro'
  final String categoria;
  final String? enlace;

  factory TramitePaisano.desdeMapa(Map<String, dynamic> m) {
    final e = _dato(m, 'enlace');
    return TramitePaisano(
      titulo: _texto(m, 'titulo'),
      detalle: _texto(m, 'mensaje'),
      categoria: _dato(m, 'categoria'),
      enlace: e.startsWith('https://') ? e : null,
    );
  }
}

// ─── 05 · Feria ───────────────────────────────────────────────────────────

enum Disponibilidad { disponible, ultimos, agotado }

class EventoFeria {
  const EventoFeria({
    required this.id,
    required this.titulo,
    required this.fecha,
    required this.hora,
    required this.lugar,
    required this.escenario,
    required this.precio,
    this.artista = '',
    this.tipo = 'Musical',
    this.descripcion = '',
    this.foto,
    this.disponibilidad = Disponibilidad.disponible,
  });

  final String id;
  final String titulo;

  /// Artista invitado cuando el evento es un certamen ("con Mario Bautista").
  final String artista;

  /// 'Musical' | 'Certamen' | 'Cultural' | 'Jaripeo' | 'Religioso' | 'Deportivo'
  final String tipo;
  final String descripcion;

  /// Cartel o foto del artista (URL). null = degradado del tipo.
  final String? foto;
  final DateTime fecha;
  final String hora;
  final String lugar;

  /// 'Palenque' | 'Teatro del Pueblo'
  final String escenario;

  /// 0 = gratuito; null = con costo, precio por confirmar.
  final int? precio;

  bool get gratuito => precio == 0;

  /// "Plaza principal · 21:00 hrs" o solo el lugar si no hay hora.
  String get lugarYHora => hora.isEmpty ? lugar : '$lugar · $hora hrs';
  final Disponibilidad disponibilidad;

  factory EventoFeria.desdeMapa(String id, Map<String, dynamic> m) {
    final cupo = (m['cupo'] as num?)?.toInt();
    final vendidos = (m['vendidos'] as num?)?.toInt() ?? 0;
    final quedan = cupo == null ? null : cupo - vendidos;
    return EventoFeria(
      id: id,
      titulo: _texto(m, 'titulo', 'artista'),
      fecha: _fecha(m['fecha']),
      hora: _texto(m, 'hora'),
      lugar: _texto(m, 'lugar', 'sede'),
      escenario: _texto(m, 'escenario'),
      precio: (m['precio'] as num?)?.toInt(),
      // El panel guarda artista = titulo cuando no hay invitado aparte
      artista: _texto(m, 'artista') == _texto(m, 'titulo', 'artista')
          ? ''
          : _texto(m, 'artista'),
      tipo: _texto(m, 'tipo').isNotEmpty
          ? _texto(m, 'tipo')
          : _tipoDeCategoria[_texto(m, 'categoria')] ?? 'Musical',
      descripcion: _texto(m, 'descripcion'),
      foto: m['foto'] as String?,
      disponibilidad: quedan == null
          ? Disponibilidad.disponible
          : quedan <= 0
          ? Disponibilidad.agotado
          : quedan < (cupo! * 0.1)
          ? Disponibilidad.ultimos
          : Disponibilidad.disponible,
    );
  }
}

/// Boleto ya pagado. El QR lleva la misma carga que valida el panel:
/// `MITEOCAL1|<municipio>|<folio>|<pagoId>`
/// Candidata a reina o a Miss Chiquitita.
class Candidata {
  const Candidata({
    required this.id,
    required this.nombre,
    required this.certamen,
    this.foto,
  });

  final String id;
  final String nombre;

  /// 'reina' | 'miss'
  final String certamen;
  final String? foto;

  factory Candidata.desdeMapa(String id, Map<String, dynamic> m) => Candidata(
    id: id,
    nombre: _texto(m, 'nombre'),
    certamen: _texto(m, 'certamen'),
    foto: m['foto'] as String?,
  );
}

class Pase {
  const Pase({
    required this.evento,
    required this.folio,
    required this.pagoId,
    required this.municipioId,
    this.accesos = 1,
  });

  final EventoFeria evento;
  final String folio;
  final String pagoId;
  final String municipioId;
  final int accesos;

  String get carga => 'MITEOCAL1|$municipioId|$folio|$pagoId';
}

// ─── 06 · Paisanos ────────────────────────────────────────────────────────

class Transmision {
  const Transmision({
    required this.titulo,
    required this.lugar,
    required this.espectadores,
    this.enVivo = true,
    this.url,
  });
  final String titulo;
  final String lugar;
  final int espectadores;
  final bool enVivo;
  final String? url;

  factory Transmision.desdeMapa(Map<String, dynamic> m) => Transmision(
    titulo: _texto(m, 'titulo'),
    lugar: _texto(m, 'lugar'),
    espectadores: (m['espectadores'] as num?)?.toInt() ?? 0,
    enVivo: m['estado'] == 'en_vivo',
    url: m['url'] as String?,
  );
}

class ComunidadPaisana {
  const ComunidadPaisana({required this.conectados, required this.estados});
  final int conectados;

  /// De donde se conectan mas, en orden.
  final List<String> estados;
}

// ─── 13 · Agua ────────────────────────────────────────────────────────────

class PasoBitacora {
  const PasoBitacora({
    required this.hora,
    required this.titulo,
    required this.detalle,
    this.estimado = false,
  });
  final String hora;
  final String titulo;
  final String detalle;

  /// Paso que todavia no ocurre (hora estimada).
  final bool estimado;
}

class CorteProgramado {
  const CorteProgramado({
    required this.fecha,
    required this.titulo,
    required this.horario,
  });
  final DateTime fecha;
  final String titulo;
  final String horario;
}

// ─── 14 · Basura en vivo ──────────────────────────────────────────────────

class RutaBasura {
  const RutaBasura({
    required this.nombre,
    required this.unidad,
    required this.minutos,
    required this.cuadras,
    required this.avanzaPor,
    required this.dias,
    this.llegaA = '',
    this.trazo = const [],
    this.enVivo = false,
  });

  final String nombre;
  final String unidad;

  /// true solo cuando hay posición real del camión (hoy, únicamente el
  /// simulador del modo demo). Sin GPS la app no inventa minutos ni calle:
  /// dice qué días pasa y muestra la ruta.
  final bool enVivo;

  /// Minutos estimados para llegar a la calle del vecino. null = hoy no pasa.
  final int? minutos;
  final int cuadras;
  final String avanzaPor;

  /// 1 = lunes … 7 = domingo (DateTime.weekday).
  final List<int> dias;
  final String llegaA;

  /// Recorrido de la unidad por las calles (del primer punto al domicilio).
  final List<LatLng> trazo;
}

// ─── 15 · Cierres y obras ─────────────────────────────────────────────────

enum TipoCierre { total, temporal, obra }

class Cierre {
  const Cierre({
    required this.id,
    required this.tipo,
    required this.calle,
    required this.detalle,
    required this.vigencia,
    this.distanciaM,
    this.rutaAlterna = '',
    this.trazo = const [],
    this.termina,
  });

  /// Último día del cierre (campo «Hasta» del panel). null: sin fecha de fin.
  final DateTime? termina;

  /// ¿Sigue vigente [hoy]? El día de «Hasta» todavía cuenta.
  bool vigenteEn(DateTime hoy) =>
      termina == null ||
      !DateTime(hoy.year, hoy.month, hoy.day).isAfter(termina!);

  /// Copia con la distancia (en metros) del tramo más cercano a [casa].
  Cierre conDistanciaDesde(LatLng? casa) {
    if (casa == null || trazo.isEmpty) return this;
    const d = Distance();
    final m = trazo
        .map((p) => d.as(LengthUnit.Meter, casa, p))
        .reduce((a, b) => a < b ? a : b);
    return Cierre(
      id: id,
      tipo: tipo,
      calle: calle,
      detalle: detalle,
      vigencia: vigencia,
      distanciaM: m.round(),
      rutaAlterna: rutaAlterna,
      trazo: trazo,
      termina: termina,
    );
  }

  /// Los vigentes, del más cercano a [casa] al más lejano.
  static List<Cierre> vigentesCercanos(
    Iterable<Cierre> todos,
    LatLng? casa, {
    DateTime? hoy,
  }) {
    final dia = hoy ?? DateTime.now();
    return [
      for (final c in todos)
        if (c.vigenteEn(dia)) c.conDistanciaDesde(casa),
    ]..sort(
      (a, b) => (a.distanciaM ?? 1 << 30).compareTo(b.distanciaM ?? 1 << 30),
    );
  }

  final String id;
  final TipoCierre tipo;
  final String calle;
  final String detalle;
  final String vigencia;
  final int? distanciaM;
  final String rutaAlterna;

  /// Tramo cerrado, como lo dibuja el panel (obras/{id}.geo).
  final List<LatLng> trazo;

  bool get esObra => tipo == TipoCierre.obra;

  /// Documento obras/{id} que escribe el panel al publicar un cierre.
  factory Cierre.desdeMapa(String id, Map<String, dynamic> m) {
    final tipo = _texto(m, 'tipo').toLowerCase();
    final fin = _texto(m, 'fin');
    final termina = DateTime.tryParse(fin);
    return Cierre(
      id: id,
      tipo: tipo.contains('obra')
          ? TipoCierre.obra
          : tipo.contains('temporal')
          ? TipoCierre.temporal
          : TipoCierre.total,
      calle: _texto(m, 'calle', 'titulo'),
      detalle: _texto(m, 'descripcion'),
      vigencia: termina != null
          ? 'Hasta el ${termina.day} de ${_meses[termina.month - 1]}'
          : fin.isNotEmpty
          ? 'Hasta el $fin'
          : _texto(m, 'inicio'),
      termina: termina == null
          ? null
          : DateTime(termina.year, termina.month, termina.day),
      rutaAlterna: _texto(m, 'rutaAlterna'),
      trazo: [
        for (final g in (m['geo'] as List?) ?? const [])
          if (g is GeoPoint) LatLng(g.latitude, g.longitude),
      ],
    );
  }
}

// ─── 16 · Escuelas ────────────────────────────────────────────────────────

class Escuela {
  const Escuela({required this.id, required this.nombre, required this.nivel});
  final String id;
  final String nombre;
  final String nivel;
}

enum TipoAvisoEscolar { suspension, aviso, examen }

class AvisoEscolar {
  const AvisoEscolar({
    required this.escuelaId,
    required this.tipo,
    required this.texto,
    required this.fecha,
  });
  final String escuelaId;
  final TipoAvisoEscolar tipo;
  final String texto;
  final DateTime fecha;
}
