import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../tema/colores.dart';

/// Movimiento al estilo Revolut:
///
/// - [Presionable]: lo que se toca se hunde con resorte y recuerda dónde
///   está en pantalla.
/// - [TransicionRevolut]: la pantalla nueva crece desde la tarjeta que se
///   tocó y al regresar se encoge de vuelta en ella. Si no hubo tarjeta,
///   entra como en iOS.
/// - [Aparecer]: entrada escalonada del contenido.
/// - [mostrarDesde]: una tarjeta flotante que nace del botón que la abre.
///
/// Con «Reducir movimiento» del sistema todo se vuelve instantáneo.

/// Curva con un ligero rebote, como los resortes de iOS.
const curvaResorte = Cubic(0.32, 1.18, 0.5, 1);
const _curvaSalida = Cubic(0.4, 0, 0.2, 1);

bool _sinMovimiento(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

// ─── Origen del toque ──────────────────────────────────────────────────

/// Rectángulo (en pantalla) de lo último que se tocó. Lo usa la transición
/// para crecer desde ahí.
class OrigenToque {
  OrigenToque._();

  static Rect? _rect;
  static double _radio = 24;
  static DateTime _cuando = DateTime(0);
  static Duration? _evento;

  /// Lo llama cada [Presionable] al recibir el dedo. Como el evento llega a
  /// todos los anidados (del más interno al más externo), se queda el
  /// primero: la tarjeta más chica que se tocó.
  static void registrar(
    BuildContext context,
    PointerDownEvent e,
    double radio,
  ) {
    if (_evento == e.timeStamp) return;
    final caja = context.findRenderObject();
    if (caja is! RenderBox || !caja.hasSize) return;
    _evento = e.timeStamp;
    _rect = caja.localToGlobal(Offset.zero) & caja.size;
    _radio = radio;
    _cuando = DateTime.now();
  }

  /// Consume el origen si el toque fue hace muy poco (si no, la navegación
  /// no vino de una tarjeta).
  static (Rect, double)? tomar() {
    final r = _rect;
    _rect = null;
    if (r == null) return null;
    if (DateTime.now().difference(_cuando) >
        const Duration(milliseconds: 900)) {
      return null;
    }
    return (r, _radio);
  }
}

// ─── Presionable ────────────────────────────────────────────────────────

/// Se hunde al tocarlo y regresa con un resorte. Además registra su lugar
/// para que la pantalla que abra crezca desde aquí.
class Presionable extends StatefulWidget {
  const Presionable({
    super.key,
    required this.child,
    this.alTocar,
    this.escala = 0.97,
    this.radio = 24,
  });

  final Widget child;

  /// Si es null, solo anima y registra el origen (los toques los maneja un
  /// hijo, como un botón dentro de la tarjeta).
  final VoidCallback? alTocar;
  final double escala;

  /// Radio de las esquinas, para que la transición arranque con la forma
  /// de la tarjeta.
  final double radio;

  @override
  State<Presionable> createState() => _PresionableState();
}

class _PresionableState extends State<Presionable>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController.unbounded(
    vsync: this,
    value: 1,
  );

  static const _resorte = SpringDescription(
    mass: 1,
    stiffness: 420,
    damping: 22,
  );

  void _ir(double destino) {
    if (_sinMovimiento(context)) {
      _c.value = destino;
      return;
    }
    _c.animateWith(SpringSimulation(_resorte, _c.value, destino, _c.velocity));
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget hijo = AnimatedBuilder(
      animation: _c,
      builder: (_, h) => Transform.scale(scale: _c.value, child: h),
      child: widget.child,
    );
    if (widget.alTocar != null) {
      hijo = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          widget.alTocar!();
        },
        child: hijo,
      );
    }
    return Listener(
      onPointerDown: (e) {
        OrigenToque.registrar(context, e, widget.radio);
        _ir(widget.escala);
      },
      onPointerUp: (_) => _ir(1),
      onPointerCancel: (_) => _ir(1),
      child: hijo,
    );
  }
}

// ─── Transición entre pantallas ─────────────────────────────────────────

