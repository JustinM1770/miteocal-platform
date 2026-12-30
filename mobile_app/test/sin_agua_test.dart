import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miteocal/datos/modelos/sin_agua.dart';
import 'package:miteocal/datos/repositorio.dart';
import 'package:miteocal/datos/repositorio_demo.dart';
import 'package:miteocal/datos/repositorio_firestore.dart';
import 'package:miteocal/pantallas/inicio/widgets/tarjeta_sin_agua.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _montar(Repositorio repo, {bool yaSabe = false}) => Provider.value(
  value: repo,
  child: MaterialApp(
    home: Scaffold(
      body: TarjetaSinAgua(
        coloniaId: 'teocaltiche-centro',
        coloniaNombre: 'Teocaltiche Centro',
        municipioYaSabe: yaSabe,
      ),
    ),
  ),
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('avisa, ve a sus vecinos y marca que regresó', (t) async {
    final repo = RepositorioDemo(latencia: Duration.zero);
    await t.pumpWidget(_montar(repo));
    await t.pumpAndSettle();
    expect(find.text('¿En tu casa no hay agua?'), findsOneWidget);

    await t.tap(find.text('No tengo'));
    await t.pumpAndSettle();
    expect(find.text('Gracias, ya avisaste'), findsOneWidget);
    expect(
      find.textContaining('Tú y 4 vecinos de Teocaltiche Centro'),
      findsOneWidget,
    );
    expect(repo.avisosSinAgua, hasLength(1));

    // Al volver a abrir la app recuerda que ya avisó
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(_montar(repo));
    await t.pumpAndSettle();
    expect(find.text('Gracias, ya avisaste'), findsOneWidget);

    await t.tap(find.text('Ya regresó el agua'));
    await t.pumpAndSettle();
    expect(find.text('¿En tu casa no hay agua?'), findsOneWidget);
    expect(repo.avisosSinAgua, isEmpty);
  });

  testWidgets('si el municipio ya publicó «Sin servicio» no pregunta', (
    t,
  ) async {
    await t.pumpWidget(
      _montar(RepositorioDemo(latencia: Duration.zero), yaSabe: true),
    );
    await t.pumpAndSettle();
    expect(find.text('¿En tu casa no hay agua?'), findsNothing);
  });

  test('no deja avisar dos veces en media hora', () async {
    final repo = RepositorioDemo(latencia: Duration.zero);
    await repo.avisarSinAgua('c1');
    expect(
      () => repo.avisarSinAgua('c1'),
      throwsA(isA<AvisoSinAguaReciente>()),
    );
  });

  test(
    'Firestore: guarda el aviso y cuenta solo a los que siguen sin agua',
    () async {
      final bd = FakeFirebaseFirestore();
      final repo = RepositorioFirestore(bd: bd, uidDeSesion: () async => 'u1');
      final a = await repo.avisarSinAgua('teocaltiche-centro');
      final raiz = bd.collection('municipios').doc(municipioId);
      final doc = await raiz.collection('sinAgua').doc(a.id).get();
      expect(doc.data()!['uid'], 'u1');
      expect(doc.data()!['colonia'], 'teocaltiche-centro');
      expect(
        (await raiz.collection('limites').doc('u1_agua').get()).exists,
        isTrue,
      );
      expect(await repo.vecinosSinAgua('teocaltiche-centro').first, 1);
      await repo.yaRegresoElAgua(a);
      expect(await repo.vecinosSinAgua('teocaltiche-centro').first, 0);
    },
  );
}
