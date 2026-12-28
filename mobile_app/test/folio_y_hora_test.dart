import 'package:flutter_test/flutter_test.dart';
import 'package:miteocal/datos/repositorio.dart';

void main() {
  test('el folio lleva prefijo y 6 caracteres que se dictan sin confusión', () {
    final f = nuevoFolio('TEC');
    expect(f, matches(RegExp(r'^TEC-[2-9A-HJKMNP-Z]{6}$')));
  });

  test('mil folios seguidos no se repiten', () {
    final folios = {for (var i = 0; i < 1000; i++) nuevoFolio('TEC')};
    expect(folios.length, 1000);
  });

  test('el día del municipio no depende de la zona del teléfono', () {
    // 02:00 UTC del martes es todavía lunes en Teocaltiche (UTC−6)
    final martesUtc = DateTime.utc(2026, 12, 29, 2);
    expect(fechaMunicipio(martesUtc).weekday, DateTime.monday);
    expect(fechaMunicipio(DateTime.utc(2026, 12, 29, 7)).weekday,
        DateTime.tuesday);
  });
}
