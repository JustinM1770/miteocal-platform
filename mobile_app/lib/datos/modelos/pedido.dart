/// Pedir a un negocio del pueblo desde la app: menú, carrito, entrega o
/// recoger, y seguimiento. Por dentro lo opera qboard.mx; en esta versión
/// los negocios y el pago son SIMULADOS.
library;

import 'regalo.dart' show pesos;

/// Un negocio que recibe pedidos en línea (su tienda en qboard).
class Tienda {
  const Tienda({
    required this.id,
    required this.nombre,
    required this.giro,
    required this.color,
    required this.menu,
    this.direccion = '',
    this.telefono,
    this.minutos = 35,
    this.envio = 25,
    this.minimo = 0,
    this.abierta = true,
    this.calificacion = 0,
    this.aDomicilio = true,
    this.slugQboard,
    this.idQboard,
    this.portada,
    this.pagos = const [Pago.efectivo, Pago.tarjeta],
    this.llaveMercadoPago,
  });

  final String id;
  final String nombre;

  /// «Pizzas», «Tacos», «Café»…
  final String giro;

  /// Color de la portada mientras sube su foto (0xAARRGGBB).
  final int color;
  final List<Producto> menu;
  final String direccion;

  /// 10 dígitos, para llamar o WhatsApp.
  final String? telefono;

  /// Tiempo típico desde que acepta hasta que entrega.
  final int minutos;

  /// Costo de entrega a domicilio, en pesos.
  final int envio;

  /// Pedido mínimo, en pesos (0 = sin mínimo).
  final int minimo;
  final bool abierta;
  final double calificacion;

  /// Si no, solo «Paso por él».
  final bool aDomicilio;

  /// Su tienda en qboard.mx. Si lo tiene, es un negocio REAL: el menú sale en
  /// vivo de qboard. Si no, es de ejemplo.
  final String? slugQboard;

  /// Su número de negocio en qboard (para mandarle el pedido).
  final int? idQboard;

  /// Foto de portada (URL), si el negocio subió una.
  final String? portada;

  /// Cómo se le puede pagar. Los reales: lo que tiene activo en qboard.
  final List<Pago> pagos;

  /// Llave PÚBLICA de Mercado Pago del negocio (la que usa el formulario de
  /// tarjeta). Sin ella no hay pago con tarjeta en línea.
  final String? llaveMercadoPago;

  bool get esReal => slugQboard != null;

  /// Las secciones del menú en el orden en que aparecen.
  List<String> get secciones => {
    for (final p in menu)
      if (p.seccion.isNotEmpty) p.seccion,
  }.toList();

  Producto? producto(String id) => menu.where((p) => p.id == id).firstOrNull;
}

/// Algo del menú. El precio es en pesos.
class Producto {
  const Producto({
    required this.id,
    required this.nombre,
    required this.mxn,
    this.descripcion = '',
    this.seccion = '',
    this.grupos = const [],
    this.disponible = true,
    this.imagen,
  });

  final String id;
  final String nombre;
  final int mxn;
  final String descripcion;

  /// «Pizzas», «Bebidas»…
  final String seccion;

  /// «Tamaño», «Orilla»… se elige uno de cada grupo.
  final List<GrupoOpciones> grupos;

  /// false cuando al negocio se le acabó con qué hacerlo (sus insumos).
  final bool disponible;

  /// Foto del producto (URL), si tiene.
  final String? imagen;

  /// Si alguna opción cambia el precio («Desde $159»).
  bool get precioVariable =>
      grupos.any((g) => g.opciones.any((o) => o.extra != 0));

  /// Lo que va si no se elige nada: la primera de cada grupo.
  Map<String, String> get eleccionInicial => {
    for (final g in grupos)
      if (g.opciones.isNotEmpty) g.nombre: g.opciones.first.nombre,
  };

  /// Precio con lo elegido (cada opción puede sumar).
  int precioCon(Map<String, String> eleccion) {
    var total = mxn;
    for (final g in grupos) {
      final o = g.opciones.where((o) => o.nombre == eleccion[g.nombre]);
      if (o.isNotEmpty) total += o.first.extra;
    }
    return total;
  }
}

class GrupoOpciones {
  const GrupoOpciones(this.nombre, this.opciones, {this.esTalla = false});

  final String nombre;
  final List<Opcion> opciones;

  /// En qboard la talla va aparte de las opciones.
  final bool esTalla;
}

class Opcion {
  const Opcion(this.nombre, [this.extra = 0, this.id]);

  final String nombre;

  /// Su número en qboard, si viene de un negocio real.
  final int? id;

  /// Lo que suma al precio, en pesos.
  final int extra;

  /// «Grande +$60»
  String get etiqueta => extra == 0 ? nombre : '$nombre +${pesos(extra)}';
}

/// Un renglón del carrito.
class Linea {
  const Linea({
    required this.producto,
    required this.cantidad,
    this.eleccion = const {},
    this.nota = '',
  });

  final Producto producto;
  final int cantidad;
  final Map<String, String> eleccion;
  final String nota;

  int get unitario => producto.precioCon(eleccion);
  int get total => unitario * cantidad;

  /// «Grande · Orilla de queso»
  String get detalle => [
    for (final g in producto.grupos)
      if (g.opciones.isNotEmpty &&
          eleccion.containsKey(g.nombre) &&
          eleccion[g.nombre] != g.opciones.first.nombre)
        eleccion[g.nombre]!,
    if (nota.isNotEmpty) nota,
  ].join(' · ');

  /// Mismo producto con lo mismo elegido: se suman en un renglón.
  bool igualA(Linea o) =>
      o.producto.id == producto.id &&
      o.nota == nota &&
      o.eleccion.length == eleccion.length &&
      o.eleccion.entries.every((e) => eleccion[e.key] == e.value);

