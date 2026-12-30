import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miteocal/datos/modelos/contenido.dart';
import 'package:miteocal/datos/repositorio.dart';
import 'package:miteocal/datos/repositorio_firestore.dart';

Future<FakeFirebaseFirestore> conNoticias({bool veda = false}) async {
  final bd = FakeFirebaseFirestore();
  final raiz = bd.collection('municipios').doc(municipioId);
  await raiz.set({'nombre': 'Teocaltiche', 'activo': true});
  var i = 0;
  for (final c in ['Obras', 'Salud', 'Gobierno', 'Seguridad', 'Cultura']) {
    await raiz.collection('noticias').doc('n$i').set({
      'titulo': 'Noticia de $c',
      'cuerpo': '',
      'categoria': c,
      'publicadaEn': Timestamp.fromMillisecondsSinceEpoch(
        1700000000000 + i++ * 1000,
      ),
    });
  }
  await raiz.collection('encuestas').doc('e1').set({
    'pregunta': '¿Qué calle sigue?',
    'opciones': ['Hidalgo', 'Morelos'],
    'activa': true,
  });
  if (veda) {
    await raiz.collection('config').doc('veda').set({
      'activa': true,
      'motivo': 'Proceso electoral 2027',
    });
  }
  return bd;
}

void main() {
  test('sin veda salen todas las noticias y la encuesta', () async {
    final repo = RepositorioFirestore(
      bd: await conNoticias(),
      uidDeSesion: () async => 'u1',
    );
    expect((await repo.noticias(max: 10).first).length, 5);
    expect(await repo.encuestas(), isNotEmpty);
    expect((await repo.veda()).activa, isFalse);
  });

  test('en veda solo salud y protección civil, sin encuestas', () async {
    final repo = RepositorioFirestore(
      bd: await conNoticias(veda: true),
      uidDeSesion: () async => 'u1',
    );
    final n = await repo.noticias(max: 10).first;
    expect(n.map((x) => x.categoria).toSet(), {'Salud', 'Seguridad'});
    expect(await repo.encuestas(), isEmpty);
    expect((await repo.veda()).motivo, 'Proceso electoral 2027');
  });

  test('la veda la decide «activa»', () {
    expect(Veda.desdeMapa(null).activa, isFalse);
    expect(Veda.desdeMapa({'activa': false}).permiteNoticia('Obras'), isTrue);
    expect(Veda.desdeMapa({'activa': true}).permiteNoticia('Obras'), isFalse);
  });

  test('una noticia programada no sale antes de su hora', () async {
    final bd = await conNoticias();
    await bd
        .collection('municipios')
        .doc(municipioId)
        .collection('noticias')
        .doc('futura')
        .set({
          'titulo': 'Sale el lunes',
          'cuerpo': '',
          'categoria': 'Obras',
          'publicadaEn': Timestamp.fromDate(
            DateTime.now().add(const Duration(days: 3)),
          ),
        });
    final repo = RepositorioFirestore(bd: bd, uidDeSesion: () async => 'u1');
    final n = await repo.noticias(max: 10).first;
    expect(n.map((x) => x.titulo), isNot(contains('Sale el lunes')));
    expect(n.length, 5);
  });

  test('al activar la veda se ocultan al momento', () async {
    final bd = await conNoticias();
    final repo = RepositorioFirestore(bd: bd, uidDeSesion: () async => 'u1');
    final listas = <int>[];
    final sub = repo.noticias(max: 10).listen((n) => listas.add(n.length));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await bd
        .collection('municipios')
        .doc(municipioId)
        .collection('config')
        .doc('veda')
        .set({'activa': true});
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await sub.cancel();
    expect(listas.first, 5);
    expect(listas.last, 2);
  });
}
