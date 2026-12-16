import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miteocal/datos/modelos/contenido.dart';
import 'package:miteocal/datos/modelos/perfil.dart';
import 'package:miteocal/datos/modelos/propuesta.dart';
import 'package:miteocal/datos/repositorio.dart';
import 'package:miteocal/datos/repositorio_demo.dart';
import 'package:miteocal/datos/repositorio_firestore.dart';
import 'package:miteocal/datos/sesion.dart';
import 'package:miteocal/nucleo/widgets/mapa_3d.dart';
import 'package:miteocal/pantallas/comercio/destacados.dart';
import 'package:miteocal/pantallas/comercio/negocio_pagina.dart';
import 'package:miteocal/pantallas/publicar/publicar_pagina.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _perfil = Perfil(
  uid: 'u1',
  nombre: 'Ana López',
  telefono: '3461234567',
  direccion: 'Zaragoza 45',
  coloniaId: 'teocaltiche-centro',
);

void main() {
  late FakeFirebaseFirestore bd;
  late RepositorioFirestore repo;
  CollectionReference<Map<String, dynamic>> col(String n) =>
      bd.collection('municipios').doc('teocaltiche').collection(n);

  setUp(() {
    bd = FakeFirebaseFirestore();
    repo = RepositorioFirestore(
      bd: bd,
      id: 'teocaltiche',
      uidDeSesion: () async => 'u1',
    );
  });

  Future<void> publicar(
    String id,
    String tipo,
    Map<String, dynamic> datos, {
    Duration? caduca,
  }) => col('publicaciones').doc(id).set({
    'tipo': tipo,
    'canal': 'publico',
    'titulo': 'Título $id',
    'mensaje': 'Texto',
    'datos': datos,
    'publicarEn': Timestamp.fromDate(
      DateTime.now().subtract(const Duration(hours: 1)),
    ),
    'caducaEn': caduca == null
        ? null
        : Timestamp.fromDate(DateTime.now().add(caduca)),
  });

  group('lo que publica el panel llega a la app', () {
    test('vacantes, clasificados y esquelas; lo vencido no', () async {
      await publicar('v1', 'vacante', {
        'negocio': 'Abarrotes',
        'categoria': 'Medio tiempo',
        'salario': r'$5,000',
        'contacto': '+52 346 123 4567',
      }, caduca: const Duration(days: 1));
      await publicar('v2', 'vacante', {}, caduca: const Duration(days: -1));
      await publicar('c1', 'clasificado', {'categoria': 'Vehículo'});
      await publicar('e1', 'esquela', {
        'fallecio': '2026-12-10',
        'lugar': 'Parroquia',
        'fecha': '2026-12-18',
        'hora': '18:00',
      });

      final v = await repo.vacantes();
      expect(v.single.puesto, 'Título v1');
      expect(v.single.empresa, 'Abarrotes');
      expect(v.single.contacto, '3461234567');
      expect((await repo.clasificados()).single.categoria, 'Vehículo');
      final e = (await repo.esquelas()).single;
      expect(e.misa, 'Misa · 18 de diciembre, 18:00 hrs');
      expect(e.fallecio, DateTime(2026, 12, 10));
    });

    test('el negocio usa los campos del panel', () async {
      await col('comercios').doc('a').set({
        'nombre': 'Florería',
        'categoria': 'Tiendas',
        'whatsapp': '+523461234567',
        'destacado': true,
        'qboard': {'tienda': 'https://qboard.mx/floreria', 'desde': 'x'},
      });
      await col(
        'comercios',
      ).doc('b').set({'nombre': 'Oculto', 'activo': false});
      await col('comercios').doc('c').set({
        'nombre': 'Venció',
        'destacado': true,
        'destacadoHasta': '2020-01-31',
      });

      await col('comercios').doc('d').set({
        'nombre': 'Cantina',
        'destacado': true,
        'licencia': {'alcohol': true},
      });

      final lista = await repo.comercios();
      expect(lista.map((c) => c.nombre), ['Cantina', 'Florería', 'Venció']);
      final c = lista[1];
      expect(c.whatsapp, '3461234567');
      final enlace = enlacePedido(c)!;
      expect(enlace.path, '/floreria');
      expect(enlace.queryParameters['ref'], 'miteocal');
      expect((await repo.destacados()).map((c) => c.nombre), ['Florería']);
    });
  });

  group('proponer', () {
    const nueva = NuevaPropuesta(
      tipo: TipoPropuesta.vacante,
      titulo: 'Cajera',
      datos: {'contacto': '3461234567'},
    );

    test('queda en revisión y el vecino ve la respuesta', () async {
      await repo.enviarPropuesta(nueva, _perfil);
      final doc = (await col('propuestas').get()).docs.single;
      expect(doc['uid'], 'u1');
      expect(doc['tipo'], 'vacante');
      expect(doc['estado'], 'pendiente');

      await doc.reference.update({
        'estado': 'rechazada',
        'motivo': 'Falta el negocio',
      });
      final p = (await repo.misPropuestas().first).single;
      expect(p.estado, EstadoPropuesta.rechazada);
      expect(p.motivo, 'Falta el negocio');
    });

    test('retirarla también quita el anuncio', () async {
      await repo.enviarPropuesta(nueva, _perfil);
      final doc = (await col('propuestas').get()).docs.single;
      await publicar('p1', 'vacante', {'contacto': '3461234567'});
      await doc.reference.update({
        'estado': 'publicada',
        'publicacionId': 'p1',
      });

      await repo.quitarPropuesta((await repo.misPropuestas().first).single);
      expect((await col('propuestas').get()).docs, isEmpty);
      // Que `datos` quede vacío lo exige la regla y se prueba en
      // backend/pruebas: el simulador fusiona los mapas en vez de cambiarlos
      expect((await col('publicaciones').doc('p1').get())['mensaje'], '');
      expect(await repo.vacantes(), isEmpty);
    });

    test('eliminar la cuenta retira lo publicado', () async {
      await repo.enviarPropuesta(nueva, _perfil);
      await repo.borrarMisDatos();
      expect((await col('propuestas').get()).docs, isEmpty);
    });
  });

  testWidgets('el formulario dice qué falta y luego envía', (t) async {
    SharedPreferences.setMockInitialValues({});
    final demo = RepositorioDemo(latencia: Duration.zero);
    final sesion = Sesion();
    await sesion.guardar(_perfil);
    t.view.physicalSize = const Size(1170, 4200);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MultiProvider(
        providers: [
          Provider<Repositorio>.value(value: demo),
          ChangeNotifierProvider.value(value: sesion),
        ],
        child: const MaterialApp(home: PublicarPagina(TipoPropuesta.vacante)),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Enviar a revisión'));
    await t.pumpAndSettle();
    expect(find.text('Falta: puesto.'), findsOneWidget);

    final campos = find.byType(TextField);
    await t.enterText(campos.at(0), 'Cajera');
    await t.enterText(campos.at(1), 'Abarrotes');
    await t.enterText(campos.at(2), r'$6,000');
    await t.enterText(campos.at(4), 'Ninguno');
    await t.tap(find.text('Medio tiempo'));
    await t.tap(find.text('Enviar a revisión'));
    await t.pumpAndSettle();
    expect(find.text('Lo recibimos'), findsOneWidget);
    final mias = await t.runAsync(() => demo.misPropuestas().first);
    expect(mias!.first.titulo, 'Cajera');
    expect(mias.first.estado, EstadoPropuesta.pendiente);
  });

  test('los destacados se turnan el primer lugar', () {
    const a = Comercio(id: 'a', nombre: 'A', categoria: '', direccion: '');
    const b = Comercio(id: 'b', nombre: 'B', categoria: '', direccion: '');
    final t = DateTime(2026, 12, 15, 10);
    final primeros = {
      for (var h = 0; h < 2; h++)
        enTurno([a, b], t.add(Duration(hours: h))).first.id,
    };
    expect(primeros, {'a', 'b'});
  });

  test('los marcadores caen donde los pone Mapbox', () {
    // Valores tomados de map.project() de Mapbox GL con esta misma cámara
    const c = Camara(
      centro: LatLng(21.4333, -102.5736),
      zoom: 16,
      giro: -18,
      inclinacion: 58,
    );
    for (final (p, x, y) in const [
      (LatLng(21.4333, -102.5736), 248.0, 210.0),
      (LatLng(21.4353, -102.5716), 450.89, 150.28),
      (LatLng(21.4318, -102.5756), -4.70, 261.03),
      (LatLng(21.4330, -102.5700), 624.95, 295.27),
    ]) {
      final o = proyectar(p, c, const Size(496, 420))!;
      expect(o.dx, closeTo(x, 1.5));
      expect(o.dy, closeTo(y, 1.5));
    }
  });
}
