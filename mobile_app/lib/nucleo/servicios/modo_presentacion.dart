import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Modo presentación: la app usa los datos de ejemplo aunque esté conectada
/// a Firebase, para enseñarla en una junta sin depender de lo que haya
/// publicado el municipio ese día ni de la señal.
///
/// Está escondido: se prende tocando 7 veces la versión en «Acerca de» y,
/// mientras está prendido, aparece en Mi perfil para apagarlo.
class ModoPresentacion extends ChangeNotifier {
  static const _clave = 'modo_presentacion';

  bool _activo = false;
  bool get activo => _activo;

  Future<void> cargar() async {
    final prefs = await SharedPreferences.getInstance();
    _activo = prefs.getBool(_clave) ?? false;
  }

  Future<void> cambiar(bool activo) async {
    if (activo == _activo) return;
    _activo = activo;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_clave, activo);
  }
}
