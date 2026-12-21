/// «Mándale a tu familia»: el paisano compra a un negocio del pueblo y el
/// negocio entrega en casa de su familia, con foto. En esta versión el pago
/// es SIMULADO (como la Feria): no se cobra nada.
library;

/// Tipo de cambio de referencia para mostrar pesos junto a dólares. El
/// precio que manda es el del negocio, en pesos.
const double tipoCambioDemo = 18.15;

/// En qué moneda ve los precios quien manda: con celular de México, pesos;
/// de otro país, dólares (con su equivalente en pesos).
enum Moneda {
  mxn(envio: 70),
  usd(envio: 4);

  const Moneda({required this.envio});

  /// Entrega dentro del municipio.
  final int envio;

  /// Por el celular guardado: 10 dígitos o «+52…» es México.
  static Moneda de(String telefono) =>
      telefono.startsWith('+') && !telefono.startsWith('+52') ? usd : mxn;

  /// «$525» o «$29 USD»
  String texto(int n) => this == usd ? '\$$n USD' : pesos(n);
}

/// Algo que un negocio del pueblo vende para mandar: un ramo, un pastel,
/// una despensa. El negocio pone el precio en pesos.
class Regalo {
  const Regalo({
    required this.id,
    required this.nombre,
    required this.negocio,
    required this.mxn,
    required this.categoria,
    required this.color,
    this.detalle = '',
    this.opciones = const {},
    this.dedicatoria = true,
    this.festivo = false,
    this.disponible = true,
  });

  final String id;
  final String nombre;

  /// «Florería Lupita»
  final String negocio;

  /// «20 personas · calle Hidalgo»
  final String detalle;

  /// Precio del negocio, en pesos.
  final int mxn;

  /// 'Flores' | 'Pasteles' | 'Despensa' | 'Comida'
  final String categoria;

  /// Color de la foto mientras el negocio sube la suya (0xAARRGGBB).
  final int color;

  /// «Sabor» → [Fresa, Durazno, Chocolate]. La primera es la que va.
  final Map<String, List<String>> opciones;

  /// Si lleva tarjeta con mensaje.
  final bool dedicatoria;

  /// Bueno para cualquier fecha especial (10 de mayo, Navidad…).
  final bool festivo;

  /// El negocio lo puede entregar hoy (tiene con qué hacerlo).
  final bool disponible;

  /// En dólares, redondeado hacia arriba: el paisano nunca paga de menos.
  int get usd => (mxn / tipoCambioDemo).ceil();

  int precioEn(Moneda m) => m == Moneda.usd ? usd : mxn;

  factory Regalo.desdeMapa(String id, Map<String, dynamic> m) => Regalo(
    id: id,
    nombre: (m['nombre'] as String?) ?? '',
    negocio: (m['negocio'] as String?) ?? '',
    detalle: (m['detalle'] as String?) ?? '',
    mxn: (m['mxn'] as num?)?.toInt() ?? 0,
    categoria: (m['categoria'] as String?) ?? 'Comida',
    color: (m['color'] as num?)?.toInt() ?? 0xFFD9D4C7,
    opciones: {
      if (m['opciones'] case final Map o)
        for (final e in o.entries)
          if (e.value is List)
            '${e.key}': [for (final v in e.value as List) '$v'],
    },
    dedicatoria: m['dedicatoria'] != false,
    festivo: m['festivo'] == true,
    disponible: m['disponible'] != false,
  );
}

/// A quién se le lleva: se guarda en el teléfono del paisano para la
/// siguiente vez.
class Destinatario {
  const Destinatario({
    required this.nombre,
    required this.parentesco,
    required this.direccion,
    required this.telefono,
  });

  final String nombre;

  /// «Mamá», «Abuela», «Hermano»…
  final String parentesco;
  final String direccion;

  /// 10 dígitos.
  final String telefono;

  String get iniciales => nombre
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .take(2)
      .map((p) => String.fromCharCode(p.runes.first).toUpperCase())
      .join();

  String get nombreCorto => nombre.trim().split(RegExp(r'\s+')).first;

  /// «tu mamá», «tu abuela»; sin parentesco, su nombre.
  String get comoLeDices => switch (parentesco) {
    '' || 'Otro' => nombreCorto,
    final p => 'tu ${p.toLowerCase()}',
  };

  String get telefonoBonito => telefono.length != 10
      ? telefono
      : '${telefono.substring(0, 3)} ${telefono.substring(3, 6)} ${telefono.substring(6)}';

  Map<String, Object> aMapa() => {
    'nombre': nombre,
    'parentesco': parentesco,
    'direccion': direccion,
    'telefono': telefono,
  };

  factory Destinatario.desdeMapa(Map m) => Destinatario(
    nombre: '${m['nombre'] ?? ''}',
    parentesco: '${m['parentesco'] ?? ''}',
    direccion: '${m['direccion'] ?? ''}',
    telefono: '${m['telefono'] ?? ''}',
  );
}

/// En qué va el envío. El orden importa.
enum PasoEnvio {
  pagado('Pagado'),
  preparado('Lo preparó'),
  enCamino('Va en camino'),
  entregado('Entregado');

