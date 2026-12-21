import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../../datos/modelos/regalo.dart';

/// Lo que el paisano guarda en su teléfono para «Mándale a tu familia»: a
/// quién le manda y lo que ya mandó. El pago es SIMULADO: no se cobra nada
/// ni se avisa a ningún negocio todavía.
class EnviosFamilia {
  EnviosFamilia._();
  static final instancia = EnviosFamilia._();

  static const _claveFamilia = 'familia_destinatarios';
  static const _claveEnvios = 'familia_envios';

  /// Tiempo que tarda el «cobro» de la demo, para que se sienta real.
  static Duration esperaPago = const Duration(milliseconds: 1200);

  Future<List<Destinatario>> familia() async {
    final prefs = await SharedPreferences.getInstance();
    return [
      for (final x in prefs.getStringList(_claveFamilia) ?? const <String>[])
        Destinatario.desdeMapa(jsonDecode(x) as Map),
    ];
  }

  /// Lo pone primero; si ya estaba (mismo teléfono), lo actualiza.
  Future<void> guardar(Destinatario d) async {
    final prefs = await SharedPreferences.getInstance();
    final otros = (await familia()).where((x) => x.telefono != d.telefono);
    await prefs.setStringList(_claveFamilia, [
      for (final x in [d, ...otros]) jsonEncode(x.aMapa()),
    ]);
  }

  /// Lo más reciente primero. Los regalos que ya no existen se omiten.
  Future<List<Envio>> envios(List<Regalo> catalogo) async {
    final prefs = await SharedPreferences.getInstance();
    final porId = {for (final r in catalogo) r.id: r};
    return [
      for (final x in prefs.getStringList(_claveEnvios) ?? const <String>[])
        ?Envio.desdeMapa(jsonDecode(x) as Map, porId),
    ];
  }

  /// Pago simulado: espera un momento y registra el envío.
  Future<Envio> pagar({
    required Regalo regalo,
    required Destinatario para,
    required String cuando,
    Map<String, String> eleccion = const {},
    String dedicatoria = '',
    Moneda moneda = Moneda.mxn,
  }) async {
    await Future<void>.delayed(esperaPago);
    final envio = Envio(
      id: 'sim-${DateTime.now().millisecondsSinceEpoch}-${Random().nextInt(999)}',
      regalo: regalo,
      para: para,
      cuando: cuando,
      pagadoEn: DateTime.now(),
      eleccion: eleccion,
      dedicatoria: dedicatoria.trim(),
      moneda: moneda,
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_claveEnvios, [
      jsonEncode(envio.aMapa()),
      ...?prefs.getStringList(_claveEnvios),
    ]);
    await guardar(para);
    return envio;
  }
}
