import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miteocal/datos/modelos/aviso.dart';
import 'package:miteocal/datos/modelos/contenido.dart';
import 'package:miteocal/datos/modelos/encuesta.dart';
import 'package:miteocal/datos/repositorio_demo.dart';

void main() {
  test('una alerta del panel llega como Protección Civil con sus datos', () {
    final a = Aviso.desdeMapa('x', {
      'tipo': 'alerta',
      'titulo': 'Crecida del río',
      'mensaje': 'Subió 1.5 m',
      'publicarEn': Timestamp.fromDate(DateTime(2026, 12, 1)),
      'datos': {
        'nivel': 'Emergencia',
        'categoria': 'Lluvias e inundación',
        'recomendacion': 'No cruces el vado',
        'telefono': '346 123 4567',
      },
    })!;
    expect(a.servicio, Servicio.proteccionCivil);
    expect(a.esAlerta, isTrue);
    expect(a.nivel, 'Emergencia');
    expect(a.recomendacion, 'No cruces el vado');
    expect(a.esPara('Centro'), isTrue);
  });

  test('ley seca: activa hasta su fecha, luego ya no', () {
    final hoy = DateTime.now();
    String f(DateTime d) => d.toIso8601String().substring(0, 10);
    expect(
      LeySeca.desdeMapa({
        'activa': true,
        'hasta': f(hoy),
        'motivo': 'Elecciones',
      }).activa,
      isTrue,
    );
    expect(
      LeySeca.desdeMapa({
        'activa': true,
        'hasta': f(hoy.subtract(const Duration(days: 2))),
      }).activa,
      isFalse,
    );
    expect(LeySeca.desdeMapa(null).activa, isFalse);
    expect(
      LeySeca.desdeMapa({'activa': true, 'motivo': 'Elecciones'}).texto,
      'Ley seca · Elecciones',
    );
  });

  test('un negocio con licencia de alcohol se marca', () {
    final c = Comercio.desdeMapa('b', {
      'nombre': 'Bar',
      'licencia': {'alcohol': true},
    });
    expect(c.vendeAlcohol, isTrue);
    expect(Comercio.desdeMapa('t', {'nombre': 'Tienda'}).vendeAlcohol, isFalse);
  });

  test('encuesta: solo activas con dos opciones o más', () {
    expect(
      Encuesta.desdeMapa('e', {
        'pregunta': '¿Qué calle?',
        'opciones': ['A', 'B'],
        'activa': true,
      }),
      isNotNull,
    );
    expect(
      Encuesta.desdeMapa('e', {
        'pregunta': '¿Qué calle?',
        'opciones': ['A', 'B'],
        'activa': false,
      }),
      isNull,
    );
    expect(
      Encuesta.desdeMapa('e', {
        'pregunta': '¿Qué calle?',
        'opciones': ['A'],
        'activa': true,
      }),
      isNull,
    );
  });

  test('en la demo se vota una sola vez', () async {
    final r = RepositorioDemo(latencia: Duration.zero);
    final e = (await r.encuestas()).first;
    expect(await r.miVotoEncuesta(e.id), isNull);
    await r.votarEncuesta(e.id, 1);
    expect(await r.miVotoEncuesta(e.id), 1);
    expect(() => r.votarEncuesta(e.id, 0), throwsStateError);
  });
}
