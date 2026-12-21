import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'modelos/perfil.dart';

/// Quien esta usando la app. Se guarda en el telefono para no pedir el
/// registro cada vez que se abre.
///
/// El uid del perfil se genera en el teléfono; los reportes se firman con el
/// de Firebase Auth (ver RepositorioFirestore).
class Sesion extends ChangeNotifier {
  static const _clave = 'perfil';
  static const _claveMunicipio = 'municipio_id';

  /// Cuentas que ya se registraron en este teléfono (teléfono → perfil).
  /// Sobreviven a «Cerrar sesión» para poder volver a entrar con el número.
  static const _claveCuentas = 'cuentas';

  /// Lo que es del teléfono y no del vecino: no se borra al cerrar sesión.
  static const _delTelefono = {
    'apariencia',
    _claveCuentas,
    'modo_presentacion',
    'permisos_vistos',
  };

  Perfil? _perfil;
  String? _municipioId;
  bool _cargada = false;

  Perfil? get perfil => _perfil;
  String? get municipioId => _municipioId;
  bool get cargada => _cargada;
  bool get registrado => _perfil != null;
  bool get municipioElegido => _municipioId != null;

  Future<void> cargar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _municipioId = prefs.getString(_claveMunicipio);
      final crudo = prefs.getString(_clave);
      if (crudo != null) {
        _perfil = Perfil.desdeMapa(jsonDecode(crudo) as Map<String, dynamic>);
      }
    } catch (_) {
      // Un perfil ilegible no debe dejar la app en blanco: se vuelve a registrar.
      _perfil = null;
    }
    _cargada = true;
    notifyListeners();
  }

  Future<void> guardarMunicipio(String id) async {
    _municipioId = id;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_claveMunicipio, id);
  }

  Future<void> guardar(Perfil perfil) async {
    _perfil = perfil;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_clave, jsonEncode(perfil.aMapa()));
    final cuentas = _leerCuentas(prefs)..[perfil.telefono] = perfil.aMapa();
    await prefs.setString(_claveCuentas, jsonEncode(cuentas));
  }

  /// Perfil que se registró antes con [telefono] en este teléfono.
  Future<Perfil?> buscarCuenta(String telefono) async {
    final prefs = await SharedPreferences.getInstance();
    final mapa = _leerCuentas(prefs)[telefono];
    if (mapa is! Map) return null;
    try {
      return Perfil.desdeMapa(Map<String, dynamic>.from(mapa));
    } catch (_) {
      return null;
    }
  }

  static Map<String, dynamic> _leerCuentas(SharedPreferences prefs) {
    try {
      final crudo = prefs.getString(_claveCuentas);
      if (crudo != null) return jsonDecode(crudo) as Map<String, dynamic>;
    } catch (_) {}
    return {};
  }

  Future<void> cambiarColonia(String coloniaId) async {
    final p = _perfil;
    if (p == null) return;
    await guardar(p.copiarCon(coloniaId: coloniaId));
  }

  Future<void> resetearMunicipio() async {
    _municipioId = null;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_claveMunicipio);
  }

  /// Olvida al vecino en este teléfono: perfil, colonia, pases, votos y
  /// preferencias. Se queda lo que es del teléfono (apariencia, permisos) y
  /// la cuenta, para volver a entrar con el número; con [olvidarCuenta]
  /// (al eliminarla) también se borra esa.
  Future<void> cerrar({bool olvidarCuenta = false}) async {
    final perfil = _perfil;
    final telefono = perfil?.telefono;
    _perfil = null;
    _municipioId = null;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    for (final clave in prefs.getKeys()) {
      if (!_delTelefono.contains(clave)) await prefs.remove(clave);
    }
    if (perfil != null && telefono != null) {
      // Perfiles de antes de que existieran las cuentas: se guardan al salir
      final cuentas = _leerCuentas(prefs);
      olvidarCuenta
          ? cuentas.remove(telefono)
          : cuentas[telefono] = perfil.aMapa();
      await prefs.setString(_claveCuentas, jsonEncode(cuentas));
    }
  }

  static String nuevoUid() {
    final r = Random.secure();
    return List.generate(20, (_) => r.nextInt(36).toRadixString(36)).join();
  }
}