  Linea conCantidad(int n) =>
      Linea(producto: producto, cantidad: n, eleccion: eleccion, nota: nota);

  Map<String, Object> aMapa() => {
    'productoId': producto.id,
    'nombre': producto.nombre,
    'cantidad': cantidad,
    'unitario': unitario,
    'eleccion': eleccion,
    'nota': nota,
  };
}

enum Entrega { domicilio, recoger }

enum Pago {
  efectivo('Efectivo al recibir', 'efectivo', 'Efectivo'),
  tarjeta('Tarjeta', 'tarjeta', 'Tarjeta'),
  tarjetaEnLinea('Tarjeta en línea', 'tarjeta_online', 'Tarjeta'),
  transferencia('Transferencia', 'transferencia', 'Transferencia');

  const Pago(this.etiqueta, this.clave, this.corta);
  final String etiqueta;

  /// Para el selector: caben las tres en una fila (el detalle va abajo).
  final String corta;

  /// Como lo llama qboard.
  final String clave;
}

/// En qué va un pedido. El orden importa.
enum EstadoPedido {
  recibido('Enviado al negocio'),
  aceptado('Aceptado'),
  preparando('Preparando'),
  enCamino('En camino'),
  entregado('Entregado');

  const EstadoPedido(this.etiqueta);
  final String etiqueta;
}

/// Un pedido ya hecho. Guarda una copia de lo que se pidió (nombre y
/// precio), para que el historial no cambie si el negocio cambia su menú.
class Pedido {
  const Pedido({
    required this.id,
    required this.tienda,
    required this.lineas,
    required this.entrega,
    required this.pago,
    required this.creadoEn,
    this.direccion = '',
    this.token,
    this.ticket,
    this.totalReal,
  });

  /// Cuánto tarda cada paso en la demo (en pruebas, cero).
  static Duration pasoDemo = const Duration(seconds: 7);

  final String id;
  final Tienda tienda;
  final List<Linea> lineas;
  final Entrega entrega;
  final Pago pago;
  final DateTime creadoEn;
  final String direccion;

  /// Seguimiento en qboard: si lo tiene, es un pedido REAL.
  final String? token;

  /// Número de ticket que da el negocio.
  final String? ticket;

  /// Lo que cobra el negocio (puede traer recargos o centavos).
  final double? totalReal;

  bool get esReal => token != null;

  int get subtotal => lineas.fold(0, (s, l) => s + l.total);
  int get envio => entrega == Entrega.domicilio ? tienda.envio : 0;
  int get total => subtotal + envio;
  int get piezas => lineas.fold(0, (s, l) => s + l.cantidad);

  /// Pasos que aplican: si pasa por él, no va «en camino».
  List<EstadoPedido> get pasos => [
    for (final e in EstadoPedido.values)
      if (e != EstadoPedido.enCamino || entrega == Entrega.domicilio) e,
  ];

  DateTime horaDe(EstadoPedido e) => creadoEn.add(pasoDemo * pasos.indexOf(e));

  EstadoPedido estadoEn(DateTime ahora) {
    // El real lo dice qboard (ver el seguimiento); aquí solo se sabe si ya es
    // viejo para dejar de mostrarlo como «en curso».
    if (esReal) {
      return ahora.difference(creadoEn) > const Duration(hours: 6)
          ? EstadoPedido.entregado
          : EstadoPedido.recibido;
    }
    var actual = EstadoPedido.recibido;
    for (final e in pasos) {
      if (!horaDe(e).isAfter(ahora)) actual = e;
    }
    return actual;
  }

  /// Hora estimada de entrega (o de que esté listo).
  DateTime get llegaA => creadoEn.add(Duration(minutes: tienda.minutos));

  Map<String, Object> aMapa() => {
    'id': id,
    'tiendaId': tienda.id,
    'lineas': [for (final l in lineas) l.aMapa()],
    'entrega': entrega.name,
    'pago': pago.name,
    'creadoEn': creadoEn.millisecondsSinceEpoch,
    'direccion': direccion,
    'token': ?token,
    'ticket': ?ticket,
    'totalReal': ?totalReal,
  };

  /// null si la tienda ya no existe.
  static Pedido? desdeMapa(Map m, Map<String, Tienda> tiendas) {
    final t = tiendas[m['tiendaId']];
    if (t == null) return null;
    return Pedido(
      id: '${m['id']}',
      tienda: t,
      lineas: [
        for (final x in (m['lineas'] as List? ?? const []).cast<Map>())
          Linea(
            // Si el producto ya no está, se conserva con su nombre y precio
            producto:
                t.producto('${x['productoId']}') ??
                Producto(
                  id: '${x['productoId']}',
                  nombre: '${x['nombre']}',
                  mxn: (x['unitario'] as num?)?.toInt() ?? 0,
                  disponible: false,
                ),
            cantidad: (x['cantidad'] as num?)?.toInt() ?? 1,
            eleccion: {
              if (x['eleccion'] case final Map e)
                for (final y in e.entries) '${y.key}': '${y.value}',
            },
            nota: '${x['nota'] ?? ''}',
          ),
      ],
      entrega: m['entrega'] == 'recoger' ? Entrega.recoger : Entrega.domicilio,
      pago: Pago.values.firstWhere(
        (x) => x.name == m['pago'],
        orElse: () => Pago.efectivo,
      ),
      creadoEn: DateTime.fromMillisecondsSinceEpoch(
        (m['creadoEn'] as num?)?.toInt() ?? 0,
      ),
      direccion: '${m['direccion'] ?? ''}',
      token: m['token'] as String?,
      ticket: m['ticket'] as String?,
      totalReal: (m['totalReal'] as num?)?.toDouble(),
    );
  }
}
