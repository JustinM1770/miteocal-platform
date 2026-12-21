import 'package:flutter/material.dart';

import '../tema/tema.dart';

/// Logo del municipio (el que se ve en el splash y en la bienvenida).
///
/// Por ahora es un recurso de la app; cuando cada municipio suba el suyo
/// saldrá de su configuración (Municipio.escudo) sin tocar estas pantallas.
class LogoMunicipio extends StatelessWidget {
  const LogoMunicipio({super.key, this.tam = 104});

  final double tam;

  static const recurso = 'assets/imagenes/municipio-logo.png';

  @override
  Widget build(BuildContext context) => Image.asset(
    recurso,
    width: tam,
    height: tam,
    fit: BoxFit.contain,
    semanticLabel: 'Logo del municipio',
  );
}

/// Dónde aterriza el logo del splash. La bienvenida registra aquí el
/// rectángulo (en pantalla) de su logo; mientras el logo va volando, ella
/// esconde el suyo para que no se vean dos.
class DestinoLogo {
  DestinoLogo._();

  static final rect = ValueNotifier<Rect?>(null);
  static final enVuelo = ValueNotifier<bool>(false);
}

/// Continúa el splash nativo (fondo #0E1116 con el logo del municipio al
/// centro):
///
/// 1. El logo respira una vez y aparecen el nombre y «con Nodex».
/// 2. Si hay bienvenida, el logo vuela hasta su lugar en ella mientras el
///    fondo oscuro se aclara. Si el vecino ya entró, el logo se acerca a la
///    cámara y se desvanece sobre el Inicio.
///
/// Con «Reducir movimiento» del sistema no se anima: la app sale directo.
class ArranqueAnimado extends StatefulWidget {
  const ArranqueAnimado({
    super.key,
    required this.child,
    this.activo = true,
    this.nombre = '',
  });

  final Widget child;
  final bool activo;

  /// Nombre del municipio, bajo el logo.
  final String nombre;

  static const fondo = Color(0xFF0E1116);
  static const duracion = Duration(milliseconds: 1700);

  /// Mismo tamaño con que el sistema dibuja el logo en el splash nativo
  /// (ver flutter_native_splash.yaml).
  static const tamLogo = 112.0;

  @override
  State<ArranqueAnimado> createState() => _ArranqueAnimadoState();
}

class _ArranqueAnimadoState extends State<ArranqueAnimado>
    with SingleTickerProviderStateMixin {
  // Sin arranque no se crea: así tampoco hay nada que liberar
  late final AnimationController _c;
  late bool _visible = widget.activo;
  bool _programado = false;

  // Tramos (0 a 1)
  static const _respira = Interval(0, 0.3, curve: Curves.easeInOutCubic);
  static const _textos = Interval(0.04, 0.24, curve: Curves.easeOut);
  static const _vuela = Interval(0.36, 0.86, curve: Cubic(0.65, 0, 0.2, 1));
  static const _aclara = Interval(0.4, 0.88, curve: Curves.easeInOut);
  static const _acerca = Interval(0.36, 0.86, curve: Cubic(0.7, 0, 0.84, 0));
  static const _asienta = Interval(0.5, 1, curve: Cubic(0.16, 1, 0.3, 1));

  @override
  void initState() {
    super.initState();
    if (!_visible) return;
    DestinoLogo.enVuelo.value = true;
    _c = AnimationController(vsync: this, duration: ArranqueAnimado.duracion)
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed && mounted) _terminar();
      });
  }

  void _terminar() {
    DestinoLogo.enVuelo.value = false;
    setState(() => _visible = false);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_visible || _programado) return;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      DestinoLogo.enVuelo.value = false;
      _visible = false;
      return;
    }
    _programado = true;
    // Un respiro para que la bienvenida se acomode y diga dónde aterrizar
    Future.delayed(const Duration(milliseconds: 120), () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    if (widget.activo) {
      _c.dispose();
      DestinoLogo.enVuelo.value = false;
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible) return widget.child;
    final pantalla = MediaQuery.sizeOf(context);
    const tam = ArranqueAnimado.tamLogo;
    final inicio = Rect.fromCenter(
      center: pantalla.center(Offset.zero),
      width: tam,
      height: tam,
    );
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, app) {
        final t = _c.value;
        final destino = DestinoLogo.rect.value;
        final respira = _respira.transform(t);
        final textos = _textos.transform(t);
        final aclara = _aclara.transform(t);
        final asienta = _asienta.transform(t);
        // Toma aire: se encoge un poco y regresa
        final aire = 1 - 0.08 * (respira < 0.5 ? respira * 2 : 2 - respira * 2);

        final Rect logo;
        final double opacidadLogo;
        if (destino != null) {
          final v = _vuela.transform(t);
          logo = Rect.lerp(inicio, destino, v)!;
          opacidadLogo = 1;
        } else {
          final a = _acerca.transform(t);
          logo = Rect.fromCenter(
            center: inicio.center,
            width: tam * (1 + 4 * a),
            height: tam * (1 + 4 * a),
          );
          opacidadLogo = (1 - aclara * 1.4).clamp(0, 1);
        }
        // Los textos del splash se van antes de que el logo despegue
        final salenTextos = (1 - _vuela.transform(t) * 3).clamp(0.0, 1.0);

        return Stack(
          fit: StackFit.expand,
          children: [
            Opacity(
              opacity: asienta.clamp(0, 1),
              child: Transform.translate(
                // Si el logo aterriza en la bienvenida, ella no se mueve
                offset: Offset(0, destino != null ? 0 : 12 * (1 - asienta)),
                child: app,
              ),
            ),
            IgnorePointer(
              // Va encima del Navigator: sin esto los textos salen subrayados
              child: Material(
                type: MaterialType.transparency,
                child: ColoredBox(
                  color: ArranqueAnimado.fondo.withValues(alpha: 1 - aclara),
                  child: Stack(
                    children: [
                      Positioned.fromRect(
                        rect: logo,
                        child: Opacity(
                          opacity: opacidadLogo,
                          child: Transform.scale(
                            scale: aire,
                            child: Image.asset(
                              LogoMunicipio.recurso,
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                      ),
                      if (widget.nombre.isNotEmpty)
                        Positioned(
                          left: 0,
                          right: 0,
                          top: inicio.bottom + 18,
                          child: Opacity(
                            opacity: textos * salenTextos,
                            child: Transform.translate(
                              offset: Offset(0, 8 * (1 - textos)),
                              child: Text(
                                widget.nombre,
                                textAlign: TextAlign.center,
                                style: Tipografia.titulo.copyWith(
                                  color: Colores.textoInverso,
                                ),
                              ),
                            ),
                          ),
                        ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: MediaQuery.paddingOf(context).bottom + 28,
                        child: Opacity(
                          opacity: textos * salenTextos,
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: 'con ',
                                  style: Tipografia.micro.copyWith(
                                    color: Colores.textoInverso.withValues(
                                      alpha: 0.6,
                                    ),
                                  ),
                                ),
                                TextSpan(
                                  text: 'Nodex',
                                  style: Tipografia.subtitulo.copyWith(
                                    color: Colores.textoInverso,
                                  ),
                                ),
                              ],
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ],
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
