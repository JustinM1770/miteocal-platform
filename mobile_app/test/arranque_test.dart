import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miteocal/datos/modelos/perfil.dart';
import 'package:miteocal/datos/repositorio_demo.dart';
import 'package:miteocal/datos/sesion.dart';
import 'package:miteocal/main.dart';
import 'package:miteocal/pantallas/perfil/acerca_pagina.dart';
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

    testWidgets('sin el logo de la administración', (t) async {
      await abrir(t);
      expect(find.text('Nodex'), findsOneWidget);
      expect(find.text('Crear mi cuenta'), findsOneWidget);
      final imagenes = t
          .widgetList<Image>(find.byType(Image))
          .map((i) => i.image.toString());
      expect(imagenes.any((i) => i.contains('teocaltiche-admin')), isFalse);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('las láminas avanzan solas', (t) async {
      await abrir(t);
      expect(find.text('Agua y basura, a la hora'), findsNothing);
      await avanzar(t, 55);
      expect(find.text('Agua y basura, a la hora'), findsOneWidget);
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
      expect(find.text('¿Cómo te llamas y dónde vives?'), findsOneWidget);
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
      expect(find.text('Verifica tu teléfono'), findsOneWidget);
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
  });
}
