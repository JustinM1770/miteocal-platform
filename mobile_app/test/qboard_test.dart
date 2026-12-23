import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:miteocal/datos/modelos/pedido.dart';
import 'package:miteocal/datos/qboard.dart';

/// Forma real de /api/menu/publico.php (recortada).
Map<String, dynamic> _respuesta() => {
  'success': true,
  'negocio': {
    'id': 23,
    'nombre': 'Curva Cafeteria',
    'slug': 'curva-cafeteria',
    'portada': null,
    'giro': 'cafe',
    'telefono': '4492873740',
    'direccion': null,
    'costo_envio': 0,
    'hace_entregas': true,
    'pedido_minimo': 0,
    'tiempo_estimado_min': 25,
    'esta_abierto': true,
    'disponible': true,
    'rating_promedio': 5,
    'acepta_efectivo': true,
    'tarjeta_online': true,
    'mp_public_key': 'APP_USR-publica',
    'acepta_transferencia': true,
  },
  'tema': {'color_primario': '#0a0a0a'},
  'categorias': [
    {'id': 31, 'nombre': 'Latte'},
  ],
  'productos': [
    {
      'id': 147,
      'id_categoria': 31,
      'nombre': 'Latte',
      'descripcion': 'Latte simple y sencillo',
      'precio': 10,
      'imagen': '/uploads/productos/ia/23-147.jpg',
      'tallas': ['L'],
      'grupos': [],
    },
    {
      'id': 148,
      'id_categoria': null,
      'nombre': 'Combo',
      'precio': 89.5,
      'imagen': 'https://cdn.ejemplo.mx/combo.jpg',
      'tallas': ['Ch', 'G'],
      'grupos': [
        {
          'nombre': 'Bebida',
          'obligatorio': true,
          'tipo_seleccion': 'unica',
          'opciones': [
            {'id': 1, 'nombre': 'Agua', 'precio_adicional': 0},
            {'id': 2, 'nombre': 'Refresco', 'precio_adicional': 15},
            {
              'id': 3,
              'nombre': 'Jugo',
              'precio_adicional': 20,
              'agotado': true,
            },
          ],
        },
        {
          'nombre': 'Salsa',
          'obligatorio': false,
          'tipo_seleccion': 'unica',
          'opciones': [
            {'id': 4, 'nombre': 'Verde', 'precio_adicional': 0},
          ],
        },
        {
          'nombre': 'Extras',
          'tipo_seleccion': 'multiple',
          'opciones': [
            {'nombre': 'Queso', 'precio_adicional': 10},
          ],
        },
      ],
    },
  ],
};

/// Respuesta en UTF-8, como la manda qboard.
http.Response _resp(Object cuerpo, int codigo) =>
    http.Response.bytes(utf8.encode(jsonEncode(cuerpo)), codigo);

