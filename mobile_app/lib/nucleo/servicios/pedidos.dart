import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../datos/modelos/pedido.dart';

/// El carrito: de un solo negocio a la vez (como en cualquier app de
/// comida). Si se agrega algo de otro negocio, se avisa antes de vaciarlo.
class Carrito extends ChangeNotifier {
  Carrito._();
  static final instancia = Carrito._();

  Tienda? _tienda;
  final List<Linea> _lineas = [];

  Tienda? get tienda => _tienda;
  List<Linea> get lineas => List.unmodifiable(_lineas);
  bool get vacio => _lineas.isEmpty;
  int get piezas => _lineas.fold(0, (s, l) => s + l.cantidad);
  int get subtotal => _lineas.fold(0, (s, l) => s + l.total);

  /// true si agregar algo de [t] obliga a vaciar lo de otro negocio.
  bool esDeOtra(Tienda t) => _tienda != null && _tienda!.id != t.id && !vacio;

  void agregar(Tienda t, Linea l) {
    if (esDeOtra(t)) _lineas.clear();
    _tienda = t;
    final i = _lineas.indexWhere((x) => x.igualA(l));
    if (i >= 0) {
      _lineas[i] = _lineas[i].conCantidad(_lineas[i].cantidad + l.cantidad);
    } else {
      _lineas.add(l);
    }
    notifyListeners();
  }

  /// Cambia la cantidad del renglón [i]; en 0 lo quita.
  void cambiar(int i, int cantidad) {
    if (i < 0 || i >= _lineas.length) return;
    if (cantidad <= 0) {
      _lineas.removeAt(i);
    } else {
      _lineas[i] = _lineas[i].conCantidad(min(cantidad, 20));
    }
    notifyListeners();
  }

  int cantidadDe(String productoId) => _lineas
      .where((l) => l.producto.id == productoId)
      .fold(0, (s, l) => s + l.cantidad);

  void vaciar() {
    _lineas.clear();
    _tienda = null;
    notifyListeners();
  }
}

/// Los pedidos del vecino, guardados en su teléfono. Los de negocios de
/// ejemplo son SIMULADOS; los reales (qboard) guardan su token de seguimiento.
class MisPedidos {
  MisPedidos._();
  static final instancia = MisPedidos._();

  static const _clave = 'mis_pedidos';

  /// Lo que tarda en «mandarse» al negocio en la demo.
  static Duration espera = const Duration(milliseconds: 1100);

  Future<List<Pedido>> todos(List<Tienda> tiendas) async {
    final prefs = await SharedPreferences.getInstance();
    final porId = {for (final t in tiendas) t.id: t};
    return [
      for (final x in prefs.getStringList(_clave) ?? const <String>[])
        ?Pedido.desdeMapa(jsonDecode(x) as Map, porId),
    ];
  }

  Future<Pedido> hacer({
    required Tienda tienda,
    required List<Linea> lineas,
    required Entrega entrega,
    required Pago pago,
    String direccion = '',
  }) async {
    await Future<void>.delayed(espera);
    final pedido = Pedido(
      id: 'sim-${DateTime.now().millisecondsSinceEpoch}-${Random().nextInt(999)}',
      tienda: tienda,
      lineas: List.of(lineas),
      entrega: entrega,
      pago: pago,
      creadoEn: DateTime.now(),
      direccion: entrega == Entrega.domicilio ? direccion.trim() : '',
    );
    await guardar(pedido);
    return pedido;
  }

  /// Lo quita de «Mis pedidos» (solo en este teléfono).
  Future<void> quitar(String id) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_clave, [
      for (final x in prefs.getStringList(_clave) ?? const <String>[])
        if ((jsonDecode(x) as Map)['id'] != id) x,
    ]);
  }

  /// Guarda un pedido (también los reales, con su token de seguimiento).
  Future<void> guardar(Pedido pedido) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_clave, [
      jsonEncode(pedido.aMapa()),
      ...?prefs.getStringList(_clave),
    ]);
  }
}