/// Pantallas que crecen desde la tarjeta tocada. Se registra en el tema
/// (`pageTransitionsTheme`), así aplica a todas las rutas sin tocar cada
/// `Navigator.push`.
class TransicionRevolut extends PageTransitionsBuilder {
  const TransicionRevolut({required this.respaldo});

  /// La transición cuando no hubo tarjeta de origen.
  final PageTransitionsBuilder respaldo;

  static final _origenes = Expando<(Rect, double)>();
  static final _revisada = Expando<bool>();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // El origen se toma una sola vez, la primera vez que se arma la ruta
    if (_revisada[route] != true) {
      _revisada[route] = true;
      final o = route.isFirst || route.fullscreenDialog
          ? null
          : OrigenToque.tomar();
      if (o != null) _origenes[route] = o;
    }
    final origen = _origenes[route];

    // La pantalla de abajo se aleja un poco mientras la nueva la cubre
    final hundida = _Hundir(animacion: secondaryAnimation, child: child);

    if (origen == null || _sinMovimiento(context)) {
      return respaldo.buildTransitions(
        route,
        context,
        animation,
        secondaryAnimation,
        hundida,
      );
    }
    return _Expandir(
      origen: origen.$1,
      radioInicial: origen.$2,
      animacion: animation,
      child: hundida,
    );
  }
}

class _Hundir extends StatelessWidget {
  const _Hundir({required this.animacion, required this.child});

  final Animation<double> animacion;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: animacion,
    child: child,
    builder: (_, h) {
      final t = Curves.easeOut.transform(animacion.value);
      if (t == 0) return h!;
      return Transform.scale(
        scale: 1 - 0.06 * t,
        child: ColorFiltered(
          colorFilter: ColorFilter.mode(
            Colors.black.withValues(alpha: 0.18 * t),
            BlendMode.srcATop,
          ),
          child: h,
        ),
      );
    },
  );
}

class _Expandir extends StatelessWidget {
  const _Expandir({
    required this.origen,
    required this.radioInicial,
    required this.animacion,
    required this.child,
  });

  final Rect origen;
  final double radioInicial;
  final Animation<double> animacion;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final pantalla = Offset.zero & MediaQuery.sizeOf(context);
    final curva = CurvedAnimation(
      parent: animacion,
      curve: curvaResorte,
      reverseCurve: _curvaSalida,
    );
    // El contenido aparece cuando la caja ya creció un poco
    final opacidad = CurvedAnimation(
      parent: animacion,
      curve: const Interval(0.05, 0.4, curve: Curves.easeOut),
      reverseCurve: const Interval(0.25, 0.8, curve: Curves.easeIn),
    );

