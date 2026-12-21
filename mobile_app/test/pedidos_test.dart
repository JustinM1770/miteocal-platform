import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miteocal/datos/catalogo_tiendas.dart';
import 'package:miteocal/datos/modelos/pedido.dart';
import 'package:miteocal/datos/modelos/perfil.dart';
import 'package:miteocal/datos/repositorio.dart';
import 'package:miteocal/datos/repositorio_demo.dart';
import 'package:miteocal/datos/sesion.dart';
import 'package:miteocal/nucleo/servicios/pedidos.dart';
import 'package:miteocal/pantallas/pedidos/tienda_pagina.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const ana = Perfil(
  uid: 'u1',
  nombre: 'Ana López',
  telefono: '3461234567',
  direccion: 'Zaragoza 45, Centro',
  coloniaId: 'teocaltiche-centro',
);

Tienda tienda(String id) => tiendasDeEjemplo.firstWhere((t) => t.id == id);

Future<void> montar(WidgetTester tester, Widget home) async {
  final sesion = Sesion();
  await sesion.guardar(ana);
  await tester.binding.setSurfaceSize(const Size(390, 1600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<Repositorio>.value(
          value: RepositorioDemo(latencia: Duration.zero),
        ),
        ChangeNotifierProvider.value(value: sesion),
      ],
      child: MaterialApp(home: home),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> tocar(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Carrito.instancia.vaciar();
    MisPedidos.espera = Duration.zero;
  });

  group('Menú y carrito', () {
    final pizza = tienda('t-pizza');
    final pepperoni = pizza.producto('pz1')!;

    test('las opciones suman al precio', () {
      expect(pepperoni.precioCon(pepperoni.eleccionInicial), 159);
      expect(
        pepperoni.precioCon({'Tamaño': 'Grande', 'Orilla': 'Rellena de queso'}),
        159 + 60 + 35,
      );
    });

    test('el agua fresca se elige por sabor y tamaño', () {
      final agua = tienda('t-tacos').producto('tc5')!;
      expect(agua.eleccionInicial, {
        'Sabor': 'Jamaica',
        'Tamaño': 'Medio litro',
      });
      expect(agua.precioCon(agua.eleccionInicial), 20);
      expect(
        agua.precioCon({'Sabor': 'Horchata', 'Tamaño': 'Litro y medio'}),
        40,
      );
      expect(pistaDeNota(agua), isNot(contains('cebolla')));
      expect(pistaDeNota(pepperoni), contains('dorada'));
    });

    test('lo mismo con lo mismo elegido se junta en un renglón', () {
      final c = Carrito.instancia;
      final grande = Linea(
        producto: pepperoni,
        cantidad: 1,
        eleccion: const {'Tamaño': 'Grande', 'Orilla': 'Normal'},
      );
      c.agregar(pizza, grande);
      c.agregar(pizza, grande);
      c.agregar(
        pizza,
        Linea(
          producto: pepperoni,
          cantidad: 1,
          eleccion: pepperoni.eleccionInicial,
        ),
      );
      expect(c.lineas.length, 2);
      expect(c.lineas.first.cantidad, 2);
      expect(c.lineas.first.detalle, 'Grande');
      expect(c.subtotal, 219 * 2 + 159);
    });

    test('un pedido es de un solo negocio', () {
      final c = Carrito.instancia;
      final tacos = tienda('t-tacos');
      c.agregar(pizza, Linea(producto: pepperoni, cantidad: 1));
      expect(c.esDeOtra(tacos), isTrue);
      c.agregar(tacos, Linea(producto: tacos.menu.first, cantidad: 2));
      expect(c.tienda!.id, 't-tacos');
      expect(c.piezas, 2);
    });

    test('si pasas por él no hay envío ni «en camino»', () {
      final p = Pedido(
        id: 'p',
        tienda: pizza,
        lineas: [Linea(producto: pepperoni, cantidad: 1)],
        entrega: Entrega.recoger,
        pago: Pago.efectivo,
        creadoEn: DateTime(2026, 12, 21, 20),
      );
      expect(p.envio, 0);
      expect(p.total, 159);
      expect(p.pasos, isNot(contains(EstadoPedido.enCamino)));
    });
  });

  testWidgets('pedir una pizza grande a domicilio, de principio a fin', (
    tester,
  ) async {
    final antes = Pedido.pasoDemo;
    Pedido.pasoDemo = Duration.zero;
    addTearDown(() => Pedido.pasoDemo = antes);

    await montar(tester, TiendaPagina(tienda: tienda('t-pizza')));
    expect(find.text('Agotado hoy'), findsOneWidget); // Cuatro quesos

    await tocar(tester, find.text('Pepperoni'));
    await tocar(tester, find.text('Grande +\$60'));
    await tocar(tester, find.text('Agregar · \$219'));
    await tocar(tester, find.text('Ver pedido · 1 cosa · \$219'));

    // Su dirección ya está; envío de la pizzería
    expect(find.text('Zaragoza 45, Centro'), findsOneWidget);
    await tocar(tester, find.text('Hacer pedido · \$244'));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    expect(find.text('¡Llegó tu pedido!'), findsOneWidget);
    expect(find.text('Total \$244'), findsOneWidget);
    expect(find.text('Pedir otra vez'), findsOneWidget);
    expect(Carrito.instancia.vacio, isTrue);

    await tester.runAsync(() async {
      final guardados = await MisPedidos.instancia.todos(tiendasDeEjemplo);
      expect(guardados.single.lineas.single.eleccion['Tamaño'], 'Grande');
      expect(guardados.single.direccion, 'Zaragoza 45, Centro');
    });

    // Pedir otra vez: vuelve al carrito con lo mismo
    await tocar(tester, find.text('Pedir otra vez'));
    expect(find.text('Hacer pedido · \$244'), findsOneWidget);
  });

  testWidgets('la tiendita pide un mínimo', (tester) async {
    await montar(tester, TiendaPagina(tienda: tienda('t-abarrotes')));
    await tocar(tester, find.text('Leche 1 L'));
    await tocar(tester, find.text('Agregar · \$28'));
    await tocar(tester, find.textContaining('Ver pedido'));
    expect(find.text('Te faltan \$72 para el mínimo'), findsOneWidget);

    // Paso por él: sin envío
    await tocar(tester, find.text('Paso por él'));
    expect(find.text('Sin costo'), findsOneWidget);
  });
}
