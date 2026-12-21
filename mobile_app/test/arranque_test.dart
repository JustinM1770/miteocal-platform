import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:miteocal/datos/modelos/perfil.dart';
import 'package:miteocal/datos/repositorio.dart';
import 'package:miteocal/datos/repositorio_demo.dart';
import 'package:miteocal/datos/sesion.dart';
import 'package:miteocal/main.dart';
import 'package:miteocal/nucleo/servicios/paises.dart';
import 'package:miteocal/pantallas/perfil/acerca_pagina.dart';
import 'package:miteocal/pantallas/registro/listo_pagina.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const ana = Perfil(
  uid: 'u1',
  nombre: 'Ana Martínez López',
  telefono: '3461234567',
  direccion: 'Zaragoza 45',
  coloniaId: 'teocaltiche-centro',
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('la versión de «Acerca de» es la de pubspec.yaml', () {
    final linea = File(
      'pubspec.yaml',
    ).readAsLinesSync().firstWhere((l) => l.startsWith('version:'));
    expect(linea.trim(), 'version: $versionApp+$compilacionApp');
  });

  group('Cuentas en el teléfono', () {
    test('cerrar sesión conserva la cuenta para volver a entrar', () async {
      final s = Sesion();
      await s.guardar(ana);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('permisos_vistos', true);
      await prefs.setString('apariencia', 'oscuro');
      await prefs.setBool('mayor_de_edad', true);

      await s.cerrar();
      expect(s.registrado, isFalse);
      expect((await s.buscarCuenta(ana.telefono))?.nombre, ana.nombre);
      expect(await s.buscarCuenta('3460000000'), isNull);
      // Lo del teléfono se queda; lo del vecino se va
      expect(prefs.getBool('permisos_vistos'), isTrue);
      expect(prefs.getString('apariencia'), 'oscuro');
      expect(prefs.getBool('mayor_de_edad'), isNull);
    });

    test('un perfil de antes de las cuentas se guarda al salir', () async {
      SharedPreferences.setMockInitialValues({
        'perfil':
            '{"uid":"u1","nombre":"Ana Martínez López",'
            '"telefono":"3461234567","direccion":"","colonia":"x"}',
      });
      final s = Sesion();
      await s.cargar();
      await s.cerrar();
      expect((await s.buscarCuenta('3461234567'))?.uid, 'u1');
    });

    test('eliminar la cuenta la olvida también', () async {
      final s = Sesion();
      await s.guardar(ana);
      await s.cerrar(olvidarCuenta: true);
      expect(await s.buscarCuenta(ana.telefono), isNull);
    });

    test('cambiar de colonia actualiza la cuenta guardada', () async {
      final s = Sesion();
      await s.guardar(ana);
      await s.cambiarColonia('el-tanque');
      await s.cerrar();
      expect((await s.buscarCuenta(ana.telefono))?.coloniaId, 'el-tanque');
    });
  });

  group('Bienvenida y «Ya tengo cuenta»', () {
    Future<void> avanzar(WidgetTester t, [int veces = 10]) async {
      for (var i = 0; i < veces; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    Future<Sesion> abrir(WidgetTester t) async {
      t.view.physicalSize = const Size(1179, 2556);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      final sesion = Sesion();
      await t.pumpWidget(
        AppMiTeocal(
          repositorio: RepositorioDemo(latencia: Duration.zero),
          sesion: sesion,
        ),
      );
      await avanzar(t);
      return sesion;
    }

    testWidgets('el corazón del municipio, sin la administración', (t) async {
      await abrir(t);
      expect(find.text('Teocaltiche'), findsOneWidget);
      expect(find.text('Jalisco · con Nodex'), findsOneWidget);
      expect(find.text('Crear mi cuenta'), findsOneWidget);
      final imagenes = t
          .widgetList<Image>(find.byType(Image))
          .map((i) => i.image.toString());
      expect(imagenes.any((i) => i.contains('municipio-logo')), isTrue);
      expect(imagenes.any((i) => i.contains('teocaltiche-admin')), isFalse);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('las láminas avanzan solas', (t) async {
      await abrir(t);
      expect(find.text('Agua, basura y avisos, a la hora'), findsNothing);
      await avanzar(t, 55);
      expect(find.text('Agua, basura y avisos, a la hora'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('un número sin cuenta ofrece crearla', (t) async {
      await abrir(t);
      await t.tap(find.text('Ya tengo cuenta'));
      await avanzar(t);
      await t.enterText(find.byType(TextField), '346 999 9999');
      await t.pump();
      await t.tap(find.text('Continuar'));
      await avanzar(t);
      expect(
        find.text('No encontramos una cuenta con ese número'),
        findsOneWidget,
      );
      await t.tap(find.text('Crear mi cuenta'));
      await avanzar(t, 6);
      expect(find.text('¿Cómo te llamas?'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('con cuenta: código, «Hola de nuevo» y adentro', (t) async {
      final previa = Sesion();
      await previa.guardar(ana);
      await previa.cerrar();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('permisos_vistos', true);

      final sesion = await abrir(t);
      await t.tap(find.text('Ya tengo cuenta'));
      await avanzar(t);
      await t.enterText(find.byType(TextField), '3461234567');
      await t.pump();
      await t.tap(find.text('Continuar'));
      await avanzar(t);
      expect(find.text('Escribe el código'), findsOneWidget);
      expect(
        find.text('Lo enviamos por SMS al +52 346 123 4567'),
        findsOneWidget,
      );
      await t.enterText(find.byType(TextField), '1234');
      await avanzar(t);
      expect(find.text('Hola de nuevo, Ana'), findsOneWidget);
      // Entra sola después de un momento
      await avanzar(t, 30);
      expect(sesion.registrado, isTrue);
      expect(sesion.perfil?.uid, ana.uid);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
    });

    testWidgets('crear: una pregunta por pantalla hasta la colonia', (t) async {
      await abrir(t);
      await t.tap(find.text('Crear mi cuenta'));
      await avanzar(t);
      expect(find.text('¿Cómo te llamas?'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'Ana Martínez');
      await t.pump();
      await t.tap(find.text('Continuar'));
      await avanzar(t);
      expect(find.text('Tu número de celular'), findsOneWidget);
      await t.enterText(find.byType(TextField), '3461234567');
      await t.pump();
      // Se acomoda en grupos mientras se escribe
      expect(
        t.widget<TextField>(find.byType(TextField)).controller?.text,
        '346 123 4567',
      );
      await t.tap(find.text('Continuar'));
      await avanzar(t);
      expect(find.text('Escribe el código'), findsOneWidget);
      // Sin botón: con el último dígito sigue solo
      await t.enterText(find.byType(TextField), '1234');
      await avanzar(t, 26);
      expect(find.text('¿Dónde vives?'), findsOneWidget);
      expect(find.text('Usar mi ubicación'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
    });

    testWidgets('regresar en un paso vuelve al anterior', (t) async {
      await abrir(t);
      await t.tap(find.text('Crear mi cuenta'));
      await avanzar(t);
      await t.enterText(find.byType(TextField), 'Ana');
      await t.pump();
      await t.tap(find.text('Continuar'));
      await avanzar(t);
      await t.tap(find.byIcon(LucideIcons.chevronLeft));
      await avanzar(t);
      expect(find.text('¿Cómo te llamas?'), findsOneWidget);
      // Lo escrito sigue ahí
      expect(
        t.widget<TextField>(find.byType(TextField)).controller?.text,
        'Ana',
      );
      await t.pumpWidget(const SizedBox());
    });
  });

  group('Paisanos y celulares de otro país', () {
    test('México se guarda como antes; otro país con su lada', () {
      expect(mexico.guardar('3461234567'), '3461234567');
      final eu = paises.firstWhere((p) => p.iso == 'US');
      expect(eu.guardar('3235551234'), '+13235551234');
      expect(telefonoInternacional('3461234567'), '+523461234567');
      expect(telefonoInternacional('+13235551234'), '+13235551234');
      expect(telefonoBonito('+13235551234'), '+1 323 555 1234');
      final gt = paises.firstWhere((p) => p.iso == 'GT');
      expect(gt.valido('5512345'), isFalse);
      expect(gt.valido('55123456'), isTrue);
      expect(separarTelefono('+50255123456').$1.iso, 'GT');
    });

    test('el perfil recuerda que vive fuera', () {
      const p = Perfil(
        uid: 'u2',
        nombre: 'Beto',
        telefono: '+13235551234',
        coloniaId: 'teocaltiche-centro',
        vivoFuera: true,
      );
      final de = Perfil.desdeMapa(p.aMapa());
      expect(de.vivoFuera, isTrue);
      expect(de.telefonoBonito, '+1 323 555 1234');
      expect(Perfil.desdeMapa(ana.aMapa()).vivoFuera, isFalse);
    });

    testWidgets('con celular de EE. UU. sigue la colonia de su familia', (
      t,
    ) async {
      t.view.physicalSize = const Size(1179, 2556);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        AppMiTeocal(
          repositorio: RepositorioDemo(latencia: Duration.zero),
          sesion: Sesion(),
        ),
      );
      Future<void> avanzar([int veces = 10]) async {
        for (var i = 0; i < veces; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
      }

      await avanzar();
      await t.tap(find.text('Crear mi cuenta'));
      await avanzar();
      // Dos letras bastan
      await t.enterText(find.byType(TextField), 'Li');
      await t.pump();
      await t.tap(find.text('Continuar'));
      await avanzar();
      await t.tap(find.textContaining('+52'));
      await avanzar();
      expect(find.text('¿De qué país es tu celular?'), findsOneWidget);
      await t.tap(find.text('Estados Unidos'));
      await avanzar();
      expect(find.textContaining('+1'), findsWidgets);
      expect(find.textContaining('Desde Estados Unidos'), findsOneWidget);
      await t.enterText(find.byType(TextField), '3235551234');
      await t.pump();
      await t.tap(find.text('Continuar'));
      await avanzar();
      expect(
        find.text('Lo enviamos por SMS al +1 323 555 1234'),
        findsOneWidget,
      );
      await t.enterText(find.byType(TextField), '1234');
      await avanzar(14);
      expect(find.text('¿De qué colonia es tu familia?'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
    });
  });

  testWidgets('«Listo» guarda la sesión al terminar', (t) async {
    final sesion = Sesion();
    await t.pumpWidget(
      MultiProvider(
        providers: [
          Provider<Repositorio>.value(
            value: RepositorioDemo(latencia: Duration.zero),
          ),
          ChangeNotifierProvider<Sesion>.value(value: sesion),
        ],
        child: const MaterialApp(home: ListoPagina(perfil: ana)),
      ),
    );
    await t.pump(const Duration(milliseconds: 900));
    expect(find.text('Listo, Ana'), findsOneWidget);
    expect(sesion.registrado, isFalse);
    await t.pump(ListoPagina.duracion);
    await t.pump();
    expect(sesion.registrado, isTrue);
  });
}
