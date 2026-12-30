/// Negocios REALES de qboard.mx, con la misma API pública que usa su menú
/// web (sin cuenta ni llaves):
///   • `menu/publico.php`    → el menú, horario y formas de pago.
///   • `menu/pedido.php`     → crea el pedido (qboard re-cotiza todo).
///   • `menu/seguimiento.php`→ en qué va, con el token del pedido.
///   • `menu/tarjeta.php`    → cobra con el token de tarjeta que genera el
///     formulario de Mercado Pago. La tarjeta nunca pasa por la app.
library;

import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'modelos/pedido.dart';

const _base = 'https://qboard.mx';

/// Tienda de prueba de qboard para el modo demo (Curva Cafeteria tiene
/// Mercado Pago conectado). En un municipio real solo salen los comercios
/// que da de alta el panel.
const negociosQboard = ['curva-cafeteria'];

/// El slug de una tienda de qboard a partir de lo que guarda el panel en
/// comercios/{id}.qboard.tienda («https://qboard.mx/curva-cafeteria», con o
/// sin parámetros) o del slug a secas. null si no es de qboard.
String? slugQboard(Object? tienda) {
  if (tienda is! String || tienda.trim().isEmpty) return null;
  final t = tienda.trim();
  if (!t.contains('/')) return RegExp(r'^[a-z0-9-]+$').hasMatch(t) ? t : null;
  final u = Uri.tryParse(t);
  if (u == null || !u.host.endsWith('qboard.mx')) return null;
  final partes = u.pathSegments.where((p) => p.isNotEmpty).toList();
  if (partes.isEmpty) return null;
  // qboard.mx/menu/<slug> o qboard.mx/<slug>
  final slug = partes.first == 'menu' && partes.length > 1
      ? partes[1]
      : partes.first;
  return RegExp(r'^[a-z0-9-]+$').hasMatch(slug) ? slug : null;
}

/// Las tiendas reales que respondieron. Una que falle (sin red, dada de baja)
/// simplemente no aparece; nunca rompe la lista. [slugs]: los del municipio
/// (los da de alta el panel); sin ellos, los de prueba.
Future<List<Tienda>> tiendasQboard({
  List<String>? slugs,
  http.Client? cliente,
}) async {
  final c = cliente ?? http.Client();
  try {
    final lista = {
      ...(slugs == null || slugs.isEmpty ? negociosQboard : slugs),
    };
    final r = await Future.wait(lista.map((s) => _una(c, s)));
    return [for (final t in r) ?t];
  } finally {
    if (cliente == null) c.close();
  }
}

Future<Tienda?> _una(http.Client c, String slug) async {
  try {
    final r = await c
        .get(Uri.parse('$_base/api/menu/publico.php?slug=$slug'))
        .timeout(const Duration(seconds: 8));
    if (r.statusCode != 200) return null;
    final m = jsonDecode(utf8.decode(r.bodyBytes));
    if (m is! Map<String, dynamic> || m['success'] != true) return null;
    return tiendaDesdeQboard(m);
  } catch (e) {
    debugPrint('qboard $slug: $e');
    return null;
  }
}

/// Convierte la respuesta de `publico.php` en una [Tienda].
@visibleForTesting
Tienda tiendaDesdeQboard(Map<String, dynamic> m) {
  final n = (m['negocio'] as Map).cast<String, dynamic>();
  final tema = (m['tema'] as Map?)?.cast<String, dynamic>() ?? const {};
  final categorias = {
    for (final c in (m['categorias'] as List? ?? const []))
      if (c is Map) '${c['id']}': '${c['nombre'] ?? ''}',
  };
  return Tienda(
    id: 'qb-${n['id']}',
    slugQboard: '${n['slug']}',
    nombre: '${n['nombre'] ?? ''}'.trim(),
    giro: _giro('${n['giro'] ?? ''}'),
    color: _color(tema['color_primario']),
    portada: _url(n['portada']),
    direccion: '${n['direccion'] ?? ''}'.trim(),
    telefono: _texto(n['telefono']),
    minutos: _entero(n['tiempo_estimado_min'], 25),
    envio: _entero(n['costo_envio'], 0),
    minimo: _entero(n['pedido_minimo'], 0),
    abierta: n['esta_abierto'] == true && n['disponible'] != false,
    calificacion: (n['rating_promedio'] as num?)?.toDouble() ?? 0,
    aDomicilio: n['hace_entregas'] == true,
    idQboard: (n['id'] as num?)?.toInt(),
    llaveMercadoPago: _texto(n['mp_public_key']),
    // Las mismas reglas con las que qboard acepta el pedido
    pagos: [
      if (n['acepta_efectivo'] != false) Pago.efectivo,
      if (n['tarjeta_online'] == true && _texto(n['mp_public_key']) != null)
        Pago.tarjetaEnLinea,
      if (n['acepta_transferencia'] == true) Pago.transferencia,
    ],
    menu: [
      for (final p in (m['productos'] as List? ?? const []))
        if (p is Map) _producto(p.cast<String, dynamic>(), categorias),
    ],
  );
}

