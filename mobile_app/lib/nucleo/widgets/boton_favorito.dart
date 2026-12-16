import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../animacion/movimiento.dart';
import '../servicios/favoritos.dart';
import '../servicios/hapticos.dart';
import '../tema/tema.dart';

/// Corazón que guarda o quita un favorito.
class BotonFavorito extends StatefulWidget {
  const BotonFavorito(this.tipo, this.id, {super.key, this.alQuitar});

  final TipoFavorito tipo;
  final String id;

  /// Después de quitarlo (por ejemplo, para ofrecer deshacer).
  final VoidCallback? alQuitar;

  @override
  State<BotonFavorito> createState() => _BotonFavoritoState();
}

class _BotonFavoritoState extends State<BotonFavorito> {
  final _favoritos = Favoritos.instancia;

  @override
  void initState() {
    super.initState();
    _favoritos.cargar();
  }

  void _alternar(bool activo) {
    Hapticos.ligero();
    _favoritos.poner(widget.tipo, widget.id, !activo);
    if (activo) widget.alQuitar?.call();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _favoritos,
    builder: (context, _) {
      final activo = _favoritos.tiene(widget.tipo, widget.id);
      return Semantics(
        button: true,
        toggled: activo,
        label: 'Favorito',
        child: Presionable(
          escala: 0.8,
          radio: 22,
          alTocar: () => _alternar(activo),
          child: Container(
            width: 44,
            height: 44,
            color: Colors.transparent,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 320),
              switchInCurve: curvaResorte,
              transitionBuilder: (hijo, a) =>
                  ScaleTransition(scale: a, child: hijo),
              child: Icon(
                activo ? Icons.favorite_rounded : LucideIcons.heart,
                key: ValueKey(activo),
                size: 20,
                color: activo ? Colores.marcaRojo : Colores.textoSecundario,
              ),
            ),
          ),
        ),
      );
    },
  );
}