    return _BordeParaRegresar(
      child: AnimatedBuilder(
        animation: animacion,
        child: child,
        builder: (context, h) {
          final t = curva.value;
          final rect = Rect.lerp(origen, pantalla, t)!;
          final radio = lerpDouble(radioInicial, 0, t.clamp(0, 1));
          // El contenido se dibuja a tamaño completo y se recorta por la
          // caja; escalado para que «quepa» mientras crece
          final escala = (rect.width / pantalla.width).clamp(0.0, 1.2);
          return Stack(
            children: [
              Positioned.fromRect(
                rect: rect,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(math.max(radio, 0)),
                  child: ColoredBox(
                    color: Colores.fondoPantalla,
                    child: OverflowBox(
                      alignment: Alignment.topCenter,
                      minWidth: pantalla.width,
                      maxWidth: pantalla.width,
                      minHeight: pantalla.height,
                      maxHeight: pantalla.height,
                      child: Transform.scale(
                        scale: escala,
                        alignment: Alignment.topCenter,
                        child: Opacity(
                          opacity: opacidad.value.clamp(0.0, 1.0),
                          child: h,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

double lerpDouble(double a, double b, double t) => a + (b - a) * t;

/// Deslizar desde el borde izquierdo regresa (la pantalla se encoge de
/// vuelta en su tarjeta), como el gesto de iOS.
class _BordeParaRegresar extends StatefulWidget {
  const _BordeParaRegresar({required this.child});
  final Widget child;

  @override
  State<_BordeParaRegresar> createState() => _BordeParaRegresarState();
}

class _BordeParaRegresarState extends State<_BordeParaRegresar> {
  double _dx = 0;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      widget.child,
      Positioned(
        left: 0,
        top: 0,
        bottom: 0,
        width: 22,
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          dragStartBehavior: DragStartBehavior.down,
          onHorizontalDragStart: (_) => _dx = 0,
          onHorizontalDragUpdate: (d) => _dx += d.delta.dx,
          onHorizontalDragEnd: (d) {
            if (_dx > 70 || (d.primaryVelocity ?? 0) > 450) {
              HapticFeedback.lightImpact();
              Navigator.of(context).maybePop();
            }
          },
        ),
      ),
    ],
  );
}

// ─── Piezas que viajan ──────────────────────────────────────────────────

/// Una pieza (ícono, título, iniciales) que está en la tarjeta y también en
/// la pantalla que abre: viaja de un lugar al otro en vez de desaparecer.
/// [viaje] es lo que se ve durante el vuelo, por omisión la propia pieza.
class Viajero extends StatelessWidget {
  const Viajero(this.etiqueta, {super.key, required this.child, this.viaje});

  final String etiqueta;
  final Widget child;
  final Widget? viaje;

  @override
  Widget build(BuildContext context) {
    if (_sinMovimiento(context)) return child;
    return Hero(
      tag: etiqueta,
      flightShuttleBuilder: (_, _, _, _, destino) {
        final pieza = destino.widget as Hero;
        return Material(
          type: MaterialType.transparency,
          child: FittedBox(
            fit: BoxFit.contain,
            alignment: Alignment.centerLeft,
            child: viaje ?? pieza.child,
          ),
        );
      },
      child: child,
    );
  }
}

// ─── Entrada escalonada ────────────────────────────────────────────────

/// El contenido sube y aparece; con [indice] se escalona (50 ms cada uno).
class Aparecer extends StatefulWidget {
  const Aparecer({super.key, required this.child, this.indice = 0});

  final Widget child;
  final int indice;

  @override
  State<Aparecer> createState() => _AparecerState();
}

class _AparecerState extends State<Aparecer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(milliseconds: 40 + 50 * widget.indice), () {
      if (mounted) _c.forward();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_sinMovimiento(context)) _c.value = 1;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    child: widget.child,
    builder: (_, h) {
      final t = curvaResorte.transform(_c.value);
      return Opacity(
        opacity: Curves.easeOut.transform(_c.value),
        child: Transform.translate(offset: Offset(0, 18 * (1 - t)), child: h),
      );
    },
  );
}

/// Envuelve cada hijo en [Aparecer] con su turno.
List<Widget> escalonar(List<Widget> hijos) => [
  for (var i = 0; i < hijos.length; i++)
    hijos[i] is SizedBox ? hijos[i] : Aparecer(indice: i, child: hijos[i]),
];

// ─── Tarjeta que nace de un botón ───────────────────────────────────────

/// Abre [contenido] en una tarjeta flotante que crece desde el botón
/// tocado ([desde]); el ícono del botón gira hasta volverse una X. Al
/// cerrar, la tarjeta se encoge de regreso en el botón.
Future<void> mostrarDesde(
  BuildContext desde, {
  required IconData icono,
  required WidgetBuilder contenido,

  /// Alto aproximado del contenido: si el botón está muy abajo, la tarjeta
  /// sube lo necesario para caber en pantalla.
  double alto = 0,
}) {
  final caja = desde.findRenderObject() as RenderBox;
  final origen = caja.localToGlobal(Offset.zero) & caja.size;
  HapticFeedback.selectionClick();
  return Navigator.of(desde).push(
    _RutaDesdeBoton(
      origen: origen,
      icono: icono,
      contenido: contenido,
      alto: alto,
    ),
  );
}

class _RutaDesdeBoton extends PopupRoute<void> {
  _RutaDesdeBoton({
    required this.origen,
    required this.icono,
    required this.contenido,
    required this.alto,
  });

  final double alto;
  final Rect origen;
  final IconData icono;
  final WidgetBuilder contenido;

  @override
  Color? get barrierColor => const Color(0x590A0D12);

  @override
  bool get barrierDismissible => true;

  @override
  String? get barrierLabel => 'Cerrar';

  @override
  Duration get transitionDuration => const Duration(milliseconds: 520);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 340);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final sinMov = _sinMovimiento(context);
    final curva = CurvedAnimation(
      parent: animation,
      curve: curvaResorte,
      reverseCurve: _curvaSalida,
    );
    final aparece = CurvedAnimation(
      parent: animation,
      curve: const Interval(0.25, 0.7, curve: Curves.easeOut),
      reverseCurve: const Interval(0, 0.5, curve: Curves.easeIn),
    );

    return LayoutBuilder(
      builder: (context, limites) {
        // La tarjeta crece desde el botón y termina alineada a su borde
        // derecho, pero siempre dentro de la pantalla
        final anchoFinal = math.min(limites.maxWidth - 32, 360.0);
        final izqFinal = (origen.right - anchoFinal)
            .clamp(16.0, math.max(16.0, limites.maxWidth - 16 - anchoFinal))
            .toDouble();
        final arribaFinal = math.min(
          origen.top,
          math.max(
            16.0,
            limites.maxHeight -
                alto -
                MediaQuery.paddingOf(context).bottom -
                16,
          ),
        );
        return AnimatedBuilder(
          animation: animation,
          builder: (context, _) {
            final t = sinMov ? animation.value : curva.value;
            final w = math.max(lerpDouble(origen.width, anchoFinal, t), 1.0);
            final izq = lerpDouble(origen.left, izqFinal, t);
            final lado = math.min(origen.shortestSide, 44.0);
            final r = lerpDouble(origen.width / 2, 26, t.clamp(0.0, 1.0));
            return Stack(
              children: [
                Positioned(
                  top: lerpDouble(origen.top, arribaFinal, t),
                  left: izq,
                  width: w,
                  child: Material(
                    color: Colores.fondoTarjeta,
                    elevation: 14 * t.clamp(0.0, 1.0),
                    shadowColor: Colors.black.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(r),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      children: [
                        SizedBox(height: origen.height),
                        // Contenido: aparece cuando la tarjeta ya creció
                        ClipRect(
                          child: Align(
                            alignment: Alignment.topRight,
                            heightFactor: (sinMov ? 1.0 : t).clamp(0.0, 1.0),
                            child: Opacity(
                              opacity: aparece.value.clamp(0.0, 1.0),
                              child: SizedBox(
                                width: anchoFinal,
                                child: SingleChildScrollView(
                                  physics: const NeverScrollableScrollPhysics(),
                                  child: contenido(context),
                                ),
                              ),
                            ),
                          ),
                        ),
                        // Ícono → X, en la esquina del botón (44 pt como máximo)
                        Positioned(
                          top: 0,
                          left: (origen.right - lado - izq).clamp(
                            0.0,
                            math.max(0.0, w - lado),
                          ),
                          width: lado,
                          height: lado,
                          child: _IconoAX(
                            icono: icono,
                            t: animation.value,
                            alCerrar: () => Navigator.of(context).pop(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _IconoAX extends StatelessWidget {
  const _IconoAX({
    required this.icono,
    required this.t,
    required this.alCerrar,
  });

  final IconData icono;
  final double t;
  final VoidCallback alCerrar;

  @override
  Widget build(BuildContext context) {
    final giro = curvaResorte.transform(t.clamp(0, 1));
    return Semantics(
      button: true,
      label: 'Cerrar',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: alCerrar,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Opacity(
              opacity: (1 - t * 2).clamp(0.0, 1.0),
              child: Transform.rotate(
                angle: giro * math.pi / 2,
                child: Icon(icono, size: 20, color: Colores.textoPrimario),
              ),
            ),
            Opacity(
              opacity: ((t - 0.3) / 0.7).clamp(0.0, 1.0),
              child: Transform.rotate(
                angle: (1 - giro) * -math.pi / 2,
                child: Icon(
                  Icons.close_rounded,
                  size: 21,
                  color: Colores.textoPrimario,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