Producto _producto(Map<String, dynamic> p, Map<String, String> categorias) {
  final tallas = [for (final t in (p['tallas'] as List? ?? const [])) '$t'];
  final grupos = [
    for (final g in (p['grupos'] as List? ?? const []))
      if (g is Map) g.cast<String, dynamic>(),
  ];
  // Extras de varias opciones OBLIGATORIOS: la app todavía no los pide, y
  // qboard rechazaría el pedido. Mejor no dejar agregarlo.
  final pideExtras = grupos.any(
    (g) => g['tipo_seleccion'] != 'unica' && g['obligatorio'] == true,
  );
  return Producto(
    id: '${p['id']}',
    nombre: '${p['nombre'] ?? ''}'.trim(),
    mxn: _entero(p['precio'], 0),
    descripcion: '${p['descripcion'] ?? ''}'.trim(),
    // Sin categoría no saldría en el menú (se arma por secciones)
    seccion: switch (categorias['${p['id_categoria']}']) {
      final c? when c.isNotEmpty => c,
      _ => 'Menú',
    },
    imagen: _url(p['imagen']),
    disponible: p['disponible'] != false && p['agotado'] != true && !pideExtras,
    grupos: [
      // Una sola talla no es elección
      if (tallas.length > 1)
        GrupoOpciones('Tamaño', [
          for (final t in tallas) Opcion(t),
        ], esTalla: true),
      for (final g in grupos) ?_grupo(g),
    ],
  );
}

/// La app elige UNA opción por grupo. Los grupos de varias opciones de qboard
/// (extras) todavía no se muestran; los opcionales llevan «Sin elegir» primero.
GrupoOpciones? _grupo(Map<String, dynamic> g) {
  if (g['tipo_seleccion'] != 'unica') return null;
  final opciones = [
    for (final o in (g['opciones'] as List? ?? const []))
      if (o is Map && o['agotado'] != true)
        Opcion(
          '${o['nombre']}',
          _entero(o['precio_adicional'], 0),
          (o['id'] as num?)?.toInt(),
        ),
  ];
  if (opciones.isEmpty) return null;
  final nombre = '${g['nombre'] ?? 'Opción'}';
  return GrupoOpciones(nombre, [
    if (g['obligatorio'] != true) const Opcion('Sin elegir'),
    ...opciones,
  ]);
}

const _giros = {
  'cafe': 'Café',
  'cafeteria': 'Café',
  'restaurante': 'Restaurante',
  'pizzeria': 'Pizzas',
  'taqueria': 'Tacos',
  'tacos': 'Tacos',
  'floreria': 'Florería',
  'panaderia': 'Panadería',
  'bar': 'Bar',
  'comida': 'Comida',
};

String _giro(String g) {
  final k = g.trim().toLowerCase();
  if (k.isEmpty) return 'Negocio';
  return _giros[k] ?? '${k[0].toUpperCase()}${k.substring(1)}';
}

/// '#0a0a0a' → 0xFF0A0A0A. Sin color, un gris neutro.
int _color(Object? hex) {
  final h = '${hex ?? ''}'.replaceAll('#', '');
  final v = h.length == 6 ? int.tryParse(h, radix: 16) : null;
  return v == null ? 0xFF6B6F76 : 0xFF000000 | v;
}

/// Las fotos subidas a qboard vienen como ruta ('/uploads/…').
String? _url(Object? v) {
  final s = _texto(v);
  if (s == null) return null;
  if (s.startsWith('http')) return s;
  return '$_base${s.startsWith('/') ? '' : '/'}$s';
}

String? _texto(Object? v) {
  final s = '${v ?? ''}'.trim();
  return s.isEmpty || s == 'null' ? null : s;
}

int _entero(Object? v, int si) =>
    v is num ? v.round() : (num.tryParse('${v ?? ''}')?.round() ?? si);

// ─── Pedido ──────────────────────────────────────────────────────────────

/// Lo que qboard no aceptó, con su mensaje tal cual (ya viene en español
/// y dice qué hacer: «se agotó», «fuera de la zona», etc.).
class ErrorQboard implements Exception {
  const ErrorQboard(this.mensaje, {this.codigo});
  final String mensaje;

  /// Código HTTP cuando el servidor contestó (409: ya no se puede).
  final int? codigo;

  @override
  String toString() => mensaje;
}

