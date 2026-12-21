import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miteocal/datos/modelos/perfil.dart';
import 'package:miteocal/datos/modelos/reporte.dart';
import 'package:miteocal/datos/repositorio_demo.dart';
import 'package:miteocal/datos/repositorio_firestore.dart';
import 'package:miteocal/datos/sesion.dart';
import 'package:miteocal/main.dart';
import 'package:miteocal/nucleo/servicios/favoritos.dart';
import 'package:miteocal/nucleo/widgets/bento.dart';
import 'package:miteocal/nucleo/widgets/boton_favorito.dart';
import 'package:shared_preferences/shared_preferences.dart';

const ana = Perfil(
  uid: 'u1',
  nombre: 'Ana Martínez López',
  telefono: '3461234567',
  direccion: 'Zaragoza 45',
  coloniaId: 'teocaltiche-centro',
);

class _SinRed extends RepositorioDemo {
  _SinRed() : super(latencia: Duration.zero);
  @override
  Future<void> borrarMisDatos() async => throw Exception('sin red');
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  // Inicio tiene animaciones sin fin: pumpAndSettle no terminaría
  Future<void> avanzar(WidgetTester t) async {
    for (var i = 0; i < 15; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<Sesion> abrirPerfil(WidgetTester t, RepositorioDemo repo) async {
    t.view.physicalSize = const Size(1179, 2556);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final sesion = Sesion();
    await sesion.guardar(ana);
    await t.pumpWidget(AppMiTeocal(repositorio: repo, sesion: sesion));
    await avanzar(t);
    await t.tap(find.text('AM'));
    await avanzar(t);
    expect(find.text('Mi perfil'), findsOneWidget);
    return sesion;
  }

  Future<void> cerrarApp(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  }

  group('Firestore', () {
    late FakeFirebaseFirestore bd;
    late CollectionReference<Map<String, dynamic>> reportes;
    late RepositorioFirestore repo;

    setUp(() async {
      bd = FakeFirebaseFirestore();
      final raiz = bd.collection('municipios').doc('teocaltiche');
      await raiz.set({'nombre': 'Teocaltiche'});
      reportes = raiz.collection('reportes');
      repo = RepositorioFirestore(bd: bd, uidDeSesion: () async => 'yo');
      Map<String, dynamic> r(String uid, String folio, int dia) => {
        'uid': uid,
        'folio': folio,
        'tipo': 'bache',
        'colonia': 'Centro',
        'nombre': 'Ana',
        'telefono': '3461234567',
        'direccion': 'Zaragoza 45',
        'estado': 'recibido',
        'historial': <Map<String, dynamic>>[],
        'creadoEn': Timestamp.fromDate(DateTime(2026, 12, dia)),
      };
      await reportes.doc('a').set(r('yo', 'TEO-1', 1));
      await reportes.doc('b').set(r('yo', 'TEO-2', 5));
      await reportes.doc('c').set(r('otro', 'TEO-3', 9));
    });

    test('solo trae los míos, el más nuevo primero', () async {
      final l = await repo.misReportes().first;
      expect(l.map((r) => r.folio), ['TEO-2', 'TEO-1']);
    });

    test('llega sola la respuesta que escribe el panel', () async {
      final espera = expectLater(
        repo.misReportes().map((l) => l.firstWhere((r) => r.id == 'a')),
        emitsThrough(
          isA<Reporte>()
              .having((r) => r.avance, 'avance', EstadoReporte.enProceso)
              .having((r) => r.respuesta, 'respuesta', 'Ya va la cuadrilla')
              .having((r) => r.historial.length, 'historial', 1),
        ),
      );
      await reportes.doc('a').update({
        'estado': 'en_proceso',
        'respuesta': 'Ya va la cuadrilla',
        'historial': [
          {
            'estado': 'en_proceso',
            'mensaje': 'Ya va la cuadrilla',
            'autor': 'Laura',
            'fecha': Timestamp.now(),
          },
        ],
      });
      await espera;
    });

    test('eliminar la cuenta quita mis datos y no toca a otros', () async {
      await repo.borrarMisDatos();
      for (final id in ['a', 'b']) {
        final d = (await reportes.doc(id).get()).data()!;
        expect(d['nombre'], 'Cuenta eliminada');
        expect(d['telefono'], '');
        expect(d['direccion'], '');
        expect(d['tipo'], 'bache');
      }
      expect((await reportes.doc('c').get()).data()!['nombre'], 'Ana');
    });
  });

  test('cerrar olvida todo menos la apariencia y la cuenta', () async {
    SharedPreferences.setMockInitialValues({
      'apariencia': 'oscuro',
      'pases_feria': ['x'],
      'voto_reina': 'y',
    });
    final s = Sesion();
    await s.guardar(ana);
    await s.cerrar();
    expect(s.registrado, isFalse);
    // La cuenta se queda para volver a entrar con «Ya tengo cuenta»
    expect((await SharedPreferences.getInstance()).getKeys(), {
      'apariencia',
      'cuentas',
    });
  });

  testWidgets('editar mis datos los guarda', (t) async {
    final sesion = await abrirPerfil(
      t,
      RepositorioDemo(latencia: Duration.zero),
    );
    await t.tap(find.text('Mis datos'));
    await avanzar(t);
    await t.tap(find.text('Nombre'));
    await avanzar(t);
    await t.enterText(find.byType(TextField), 'Ana Ruiz');
    await avanzar(t);
    await t.tap(find.text('Guardar'));
    await avanzar(t);
    expect(sesion.perfil!.nombre, 'Ana Ruiz');
    expect(sesion.perfil!.telefono, '3461234567');
    expect(sesion.perfil!.coloniaId, 'teocaltiche-centro');
    expect(find.text('Ana Ruiz'), findsOneWidget);
    await cerrarApp(t);
  });

  testWidgets('mis reportes muestra en qué va cada uno', (t) async {
    await abrirPerfil(t, RepositorioDemo(latencia: Duration.zero));
    expect(find.text('1 en curso'), findsOneWidget);
    await t.tap(find.text('MIS REPORTES'));
    await avanzar(t);
    expect(find.text('En proceso'), findsWidgets);
    expect(find.text('Resuelto'), findsOneWidget);
    await t.tap(find.text('Fuga de agua').last);
    await avanzar(t);
    expect(find.text('TEC-4821'), findsOneWidget);
    expect(
      find.text('La cuadrilla va mañana a primera hora.').hitTestable(),
      findsOneWidget,
      reason: 'la respuesta sale una sola vez',
    );
    await cerrarApp(t);
  });

  testWidgets('un negocio favorito sale en mi perfil y se puede quitar', (
    t,
  ) async {
    final repo = RepositorioDemo(latencia: Duration.zero);
    // Fuera del reloj de prueba: el repositorio espera de verdad
    final negocio = (await t.runAsync(repo.comercios))!.first;
    Favoritos.instancia.olvidar();
    await Favoritos.instancia.poner(TipoFavorito.negocio, negocio.id, true);
    await abrirPerfil(t, repo);
    await t.tap(find.text('Mis favoritos'));
    await avanzar(t);
    expect(find.text('NEGOCIOS'), findsOneWidget);
    expect(find.text(negocio.nombre), findsOneWidget);

    await t.tap(find.byType(BotonFavorito).hitTestable());
    await avanzar(t);
    expect(find.text(negocio.nombre), findsNothing);
    expect(find.text('Ver negocios'), findsOneWidget);

    await t.tap(find.text('Deshacer'));
    await avanzar(t);
    expect(find.text(negocio.nombre), findsOneWidget);
    await cerrarApp(t);
  });

  test('las escuelas que sigo se pueden dejar de seguir', () async {
    final repo = RepositorioDemo(latencia: Duration.zero);
    final ids = (await repo.escuelas()).map((e) => e.id).take(2).toList();
    Favoritos.instancia.olvidar();
    await Favoritos.instancia.sugerir(TipoFavorito.escuela, ids);
    await Favoritos.instancia.poner(TipoFavorito.escuela, ids.first, false);
    await Favoritos.instancia.poner(TipoFavorito.escuela, ids.last, false);
    // Quien ya decidió no seguir ninguna no las vuelve a recibir
    await Favoritos.instancia.sugerir(TipoFavorito.escuela, ids);
    expect(Favoritos.instancia.de(TipoFavorito.escuela), isEmpty);
  });

  testWidgets('eliminar la cuenta regresa a la bienvenida', (t) async {
    final repo = RepositorioDemo(latencia: Duration.zero);
    final sesion = await abrirPerfil(t, repo);
    await t.ensureVisible(find.text('Eliminar mi cuenta'));
    await avanzar(t);
    await t.tap(find.text('Eliminar mi cuenta'));
    await avanzar(t);
    expect(sesion.registrado, isTrue, reason: 'primero pregunta');
    await t.tap(find.widgetWithText(BotonPildora, 'Eliminar mi cuenta'));
    await avanzar(t);
    expect(sesion.registrado, isFalse);
    expect(find.text('Mi perfil'), findsNothing);
    expect(await repo.misReportes().first, isEmpty);
    await cerrarApp(t);
  });

  testWidgets('si no se pudo borrar, lo dice y no cierra la sesión', (t) async {
    final sesion = await abrirPerfil(t, _SinRed());
    await t.ensureVisible(find.text('Eliminar mi cuenta'));
    await avanzar(t);
    await t.tap(find.text('Eliminar mi cuenta'));
    await avanzar(t);
    await t.tap(find.widgetWithText(BotonPildora, 'Eliminar mi cuenta'));
    await avanzar(t);
    expect(find.textContaining('No pudimos borrar'), findsOneWidget);
    expect(sesion.registrado, isTrue);
    await cerrarApp(t);
  });
}
