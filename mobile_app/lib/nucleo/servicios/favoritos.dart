import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Qué se puede guardar como favorito. [clave] es donde vive en el teléfono.
enum TipoFavorito {
  negocio('negociosFavoritos'),
  escuela('escuelasSeguidas'),
  evento('agendaFeria');

  const TipoFavorito(this.clave);
  final String clave;
}

/// Lo que el vecino guardó. Una sola lista para toda la app: el corazón de un
/// negocio, la escuela que sigue y su agenda de la feria se leen y se quitan
/// también desde Mi perfil → Mis favoritos.
class Favoritos extends ChangeNotifier {
  Favoritos._();
  static final instancia = Favoritos._();

  final _ids = {for (final t in TipoFavorito.values) t: <String>{}};

  Set<String> de(TipoFavorito t) => Set.unmodifiable(_ids[t]!);
  bool tiene(TipoFavorito t, String id) => _ids[t]!.contains(id);

  Future<void> cargar() async {
    final prefs = await SharedPreferences.getInstance();
    var cambio = false;
    for (final t in TipoFavorito.values) {
      final leidos = {...prefs.getStringList(t.clave) ?? const <String>[]};
      if (setEquals(leidos, _ids[t])) continue;
      _ids[t] = leidos;
      cambio = true;
    }
    if (cambio) notifyListeners();
  }

  /// Lo que se sigue de entrada, solo si el vecino nunca ha elegido.
  Future<void> sugerir(TipoFavorito t, Iterable<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.containsKey(t.clave) || ids.isEmpty) return;
    _ids[t] = {...ids};
    await prefs.setStringList(t.clave, _ids[t]!.toList());
    notifyListeners();
  }

  Future<void> poner(TipoFavorito t, String id, bool favorito) async {
    final cambio = favorito ? _ids[t]!.add(id) : _ids[t]!.remove(id);
    if (!cambio) return;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(t.clave, _ids[t]!.toList());
  }

  /// Al cerrar sesión: el siguiente vecino empieza sin nada.
  void olvidar() {
    for (final s in _ids.values) {
      s.clear();
    }
    notifyListeners();
  }
}
