import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../tema/tema.dart';

/// Liquid Glass (estilo iOS 26) solo en iPhone. En Android la app se queda
/// con su diseño de siempre, que es el que pide Material.
///
/// Para apagarlo en un build de iOS (por ejemplo, si un iPhone viejo va lento):
///   flutter run --dart-define=SIN_VIDRIO=true
const bool _sinVidrio = bool.fromEnvironment('SIN_VIDRIO');

bool usaVidrio(BuildContext context) =>
    !_sinVidrio && Theme.of(context).platform == TargetPlatform.iOS;

/// Sombra detrás de hojas y ventanas de vidrio. Clara a propósito: con una
/// sombra oscura el vidrio no tiene qué dejar ver y se ve gris.
const barreraVidrio = Color(0x1F0A0D12);

/// Botones redondos de vidrio (avatar, campana): con un tinte gris claro para
/// que no desaparezcan sobre el fondo blanco.
LiquidGlassSettings get ajustesBotonVidrio =>
    ajustesCanto(Colores.fondoTarjeta.withValues(alpha: 0.35));

/// Vidrio con canto: un poco de sombra en el borde, brillo en las puntas y
/// algo de aberración, para que se note sobre el fondo casi blanco.
LiquidGlassSettings ajustesCanto(Color tinte, {double blur = 6}) =>
    LiquidGlassSettings(
      glassColor: tinte,
      blur: blur,
      thickness: 28,
      lightIntensity: 0.9,
      ambientRim: 0.5,
      rimShade: 0.2,
      rimLight: 0.6,
      edgeAbsorption: 0.05,
      chromaticAberration: 0.04,
      shadowElevation: 0.5,
    );

/// Blanco del vidrio: 74 % para que el texto conserve el contraste.
Color get _tinte =>
    Colores.fondoTarjeta.withValues(alpha: Colores.oscuro ? 0.7 : 0.74);

/// Superficie de hoja o ventana en vidrio: Liquid Glass real en iPhone y, en
/// lo demás, desenfoque con blanco translúcido (el mismo respaldo que la barra
/// de pestañas).
class SuperficieVidrio extends StatelessWidget {
  const SuperficieVidrio({super.key, required this.child, this.radio = 28});

  final Widget child;
  final double radio;

  @override
  Widget build(BuildContext context) {
    // Material transparente: los InkWell y campos de adentro lo necesitan
    final contenido = Material(type: MaterialType.transparency, child: child);
    final tinte = _tinte;
    if (usaVidrio(context)) {
      return GlassContainer(
        useOwnLayer: true,
        quality: GlassQuality.premium,
        shape: LiquidRoundedSuperellipse(borderRadius: radio),
        settings: ajustesCanto(tinte, blur: 16),
        child: contenido,
      );
    }
    final borde = BorderRadius.circular(radio);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borde,
        boxShadow: const [
          BoxShadow(
            color: Color(0x240E1116),
            blurRadius: 40,
            offset: Offset(0, 16),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: borde,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: tinte,
              borderRadius: borde,
              border: Border.all(
                color: Colores.fondoTarjeta.withValues(alpha: 0.9),
              ),
            ),
            child: contenido,
          ),
        ),
      ),
    );
  }
}

/// Hoja inferior flotante en vidrio, separada de los bordes como las demás
/// hojas de la app. [manija] dibuja la rayita para arrastrar.
Future<T?> mostrarHojaVidrio<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool manija = true,
  bool isScrollControlled = false,
}) => showModalBottomSheet<T>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: isScrollControlled,
  backgroundColor: Colors.transparent,
  elevation: 0,
  barrierColor: barreraVidrio,
  builder: (context) => SafeArea(
    minimum: const EdgeInsets.all(12),
    child: SuperficieVidrio(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (manija) const ManijaHoja(),
          Flexible(child: builder(context)),
        ],
      ),
    ),
  ),
);

class ManijaHoja extends StatelessWidget {
  const ManijaHoja({super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: 36,
      height: 4,
      margin: const EdgeInsets.only(top: 10, bottom: 14),
      decoration: BoxDecoration(
        color: Colores.manija,
        borderRadius: BorderRadius.circular(2),
      ),
    ),
  );
}

/// Ventana de diálogo en vidrio con la misma forma que AlertDialog
/// (título, contenido y botones).
class DialogoVidrio extends StatelessWidget {
  const DialogoVidrio({
    super.key,
    required this.title,
    required this.content,
    this.actions = const [],
  });

  final Widget title;
  final Widget content;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Colors.transparent,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    insetPadding: const EdgeInsets.symmetric(horizontal: 32),
    child: SuperficieVidrio(
      radio: 26,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: DefaultTextStyle(style: Tipografia.titulo, child: title),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: DefaultTextStyle(
                style: Tipografia.leyenda,
                child: content,
              ),
            ),
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 14),
              Wrap(alignment: WrapAlignment.end, spacing: 4, children: actions),
            ],
          ],
        ),
      ),
    ),
  );
}
