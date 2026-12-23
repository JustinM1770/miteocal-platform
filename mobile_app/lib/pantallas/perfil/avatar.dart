import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../nucleo/animacion/movimiento.dart';
import '../../nucleo/tema/tema.dart';
import '../../nucleo/widgets/vidrio.dart';

/// Iniciales del vecino en un círculo. En Inicio es el botón del perfil:
/// la pantalla crece desde aquí.
class Avatar extends StatelessWidget {
  const Avatar(this.iniciales, {super.key, this.tam = 44, this.alTocar});

  final String iniciales;
  final double tam;
  final VoidCallback? alTocar;

  @override
  Widget build(BuildContext context) => Viajero(
    'avatar',
    // En vuelo va el círculo liso: el vidrio no se lleva con la escala
    viaje: _circulo(88),
    child: _pieza(context),
  );

  Widget _contenido(double tam) => iniciales.isEmpty
      ? Icon(LucideIcons.user, size: tam * 0.45, color: Colores.textoPrimario)
      : Text(
          iniciales,
          textScaler: TextScaler.noScaling,
          style: Tipografia.subtitulo.copyWith(fontSize: tam * 0.34, height: 1),
        );

  Widget _circulo(double tam) => Container(
    width: tam,
    height: tam,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      // Gris claro: sobre el fondo blanco un círculo blanco no se ve
      color: Colores.fondoSutil,
      shape: BoxShape.circle,
    ),
    child: _contenido(tam),
  );

  Widget _pieza(BuildContext context) {
    final toca = alTocar;
    if (toca != null && usaVidrio(context)) {
      return Presionable(
        escala: 1,
        radio: tam / 2,
        child: GlassIconButton(
          icon: _contenido(tam),
          onPressed: toca,
          size: tam,
          useOwnLayer: true,
          settings: ajustesBotonVidrio,
          semanticLabel: 'Mi perfil',
        ),
      );
    }
    final circulo = _circulo(tam);
    if (toca == null) return ExcludeSemantics(child: circulo);
    return Semantics(
      button: true,
      label: 'Mi perfil',
      excludeSemantics: true,
      onTap: toca,
      child: Presionable(
        alTocar: toca,
        escala: 0.9,
        radio: tam / 2,
        child: circulo,
      ),
    );
  }
}
