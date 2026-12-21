import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Continúa el splash nativo (fondo #0E1116 con el logo al centro): el logo
/// respira, se acerca a la cámara y se desvanece mientras la app aparece
/// detrás, ligeramente más grande, y se asienta en su lugar.
///
/// Con «Reducir movimiento» del sistema no se anima: la app sale directo.
class ArranqueAnimado extends StatefulWidget {
  const ArranqueAnimado({super.key, required this.child, this.activo = true});

  final Widget child;
  final bool activo;

  static const fondo = Color(0xFF0E1116);
  static const duracion = Duration(milliseconds: 1500);

  @override
  State<ArranqueAnimado> createState() => _ArranqueAnimadoState();
}

class _ArranqueAnimadoState extends State<ArranqueAnimado>
    with SingleTickerProviderStateMixin {
  // Sin arranque no se crea: así tampoco hay nada que liberar
  late final AnimationController _c;
  late bool _visible = widget.activo;

  // Tramos de la animación (0 a 1)
  static const _respira = Interval(0, 0.34, curve: Curves.easeInOutCubic);
  static const _acerca = Interval(0.34, 0.86, curve: Cubic(0.7, 0, 0.84, 0));
  static const _desvanece = Interval(0.5, 0.86, curve: Curves.easeIn);
  static const _asienta = Interval(0.5, 1, curve: Cubic(0.16, 1, 0.3, 1));

  @override
  void initState() {
    super.initState();
    if (!_visible) return;
    _c = AnimationController(vsync: this, duration: ArranqueAnimado.duracion);
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) {
        setState(() => _visible = false);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_visible || _c.isAnimating || _c.isCompleted) return;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _visible = false;
      return;
    }
    // Un respiro para que el primer cuadro coincida con el splash nativo
    Future.delayed(const Duration(milliseconds: 120), () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    if (widget.activo) _c.dispose();
    super.dispose();
  }

  /// Mismo tamaño con que el sistema dibuja el splash nativo.
  double get _tamLogo =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android ? 288 : 256;

  @override
  Widget build(BuildContext context) {
    if (!_visible) return widget.child;
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, app) {
        final t = _c.value;
        final respira = _respira.transform(t);
        final acerca = _acerca.transform(t);
        final desvanece = _desvanece.transform(t);
        final asienta = _asienta.transform(t);
        // Se encoge un poco (toma aire) y luego vuela hacia la cámara
        final escalaLogo = (1 - 0.1 * respira) * (1 + 5 * acerca);
        return Stack(
          fit: StackFit.expand,
          children: [
            Opacity(
              opacity: asienta.clamp(0, 1),
              child: Transform.scale(scale: 1.06 - 0.06 * asienta, child: app),
            ),
            IgnorePointer(
              child: ColoredBox(
                color: ArranqueAnimado.fondo.withValues(alpha: 1 - desvanece),
                child: Center(
                  child: Opacity(
                    opacity: (1 - desvanece * 1.4).clamp(0, 1),
                    child: Transform.scale(
                      scale: escalaLogo,
                      child: Image.asset(
                        'assets/imagenes/nodex-marca.png',
                        width: _tamLogo,
                        height: _tamLogo,
                        semanticLabel: 'Nodex',
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
