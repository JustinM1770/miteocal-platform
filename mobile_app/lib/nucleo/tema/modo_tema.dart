import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'colores.dart';
import 'tipografia.dart';

enum Apariencia {
  sistema('Automático', 'Igual que tu teléfono', LucideIcons.smartphone),
  claro('Claro', 'Fondo claro siempre', LucideIcons.sun),
  oscuro('Oscuro', 'Fondo oscuro siempre', LucideIcons.moon);

  const Apariencia(this.etiqueta, this.detalle, this.icono);
  final String etiqueta;
  final String detalle;
  final IconData icono;
}

/// Apariencia elegida por el vecino. Se guarda en el teléfono.
///
/// Los colores neutros de [Colores] dependen de [Colores.oscuro]; al cambiar
/// de modo se marca para reconstruir TODO el árbol (incluidos los widgets
/// `const`), así la pantalla en la que está el vecino cambia en su lugar,
/// sin reiniciar la navegación.
class ModoTema extends ChangeNotifier with WidgetsBindingObserver {
  ModoTema() {
    WidgetsBinding.instance.addObserver(this);
  }

  static const _clave = 'apariencia';

  Apariencia _apariencia = Apariencia.sistema;
  Apariencia get apariencia => _apariencia;

  Future<void> cargar() async {
    final prefs = await SharedPreferences.getInstance();
    final guardada = prefs.getString(_clave);
    _apariencia = Apariencia.values.firstWhere(
      (a) => a.name == guardada,
      orElse: () => Apariencia.sistema,
    );
    _aplicar(reconstruir: false);
  }

  Future<void> elegir(Apariencia a) async {
    if (a == _apariencia) return;
    _apariencia = a;
    _aplicar();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_clave, a.name);
  }

  bool get _sistemaOscuro =>
      WidgetsBinding.instance.platformDispatcher.platformBrightness ==
      Brightness.dark;

  void _aplicar({bool reconstruir = true}) {
    final oscuro = switch (_apariencia) {
      Apariencia.sistema => _sistemaOscuro,
      Apariencia.claro => false,
      Apariencia.oscuro => true,
    };
    final cambio = oscuro != Colores.oscuro;
    Colores.oscuro = oscuro;
    if (!reconstruir) return;
    notifyListeners();
    final raiz = WidgetsBinding.instance.rootElement;
    if (cambio && raiz != null) _marcar(raiz);
  }

  static void _marcar(Element e) {
    e.markNeedsBuild();
    e.visitChildren(_marcar);
  }

  @override
  void didChangePlatformBrightness() {
    if (_apariencia == Apariencia.sistema) _aplicar();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

/// Hoja para elegir la apariencia (Automático, Claro, Oscuro).
Future<void> elegirApariencia(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colores.fondoTarjeta,
    barrierColor: const Color(0x730A0D12),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (_) => const _HojaApariencia(),
  );
}

class _HojaApariencia extends StatelessWidget {
  const _HojaApariencia();

  @override
  Widget build(BuildContext context) {
    final modo = context.watch<ModoTema>();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colores.manija,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text('Apariencia', style: Tipografia.titulo),
            const SizedBox(height: 3),
            Text('Cómo se ve la app', style: Tipografia.micro),
            const SizedBox(height: 14),
            for (final a in Apariencia.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: a == modo.apariencia
                      ? Colores.fondoInverso
                      : Colores.fondoSutil,
                  borderRadius: BorderRadius.circular(18),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => modo.elegir(a),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            a.icono,
                            size: 20,
                            color: a == modo.apariencia
                                ? Colores.textoInverso
                                : Colores.textoPrimario,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  a.etiqueta,
                                  style: Tipografia.cuerpo.copyWith(
                                    color: a == modo.apariencia
                                        ? Colores.textoInverso
                                        : Colores.textoPrimario,
                                  ),
                                ),
                                Text(
                                  a.detalle,
                                  style: Tipografia.micro.copyWith(
                                    color: a == modo.apariencia
                                        ? Colores.textoInverso.withValues(
                                            alpha: 0.7,
                                          )
                                        : Colores.textoSecundario,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (a == modo.apariencia)
                            const Icon(
                              LucideIcons.check,
                              size: 18,
                              color: Colores.textoInverso,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
