import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:miteocal/datos/modelos/contenido.dart';

void main() {
  Cierre de(String id, String fin, List<GeoPoint> geo) =>
      Cierre.desdeMapa(id, {'tipo': 'Cierre total', 'calle': id, 'fin': fin, 'geo': geo});

  test('lee la fecha de fin del panel y la escribe bonita', () {
    final c = de('a', '2027-01-05', const []);
    expect(c.termina, DateTime(2027, 1, 5));
    expect(c.vigencia, 'Hasta el 5 de enero');
  });

  test('el día de «Hasta» todavía cuenta; el siguiente ya no', () {
    final c = de('a', '2027-01-05', const []);
    expect(c.vigenteEn(DateTime(2027, 1, 5, 23)), isTrue);
    expect(c.vigenteEn(DateTime(2027, 1, 6)), isFalse);
    expect(de('b', '', const []).vigenteEn(DateTime(2030)), isTrue);
  });

  test('quita los terminados y ordena del más cercano al más lejano', () {
    const casa = LatLng(21.4271, -102.5764);
    final lejos = de('lejos', '', const [GeoPoint(21.4371, -102.5764)]);
    final cerca = de('cerca', '', const [GeoPoint(21.4281, -102.5764)]);
    final viejo = de('viejo', '2026-01-01', const [GeoPoint(21.4272, -102.5764)]);
    final r = Cierre.vigentesCercanos([lejos, viejo, cerca], casa, hoy: DateTime(2026, 12, 23));
    expect(r.map((c) => c.id), ['cerca', 'lejos']);
    expect(r.first.distanciaM, inInclusiveRange(100, 120));
  });
}