/// Pedido recién creado en qboard.
class PedidoCreado {
  const PedidoCreado({
    required this.token,
    required this.ticket,
    required this.total,
  });

  /// Credencial del seguimiento (32 hex): quien la tiene ve ESE pedido.
  final String token;
  final String ticket;

  /// Lo que cobra el negocio, ya re-cotizado por qboard.
  final double total;
}

/// Los renglones del carrito como los pide `pedido.php`: id del producto,
/// cantidad, talla y los ids de las opciones elegidas.
@visibleForTesting
List<Map<String, Object>> renglonesQboard(List<Linea> lineas) => [
  for (final l in lineas)
    {
      'id_producto': int.tryParse(l.producto.id) ?? 0,
      'cantidad': l.cantidad,
      if (l.nota.isNotEmpty) 'notas': l.nota,
      for (final g in l.producto.grupos)
        if (g.esTalla) 'talla': l.eleccion[g.nombre] ?? g.opciones.first.nombre,
      'opciones': [
        for (final g in l.producto.grupos)
          if (!g.esTalla)
            if (g.opciones
                    .where(
                      (o) =>
                          o.nombre ==
                          (l.eleccion[g.nombre] ?? g.opciones.first.nombre),
                    )
                    .firstOrNull
                case Opcion(id: final id?))
              id,
      ],
    },
];

/// Solo los 10 dígitos que pide qboard (sin +52 ni espacios).
String telefonoQboard(String t) {
  final d = t.replaceAll(RegExp(r'\D'), '');
  return d.length > 10 ? d.substring(d.length - 10) : d;
}

/// Manda el pedido al negocio. qboard vuelve a calcular precios, opciones y
/// envío con su base de datos; si algo no cuadra, responde con [ErrorQboard].
Future<PedidoCreado> crearPedidoQboard({
  required Tienda tienda,
  required List<Linea> lineas,
  required Entrega entrega,
  required Pago pago,
  required String nombre,
  required String telefono,
  String direccion = '',
  String? referencia,
  http.Client? cliente,
}) async {
  final m = await _post(cliente, 'menu/pedido.php', {
    // Mismo intento de compra → mismo pedido aunque se reintente
    'referencia': ?referencia,
    'id_negocio': tienda.idQboard,
    'nombre': nombre.trim(),
    'telefono': telefonoQboard(telefono),
    'tipo': entrega == Entrega.domicilio ? 'entrega' : 'recoger',
    if (entrega == Entrega.domicilio) 'direccion': direccion.trim(),
    'metodo_pago': pago.clave,
    'notas': 'Pedido desde la app Nodex',
    'items': renglonesQboard(lineas),
  });
  final token = '${m['token_seguimiento'] ?? ''}';
  if (!RegExp(r'^[a-f0-9]{32}$').hasMatch(token)) {
    throw const ErrorQboard(
      'El negocio no confirmó el pedido. Intenta otra vez.',
    );
  }
  return PedidoCreado(
    token: token,
    ticket: '${m['numero_ticket'] ?? m['pedido_id'] ?? ''}',
    total: (m['total'] as num?)?.toDouble() ?? 0,
  );
}