  const PasoEnvio(this.etiqueta);
  final String etiqueta;
}

/// Un regalo ya pagado. En la demo avanza solo: cada paso tarda
/// [pasoDemo] desde que se pagó, para poder mostrarlo completo en vivo.
class Envio {
  const Envio({
    required this.id,
    required this.regalo,
    required this.para,
    required this.cuando,
    required this.pagadoEn,
    this.eleccion = const {},
    this.dedicatoria = '',
    this.moneda = Moneda.mxn,
  });

  /// Cuánto tarda cada paso en la demo (en pruebas, cero).
  static Duration pasoDemo = const Duration(seconds: 6);

  final String id;
  final Regalo regalo;
  final Destinatario para;

  /// «Mañana», «24 de diciembre»…
  final String cuando;
  final DateTime pagadoEn;

  /// «Sabor» → «Fresa»
  final Map<String, String> eleccion;
  final String dedicatoria;

  /// En la que pagó.
  final Moneda moneda;

  int get total => regalo.precioEn(moneda) + moneda.envio;

  /// Cuándo pasó (o pasará) cada paso.
  DateTime horaDe(PasoEnvio p) => pagadoEn.add(pasoDemo * p.index);

  PasoEnvio pasoEn(DateTime ahora) {
    var actual = PasoEnvio.pagado;
    for (final p in PasoEnvio.values) {
      if (!horaDe(p).isAfter(ahora)) actual = p;
    }
    return actual;
  }

  Map<String, Object> aMapa() => {
    'id': id,
    'regaloId': regalo.id,
    'para': para.aMapa(),
    'cuando': cuando,
    'pagadoEn': pagadoEn.millisecondsSinceEpoch,
    'eleccion': eleccion,
    'dedicatoria': dedicatoria,
    'moneda': moneda.name,
  };

  /// null si el regalo ya no está en el catálogo.
  static Envio? desdeMapa(Map m, Map<String, Regalo> catalogo) {
    final regalo = catalogo[m['regaloId']];
    if (regalo == null) return null;
    return Envio(
      id: '${m['id']}',
      regalo: regalo,
      para: Destinatario.desdeMapa(m['para'] as Map? ?? const {}),
      cuando: '${m['cuando'] ?? ''}',
      pagadoEn: DateTime.fromMillisecondsSinceEpoch(
        (m['pagadoEn'] as num?)?.toInt() ?? 0,
      ),
      eleccion: {
        if (m['eleccion'] case final Map e)
          for (final x in e.entries) '${x.key}': '${x.value}',
      },
      dedicatoria: '${m['dedicatoria'] ?? ''}',
      moneda: m['moneda'] == 'usd' ? Moneda.usd : Moneda.mxn,
    );
  }
}

/// La siguiente fecha en que la gente manda regalos.
class FechaEspecial {
  const FechaEspecial(this.nombre, this.fecha, this.paraQuien);

  /// «10 de mayo», «Navidad»
  final String nombre;
  final DateTime fecha;

  /// Frase para el inicio: «Flores y pasteles de aquí, entregados en casa
  /// de tu mamá.»
  final String paraQuien;

  int diasDesde(DateTime hoy) => DateTime(
    fecha.year,
    fecha.month,
    fecha.day,
  ).difference(DateTime(hoy.year, hoy.month, hoy.day)).inDays;

  /// La más cercana desde [hoy] (incluye hoy).
  static FechaEspecial proxima(DateTime hoy) {
    final h = DateTime(hoy.year, hoy.month, hoy.day);
    List<FechaEspecial> del(int a) => [
      FechaEspecial(
        'San Valentín',
        DateTime(a, 2, 14),
        'Flores y chocolates de aquí, entregados en su puerta.',
      ),
      FechaEspecial(
        '10 de mayo',
        DateTime(a, 5, 10),
        'Flores y pasteles de aquí, entregados en casa de tu mamá.',
      ),
      FechaEspecial(
        'Día del Padre',
        _tercerDomingoDeJunio(a),
        'Birria, pastel o lo que le guste, entregado en su casa.',
      ),
      FechaEspecial(
        'Día de Muertos',
        DateTime(a, 11, 2),
        'Flores de cempasúchil y pan de muerto para el altar de la familia.',
      ),
      FechaEspecial(
        'Navidad',
        DateTime(a, 12, 24),
        'Pastel, despensa o la cena, entregados en casa de tu familia.',
      ),
    ];
    final todas = [...del(h.year), ...del(h.year + 1)]
      ..sort((a, b) => a.fecha.compareTo(b.fecha));
    return todas.firstWhere((f) => !f.fecha.isBefore(h));
  }

  static DateTime _tercerDomingoDeJunio(int a) {
    final uno = DateTime(a, 6, 1);
    final primerDomingo = 1 + (7 - uno.weekday) % 7;
    return DateTime(a, 6, primerDomingo + 14);
  }
}

const mesesLargos = [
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

/// «24 de diciembre»
String fechaLarga(DateTime d) => '${d.day} de ${mesesLargos[d.month - 1]}';

/// «$1,250»
String pesos(int n) =>
    '\$${n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',')}';
