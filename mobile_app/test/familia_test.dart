import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miteocal/datos/modelos/perfil.dart';
import 'package:miteocal/datos/modelos/regalo.dart';
import 'package:miteocal/datos/repositorio.dart';
import 'package:miteocal/datos/repositorio_demo.dart';
import 'package:miteocal/datos/sesion.dart';
import 'package:miteocal/nucleo/servicios/envios_familia.dart';
import 'package:miteocal/pantallas/familia/tarjeta_familia.dart';
import 'package:miteocal/pantallas/familia/tienda_familia_pagina.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const beto = Perfil(
  uid: 'u9',
  nombre: 'Beto Ramírez',
  telefono: '+13235551234',
  coloniaId: 'teocaltiche-centro',
  vivoFuera: true,
);

Future<void> montar(
  WidgetTester tester,
  Widget home, {
  Perfil perfil = beto,
}) async {
  final sesion = Sesion();
  await sesion.guardar(perfil);
  await tester.binding.setSurfaceSize(const Size(390, 1400));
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
    EnviosFamilia.esperaPago = Duration.zero;
  });

  group('Fechas especiales', () {
    test('en diciembre la siguiente es Navidad', () {
      final f = FechaEspecial.proxima(DateTime(2026, 12, 21));
      expect(f.nombre, 'Navidad');
      expect(f.diasDesde(DateTime(2026, 12, 21)), 3);
    });

    test('después de Navidad brinca al año que sigue', () {
      final f = FechaEspecial.proxima(DateTime(2026, 12, 26));
      expect(f.nombre, 'San Valentín');
      expect(f.fecha, DateTime(2027, 2, 14));
    });

    test('a finales de abril viene el 10 de mayo', () {
      expect(FechaEspecial.proxima(DateTime(2027, 4, 30)).nombre, '10 de mayo');
    });

    test('el Día del Padre es el tercer domingo de junio', () {
      final f = FechaEspecial.proxima(DateTime(2027, 6, 1));
      expect(f.nombre, 'Día del Padre');
      expect(f.fecha, DateTime(2027, 6, 20));
    });
  });

  group('Precios y envío', () {
    const pastel = Regalo(
      id: 'x',
      nombre: 'Pastel',
      negocio: 'Pastelería',
      mxn: 525,
      categoria: 'Pasteles',
      color: 0,
    );

    test(
      'el dólar se redondea hacia arriba: el paisano nunca paga de menos',
      () {
        expect(pastel.usd, 29);
      },
    );

    test('el envío avanza paso a paso hasta entregarse', () {
      final pagado = DateTime(2026, 12, 21, 9);
      final e = Envio(
        id: 'e',
        regalo: pastel,
        para: const Destinatario(
          nombre: 'María López',
          parentesco: 'Mamá',
          direccion: 'Zaragoza 45',
          telefono: '3461234567',
        ),
        cuando: 'Mañana',
        pagadoEn: pagado,
      );
      final paso = Envio.pasoDemo;
      expect(e.pasoEn(pagado), PasoEnvio.pagado);
      expect(e.pasoEn(pagado.add(paso)), PasoEnvio.preparado);
      expect(e.pasoEn(pagado.add(paso * 2)), PasoEnvio.enCamino);
      expect(e.pasoEn(pagado.add(paso * 10)), PasoEnvio.entregado);
      expect(e.total, 595);
      expect(e.moneda.texto(e.total), '\$595');
      expect(e.para.comoLeDices, 'tu mamá');
    });
  });

  test('la moneda sale del país del celular', () {
    expect(Moneda.de('4491234567'), Moneda.mxn); // Aguascalientes
    expect(Moneda.de('+524491234567'), Moneda.mxn);
    expect(Moneda.de('+13235551234'), Moneda.usd);
    expect(Moneda.de('+34600123456'), Moneda.usd);
  });

  testWidgets('desde Aguascalientes todo es en pesos', (tester) async {
    await montar(
      tester,
      const TiendaFamiliaPagina(municipio: 'Teocaltiche'),
      perfil: const Perfil(
        uid: 'u8',
        nombre: 'Lupita Díaz',
        telefono: '4491234567',
        coloniaId: 'teocaltiche-centro',
        vivoFuera: true,
      ),
    );
    expect(find.textContaining('USD'), findsNothing);
    expect(find.text('\$525'), findsOneWidget);
    await tocar(tester, find.text('Pastel tres leches'));
    await tocar(tester, find.text('Elegir a quién'));
    await tocar(tester, find.text('Agregar a quién'));
    final campos = find.byType(TextField);
    await tester.enterText(campos.at(0), 'María López');
    await tester.enterText(campos.at(1), 'Zaragoza 45, Centro');
    await tester.enterText(campos.at(2), '3461234567');
    await tester.pumpAndSettle();
    await tocar(tester, find.text('Guardar'));
    expect(find.text('\$595 MXN'), findsOneWidget);
    expect(find.text('Pagar \$595'), findsOneWidget);
    expect(find.textContaining('USD'), findsNothing);
  });

  testWidgets('lo agotado hoy no se puede comprar', (tester) async {
    await montar(tester, const TiendaFamiliaPagina(municipio: 'Teocaltiche'));
    await tocar(tester, find.text('Todo'));
    expect(find.text('Pozole para 4'), findsOneWidget);
    expect(find.text('Agotado hoy'), findsOneWidget);
    await tocar(tester, find.text('Pozole para 4'));
    expect(find.text('Elegir a quién'), findsNothing);
  });

  testWidgets('de la tienda a «ya recibió su pastel», con pago simulado', (
    tester,
  ) async {
    final antes = Envio.pasoDemo;
    Envio.pasoDemo = Duration.zero;
    addTearDown(() => Envio.pasoDemo = antes);

    await montar(tester, const TiendaFamiliaPagina(municipio: 'Teocaltiche'));
    await tocar(tester, find.text('Pastel tres leches'));

    // M3: opciones y dedicatoria
    expect(find.text('SABOR'), findsOneWidget);
    await tocar(tester, find.text('Durazno'));
    await tester.enterText(find.byType(TextField), 'Te quiero, mamá');
    await tocar(tester, find.text('Elegir a quién'));

    // M4: la primera vez hay que decir a quién
    expect(find.text('¿A quién se lo llevamos?'), findsOneWidget);
    await tocar(tester, find.text('Agregar a quién'));
    final campos = find.byType(TextField);
    await tester.enterText(campos.at(0), 'María López');
    await tester.enterText(campos.at(1), 'Zaragoza 45, Centro');
    await tester.enterText(campos.at(2), '3461234567');
    await tester.pumpAndSettle();
    await tocar(tester, find.text('Guardar'));
    expect(find.text('Mamá · María López'), findsOneWidget);
    expect(find.text('\$33.00 USD'), findsOneWidget);

    // Pagar (simulado)
    await tocar(tester, find.text('Pagar \$33 USD'));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    // M5: entregado, con foto y dedicatoria
    expect(
      find.text('Tu mamá ya recibió su pastel tres leches'),
      findsOneWidget,
    );
    expect(find.text('Entregado a María'), findsOneWidget);
    expect(find.text('«Te quiero, mamá»'), findsOneWidget);
    expect(find.text('Mándale un mensaje por WhatsApp'), findsOneWidget);

    // Quedó guardado para la próxima vez
    await tester.runAsync(() async {
      final regalos = await RepositorioDemo(latencia: Duration.zero).regalos();
      final envios = await EnviosFamilia.instancia.envios(regalos);
      expect(envios.single.eleccion['Sabor'], 'Durazno');
      expect(envios.single.para.telefono, '3461234567');
      final familia = await EnviosFamilia.instancia.familia();
      expect(familia.single.nombre, 'María López');
    });
  });

  testWidgets('el inicio del paisano invita a mandar algo y repetir', (
    tester,
  ) async {
    final antes = Envio.pasoDemo;
    Envio.pasoDemo = Duration.zero;
    addTearDown(() => Envio.pasoDemo = antes);
    await tester.runAsync(() async {
      final regalos = await RepositorioDemo(latencia: Duration.zero).regalos();
      await EnviosFamilia.instancia.pagar(
        regalo: regalos.firstWhere((r) => r.nombre == 'Despensa completa'),
        para: const Destinatario(
          nombre: 'María López',
          parentesco: 'Mamá',
          direccion: 'Zaragoza 45',
          telefono: '3461234567',
        ),
        cuando: 'Mañana',
      );
    });

    await montar(
      tester,
      const Scaffold(body: TarjetaFamilia(municipio: 'Teocaltiche')),
    );
    expect(find.text('MÁNDALE A TU FAMILIA'), findsOneWidget);
    expect(find.text('Ver regalos'), findsOneWidget);
    expect(
      find.text('Despensa completa para tu mamá · entregado'),
      findsOneWidget,
    );

    // «Mandar otra vez» ya sabe a quién
    await tocar(tester, find.text('Mandar otra vez'));
    expect(find.text('Mamá · María López'), findsOneWidget);
    expect(find.text('Pagar \$59 USD'), findsOneWidget);
  });
}