void main() {
  test('el negocio de qboard llega como tienda real', () {
    final t = tiendaDesdeQboard(_respuesta());
    expect(t.esReal, isTrue);
    expect(t.slugQboard, 'curva-cafeteria');
    expect(t.id, 'qb-23');
    expect(t.giro, 'Café');
    expect(t.color, 0xFF0A0A0A);
    expect(t.envio, 0);
    expect(t.abierta, isTrue);
    expect(t.aDomicilio, isTrue);
    expect(t.direccion, '');
    expect(t.portada, isNull);
  });

  test('productos: fotos, secciones, tallas y grupos', () {
    final t = tiendaDesdeQboard(_respuesta());
    final latte = t.producto('147')!;
    expect(latte.mxn, 10);
    expect(latte.seccion, 'Latte');
    expect(latte.imagen, 'https://qboard.mx/uploads/productos/ia/23-147.jpg');
    expect(latte.grupos, isEmpty, reason: 'una sola talla no es elección');

    final combo = t.producto('148')!;
    expect(combo.mxn, 90);
    expect(combo.seccion, 'Menú', reason: 'sin categoría también se ve');
    expect(combo.imagen, 'https://cdn.ejemplo.mx/combo.jpg');
    expect(combo.grupos.map((g) => g.nombre), ['Tamaño', 'Bebida', 'Salsa']);
    expect(combo.grupos[1].opciones.map((o) => o.nombre), ['Agua', 'Refresco']);
    expect(combo.grupos[2].opciones.first.nombre, 'Sin elegir');
    expect(combo.precioCon({'Bebida': 'Refresco'}), 105);
  });

  test('las secciones salen en el orden del menú', () {
    final t = tiendaDesdeQboard(_respuesta());
    expect(t.secciones, ['Latte', 'Menú']);
  });

  test('formas de pago: las que el negocio tiene activas en qboard', () {
    final t = tiendaDesdeQboard(_respuesta());
    expect(t.pagos, [Pago.efectivo, Pago.tarjetaEnLinea, Pago.transferencia]);
    expect(t.llaveMercadoPago, 'APP_USR-publica');
    expect(t.idQboard, 23);

    final sinMp = _respuesta();
    (sinMp['negocio'] as Map)
      ..['tarjeta_online'] = false
      ..['acepta_transferencia'] = false;
    expect(tiendaDesdeQboard(sinMp).pagos, [Pago.efectivo]);
  });

  test('extras obligatorios de varias opciones: no se deja pedir', () {
    final r = _respuesta();
    final combo = (r['productos'] as List)[1] as Map;
    ((combo['grupos'] as List)[2] as Map)['obligatorio'] = true;
    expect(tiendaDesdeQboard(r).producto('148')!.disponible, isFalse);
  });

  test('renglones: ids, talla aparte y solo las opciones con id', () {
    final t = tiendaDesdeQboard(_respuesta());
    final r = renglonesQboard([
      Linea(producto: t.producto('147')!, cantidad: 2, nota: 'sin azúcar'),
      Linea(
        producto: t.producto('148')!,
        cantidad: 1,
        eleccion: const {'Tamaño': 'G', 'Bebida': 'Refresco'},
      ),
    ]);
    expect(r[0], {
      'id_producto': 147,
      'cantidad': 2,
      'notas': 'sin azúcar',
      'opciones': <int>[],
    });
    // «Salsa» quedó en «Sin elegir» (sin id): no se manda
    expect(r[1], {
      'id_producto': 148,
      'cantidad': 1,
      'talla': 'G',
      'opciones': [2],
    });
  });

  test('teléfono: los 10 dígitos', () {
    expect(telefonoQboard('+52 346 123 4567'), '3461234567');
    expect(telefonoQboard('346-123-4567'), '3461234567');
  });

  test('crear pedido: manda lo que pide qboard y regresa el token', () async {
    late Map<String, dynamic> cuerpo;
    final cliente = MockClient((req) async {
      expect(req.url.toString(), 'https://qboard.mx/api/menu/pedido.php');
      cuerpo = jsonDecode(req.body) as Map<String, dynamic>;
      return _resp({
        'success': true,
        'pedido_id': 991,
        'numero_ticket': 'A-12',
        'token_seguimiento': 'a' * 32,
        'total': 20.5,
      }, 200);
    });
    final t = tiendaDesdeQboard(_respuesta());
    final c = await crearPedidoQboard(
      tienda: t,
      lineas: [Linea(producto: t.producto('147')!, cantidad: 2)],
      entrega: Entrega.recoger,
      pago: Pago.tarjetaEnLinea,
      nombre: ' Ana López ',
      telefono: '+52 346 123 4567',
      direccion: 'no se manda al recoger',
      cliente: cliente,
    );
    expect(c.token, 'a' * 32);
    expect(c.ticket, 'A-12');
    expect(c.total, 20.5);
    expect(cuerpo['id_negocio'], 23);
    expect(cuerpo['nombre'], 'Ana López');
    expect(cuerpo['telefono'], '3461234567');
    expect(cuerpo['tipo'], 'recoger');
    expect(cuerpo.containsKey('direccion'), isFalse);
    expect(cuerpo['metodo_pago'], 'tarjeta_online');
    expect((cuerpo['items'] as List).single['id_producto'], 147);
  });

  test('crear pedido: el mensaje de qboard llega tal cual', () async {
    final cliente = MockClient(
      (_) async =>
          _resp({'success': false, 'message': '"Latte" se agotó.'}, 400),
    );
    final t = tiendaDesdeQboard(_respuesta());
    expect(
      () => crearPedidoQboard(
        tienda: t,
        lineas: [Linea(producto: t.producto('147')!, cantidad: 1)],
        entrega: Entrega.recoger,
        pago: Pago.efectivo,
        nombre: 'Ana',
        telefono: '3461234567',
        cliente: cliente,
      ),
      throwsA(
        isA<ErrorQboard>().having(
          (e) => e.mensaje,
          'mensaje',
          '"Latte" se agotó.',
        ),
      ),
    );
  });

  test('seguimiento: estado, pago pendiente y CLABE', () async {
    final cliente = MockClient(
      (_) async => _resp({
        'success': true,
        'pedido': {
          'estado': 'pendiente',
          'estado_label': 'Pedido recibido',
          'estado_orden': 1,
          'total': 20.5,
          'metodo_pago': 'transferencia',
          'minutos_estimados': 20,
          'pago': {
            'requiere': true,
            'pagado': false,
            'datos': {'clabe': '012345678901234567', 'banco': 'BBVA'},
          },
        },
      }, 200),
    );
    final s = await seguimientoQboard('a' * 32, cliente: cliente);
    expect(s.clave, 'pendiente');
    expect(s.pagoPendiente, isTrue);
    expect(s.clabe, '012345678901234567');
    expect(s.banco, 'BBVA');
    expect(s.titular, isNull);
    expect(s.terminado, isFalse);
  });

  test('pago con tarjeta: aprobado y rechazado', () async {
    late Map<String, dynamic> cuerpo;
    var aprobar = true;
    final cliente = MockClient((req) async {
      cuerpo = jsonDecode(req.body) as Map<String, dynamic>;
      return aprobar
          ? _resp({'success': true, 'status': 'approved'}, 200)
          : _resp({
              'success': false,
              'status': 'rejected',
              'message': 'Fondos insuficientes.',
            }, 402);
    });
    final ok = await pagarConTarjeta(
      token: 'a' * 32,
      tokenTarjeta: 'tok',
      metodo: 'visa',
      correo: 'ana@ejemplo.mx',
      cliente: cliente,
    );
    expect(ok.aprobado, isTrue);
    expect(cuerpo['card_token'], 'tok');
    expect(cuerpo['payment_method_id'], 'visa');
    expect(cuerpo['email'], 'ana@ejemplo.mx');

    aprobar = false;
    final no = await pagarConTarjeta(
      token: 'a' * 32,
      tokenTarjeta: 'tok',
      metodo: 'visa',
      cliente: cliente,
    );
    expect(no.aprobado, isFalse);
    expect(no.mensaje, 'Fondos insuficientes.');
  });

  test('el pedido real se guarda y se recupera con su token', () {
    final t = tiendaDesdeQboard(_respuesta());
    final p = Pedido(
      id: 'qb-x',
      tienda: t,
      lineas: [Linea(producto: t.producto('147')!, cantidad: 1)],
      entrega: Entrega.recoger,
      pago: Pago.transferencia,
      creadoEn: DateTime(2026, 12, 21, 10),
      token: 'b' * 32,
      ticket: 'A-1',
      totalReal: 10,
    );
    final de = Pedido.desdeMapa(jsonDecode(jsonEncode(p.aMapa())) as Map, {
      t.id: t,
    })!;
    expect(de.esReal, isTrue);
    expect(de.token, 'b' * 32);
    expect(de.pago, Pago.transferencia);
    expect(de.ticket, 'A-1');
  });

  test('el slug de qboard sale de lo que guarda el panel', () {
    expect(slugQboard('https://qboard.mx/curva-cafeteria'), 'curva-cafeteria');
    expect(slugQboard('https://qboard.mx/curva-cafeteria?ref=x'), 'curva-cafeteria');
    expect(slugQboard('https://www.qboard.mx/menu/tacos-palos'), 'tacos-palos');
    expect(slugQboard('tacos-palos'), 'tacos-palos');
    expect(slugQboard('https://otro.com/tacos'), isNull);
    expect(slugQboard(''), isNull);
    expect(slugQboard(null), isNull);
  });

  test('cancelar sin pagar: 409 dice que ya no se puede; lo demás cuenta como hecho', () async {
    final tok = 'c' * 32;
    MockClient con(int codigo, Map<String, Object?> cuerpo) =>
        MockClient((req) async {
          expect(req.url.path, '/api/menu/cancelar.php');
          expect(jsonDecode(req.body), {'token': tok});
          return _resp(cuerpo, codigo);
        });
    expect(await cancelarSinPagar(tok, cliente: con(200, {'success': true})), isTrue);
    expect(
      await cancelarSinPagar(tok, cliente: con(409, {'success': false, 'message': 'no'})),
      isFalse,
    );
    expect(await cancelarSinPagar(tok, cliente: con(404, {'success': false})), isTrue);
  });

  test('el pedido manda su referencia, y una referencia nueva no se repite', () async {
    late Map<String, dynamic> cuerpo;
    final cliente = MockClient((req) async {
      cuerpo = jsonDecode(req.body) as Map<String, dynamic>;
      return _resp({'success': true, 'duplicado': true, 'token_seguimiento': 'd' * 32, 'numero_ticket': 'A-2', 'total': 10}, 200);
    });
    final a = referenciaNueva(), b = referenciaNueva();
    expect(a, matches(RegExp(r'^[a-f0-9]{32}$')));
    expect(a, isNot(b));
    final t = tiendaDesdeQboard(_respuesta());
    final c = await crearPedidoQboard(
      tienda: t,
      lineas: [Linea(producto: t.producto('147')!, cantidad: 1)],
      entrega: Entrega.recoger,
      pago: Pago.efectivo,
      nombre: 'Ana',
      telefono: '3461234567',
      referencia: a,
      cliente: cliente,
    );
    expect(cuerpo['referencia'], a);
    expect(c.token, 'd' * 32); // un reintento regresa el mismo pedido
  });
}
