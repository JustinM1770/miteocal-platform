import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../datos/modelos/colonia.dart';
import '../../datos/modelos/perfil.dart';
import '../../datos/repositorio.dart';
import '../../datos/sesion.dart';
import '../../nucleo/servicios/hapticos.dart';
import '../../nucleo/tema/tema.dart';

/// E10 · «Listo, Ana»: cierre del registro.
///
/// 1. Se dibuja la palomita (con vibración al cerrar el trazo).
/// 2. Aparece el saludo y la colonia.
/// 3. Desde abajo se asoma la tarjeta de Inicio y crece hasta llenar la
///    pantalla con el fondo de Inicio; ahí se guarda la sesión y la app
///    cambia a la concha principal sin que se note el corte.
class ListoPagina extends StatefulWidget {
  const ListoPagina({super.key, required this.perfil});

  final Perfil perfil;

  static const duracion = Duration(milliseconds: 2600);

  @override
  State<ListoPagina> createState() => _ListoPaginaState();
}

class _ListoPaginaState extends State<ListoPagina>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: ListoPagina.duracion,
  );
  late final Future<List<Colonia>> _colonias = context
      .read<Repositorio>()
      .colonias()
      .catchError((_) => <Colonia>[]);
  bool _vibro = false;
  bool _guardado = false;

  static const _trazo = Interval(0.04, 0.3, curve: Curves.easeInOutCubic);
  static const _textos = Interval(0.24, 0.44, curve: Cubic(0.16, 1, 0.3, 1));
  static const _asoma = Interval(0.42, 0.62, curve: Cubic(0.16, 1, 0.3, 1));
  static const _crece = Interval(0.7, 1, curve: Cubic(0.7, 0, 0.2, 1));

  @override
  void initState() {
    super.initState();
    _c
      ..addListener(() {
        if (!_vibro && _c.value >= _trazo.end) {
          _vibro = true;
          Hapticos.exito();
        }
      })
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) _entrar();
      });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c.isAnimating || _c.isCompleted) return;
    final quieto = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (quieto) {
      // Sin animación: un momento para leer y entra
      _c.value = _asoma.end;
      Future<void>.delayed(const Duration(milliseconds: 900), _entrar);
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _entrar() async {
    if (_guardado || !mounted) return;
    _guardado = true;
    await context.read<Sesion>().guardar(widget.perfil);
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final nombre = widget.perfil.nombre.split(' ').first;
    final pantalla = MediaQuery.sizeOf(context);
    final abajo = MediaQuery.paddingOf(context).bottom;

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: Colores.fondoTarjeta,
        body: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = _c.value;
            final trazo = _trazo.transform(t);
            final textos = _textos.transform(t);
            final asoma = _asoma.transform(t);
            final crece = _crece.transform(t);

            // La tarjeta: se asoma 120 px y luego crece a pantalla completa
            const margen = 16.0;
            final asomado = Rect.fromLTWH(
              margen,
              pantalla.height - abajo - 120 * asoma,
              pantalla.width - margen * 2,
              pantalla.height,
            );
            final lleno = Offset.zero & pantalla;
            final tarjeta = Rect.lerp(asomado, lleno, crece)!;
            final radio = 28 * (1 - crece);

            return Stack(
              children: [
                // Lo de arriba sube un poco y se apaga cuando crece la tarjeta
                Opacity(
                  opacity: (1 - crece * 1.6).clamp(0, 1),
                  child: Transform.translate(
                    offset: Offset(0, -40 * crece - 30 * asoma),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 96,
                            height: 96,
                            child: CustomPaint(
                              painter: _Palomita(
                                avance: trazo,
                                color: Colores.exito,
                                fondo: Colores.exitoSuave,
                              ),
                            ),
                          ),
                          const SizedBox(height: 28),
                          Opacity(
                            opacity: textos,
                            child: Transform.translate(
                              offset: Offset(0, 14 * (1 - textos)),
                              child: Column(
                                children: [
                                  Text(
                                    'Listo, $nombre',
                                    textAlign: TextAlign.center,
                                    style: Tipografia.display,
                                  ),
                                  const SizedBox(height: 8),
                                  FutureBuilder<List<Colonia>>(
                                    future: _colonias,
                                    builder: (context, s) {
                                      final colonia = s.data
                                          ?.where(
                                            (c) =>
                                                c.id == widget.perfil.coloniaId,
                                          )
                                          .firstOrNull
                                          ?.nombre;
                                      return Text(
                                        colonia == null
                                            ? 'Tu cuenta está lista.'
                                            : 'Ya te avisamos de lo que pase '
                                                  'en $colonia.',
                                        textAlign: TextAlign.center,
                                        style: Tipografia.leyenda,
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (asoma > 0)
                  Positioned.fromRect(
                    rect: tarjeta,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Color.lerp(
                          Colores.fondoSutil,
                          Colores.fondoPantalla,
                          crece,
                        ),
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(radio),
                        ),
                      ),
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                      alignment: Alignment.topLeft,
                      child: Opacity(
                        opacity: (1 - crece * 2).clamp(0, 1),
                        child: Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'TU INICIO',
                              style: Tipografia.etiqueta.copyWith(
                                color: primary,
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
        ),
      ),
    );
  }
}

/// Círculo suave y la palomita trazándose de izquierda a derecha.
class _Palomita extends CustomPainter {
  _Palomita({required this.avance, required this.color, required this.fondo});

  final double avance;
  final Color color;
  final Color fondo;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    // El círculo crece con rebote en el primer tramo
    final escala = Curves.easeOutBack.transform((avance * 2.2).clamp(0.0, 1.0));
    canvas.drawCircle(c, r * escala, Paint()..color = fondo);

    final trazo = ((avance - 0.25) / 0.75).clamp(0.0, 1.0);
    if (trazo <= 0) return;
    final camino = Path()
      ..moveTo(size.width * 0.3, size.height * 0.52)
      ..lineTo(size.width * 0.44, size.height * 0.66)
      ..lineTo(size.width * 0.71, size.height * 0.38);
    final medida = camino.computeMetrics().first;
    final parcial = medida.extractPath(0, medida.length * trazo);
    canvas.drawPath(
      parcial,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(4, size.width * 0.06)
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_Palomita vieja) => vieja.avance != avance;
}