/// Identificador nuevo para un intento de compra (32 hex, al azar).
String referenciaNueva() {
  final r = Random.secure();
  return List.generate(
    16,
    (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

// ─── Seguimiento ─────────────────────────────────────────────────────────

/// En qué va un pedido real, como lo reporta qboard.
class SeguimientoQboard {
  const SeguimientoQboard({
    required this.clave,
    required this.etiqueta,
    required this.orden,
    required this.total,
    required this.metodo,
    this.pagoPendiente = false,
    this.pagado = false,
    this.clabe,
    this.banco,
    this.titular,
    this.minutos = 15,
  });

  /// pendiente · confirmado · preparando · listo · en_camino · entregado ·
  /// cancelado
  final String clave;

  /// «Pedido recibido», «En preparación»… (de qboard)
  final String etiqueta;

  /// 1 a 5; 0 si se canceló.
  final int orden;
  final double total;

  /// efectivo · tarjeta_online · transferencia
  final String metodo;

  /// Falta pagar en línea (tarjeta o transferencia) para que el negocio
  /// lo prepare.
  final bool pagoPendiente;
  final bool pagado;

  /// Datos para transferir, si falta pagar por transferencia.
  final String? clabe;
  final String? banco;
  final String? titular;
  final int minutos;

  bool get cancelado => clave == 'cancelado';
  bool get terminado => clave == 'entregado' || cancelado;

  @visibleForTesting
  factory SeguimientoQboard.desdeMapa(Map<String, dynamic> p) {
    final pago = (p['pago'] as Map?)?.cast<String, dynamic>() ?? const {};
    final datos = (pago['datos'] as Map?)?.cast<String, dynamic>();
    return SeguimientoQboard(
      clave: '${p['estado'] ?? 'pendiente'}',
      etiqueta: '${p['estado_label'] ?? 'Pedido recibido'}',
      orden: (p['estado_orden'] as num?)?.toInt() ?? 1,
      total: (p['total'] as num?)?.toDouble() ?? 0,
      metodo: '${p['metodo_pago'] ?? ''}',
      pagoPendiente: pago['requiere'] == true && pago['pagado'] != true,
      pagado: pago['pagado'] == true,
      clabe: _texto(datos?['clabe']),
      banco: _texto(datos?['banco']),
      titular: _texto(datos?['titular']),
      minutos: (p['minutos_estimados'] as num?)?.toInt() ?? 15,
    );
  }
}

Future<SeguimientoQboard> seguimientoQboard(
  String token, {
  http.Client? cliente,
}) async {
  final c = cliente ?? http.Client();
  try {
    final r = await c
        .get(Uri.parse('$_base/api/menu/seguimiento.php?token=$token'))
        .timeout(const Duration(seconds: 10));
    final m = _json(r);
    if (m['success'] != true || m['pedido'] is! Map) {
      throw ErrorQboard('${m['message'] ?? 'No encontramos ese pedido'}');
    }
    return SeguimientoQboard.desdeMapa(
      (m['pedido'] as Map).cast<String, dynamic>(),
    );
  } finally {
    if (cliente == null) c.close();
  }
}

// ─── Pago con tarjeta ────────────────────────────────────────────────────

/// Resultado del cobro: aprobado, en revisión o rechazado (con el motivo de
/// Mercado Pago tal cual lo explica qboard).
class ResultadoPago {
  const ResultadoPago({required this.estado, required this.mensaje});

  /// approved · in_process · pending · rejected…
  final String estado;
  final String mensaje;

  bool get aprobado => estado == 'approved';
  bool get enRevision => estado == 'in_process' || estado == 'pending';
}

/// Cobra el pedido [token] con el token de tarjeta que generó el formulario
/// de Mercado Pago. El dinero cae directo en la cuenta del negocio.
Future<ResultadoPago> pagarConTarjeta({
  required String token,
  required String tokenTarjeta,
  required String metodo,
  int meses = 1,
  String? correo,
  http.Client? cliente,
}) async {
  try {
    final m = await _post(cliente, 'menu/tarjeta.php', {
      'token': token,
      'card_token': tokenTarjeta,
      'payment_method_id': metodo,
      'installments': meses,
      if (correo != null && correo.isNotEmpty) 'email': correo,
    });
    return ResultadoPago(
      estado: '${m['status'] ?? 'approved'}',
      mensaje: '${m['message'] ?? ''}',
    );
  } on ErrorQboard catch (e) {
    return ResultadoPago(estado: 'rejected', mensaje: e.mensaje);
  }
}

/// El cliente ya no quiere un pedido con tarjeta que no pagó. Regresa false
/// si qboard dice que ya no se puede (se cobró o está en revisión mientras
/// tanto); cualquier otro fallo cuenta como hecho: el pedido nunca le llegó al
/// negocio y qboard lo cancela solo a los 30 minutos.
Future<bool> cancelarSinPagar(String token, {http.Client? cliente}) async {
  try {
    await _post(cliente, 'menu/cancelar.php', {'token': token});
    return true;
  } on ErrorQboard catch (e) {
    return e.codigo != 409;
  }
}

// ─── HTTP ────────────────────────────────────────────────────────────────

Future<Map<String, dynamic>> _post(
  http.Client? cliente,
  String ruta,
  Map<String, Object?> cuerpo,
) async {
  final c = cliente ?? http.Client();
  try {
    final r = await c
        .post(
          Uri.parse('$_base/api/$ruta'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(cuerpo),
        )
        .timeout(const Duration(seconds: 25));
    final m = _json(r);
    if (m['success'] != true) {
      throw ErrorQboard(
        '${m['message'] ?? 'El negocio no pudo recibir tu pedido. Intenta otra vez.'}',
        codigo: r.statusCode,
      );
    }
    return m;
  } on ErrorQboard {
    rethrow;
  } catch (e) {
    debugPrint('qboard $ruta: $e');
    throw const ErrorQboard('Sin conexión con el negocio. Revisa tu internet.');
  } finally {
    if (cliente == null) c.close();
  }
}

Map<String, dynamic> _json(http.Response r) {
  try {
    final m = jsonDecode(utf8.decode(r.bodyBytes));
    if (m is Map<String, dynamic>) return m;
  } catch (_) {}
  return {'success': false};
}
