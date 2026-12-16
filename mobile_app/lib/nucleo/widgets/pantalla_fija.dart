import 'package:flutter/material.dart';

import '../animacion/movimiento.dart';
import '../tema/tema.dart';
import 'botones.dart';

/// Pantalla secundaria: regresar y título siempre a la vista. Al bajar, el
/// título se encoge, el subtítulo se va y el contenido se desvanece debajo.
class PantallaFija extends StatefulWidget {
  const PantallaFija({
    super.key,
    required this.titulo,
    required this.child,
    this.subtitulo,
    this.viajeTitulo,
    this.margen = 14,
    this.pie,
  });

  final String titulo;
  final String? subtitulo;

  /// El contenido, con su propio scroll vertical.
  final Widget child;

  /// Etiqueta de [Viajero] si el título llega desde la tarjeta tocada.
  final String? viajeTitulo;
  final double margen;

  /// Botón fijo abajo (por ejemplo "Guardar colonia")
  final Widget? pie;

  @override
  State<PantallaFija> createState() => _PantallaFijaState();
}

class _PantallaFijaState extends State<PantallaFija> {
  /// 0 = arriba del todo, 1 = título ya encogido
  final _t = ValueNotifier<double>(0);

  bool _alMover(ScrollNotification n) {
    if (n.depth == 0 && n.metrics.axis == Axis.vertical) {
      _t.value = (n.metrics.pixels / 48).clamp(0.0, 1.0);
    }
    return false;
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sub = widget.subtitulo;
    final viaje = widget.viajeTitulo;
    final titulo = Text(widget.titulo, style: Tipografia.titulo);
    return Scaffold(
      backgroundColor: Colores.fondoPantalla,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                widget.margen,
                12,
                widget.margen + 6,
                6,
              ),
              child: Row(
                children: [
                  const BotonVolver(),
                  const SizedBox(width: 13),
                  Expanded(
                    child: ValueListenableBuilder<double>(
                      valueListenable: _t,
                      builder: (context, t, _) => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Transform.translate(
                            // Sin subtítulo, el título baja a quedar centrado
                            offset: Offset(0, sub == null ? 0 : 9 * t),
                            child: Transform.scale(
                              scale: 1 - 0.15 * t,
                              alignment: Alignment.centerLeft,
                              child: viaje == null
                                  ? titulo
                                  : Viajero(viaje, child: titulo),
                            ),
                          ),
                          if (sub != null) ...[
                            const SizedBox(height: 2),
                            Opacity(
                              opacity: (1 - t * 1.6).clamp(0.0, 1.0),
                              child: Text(
                                sub,
                                style: Tipografia.micro,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: NotificationListener<ScrollNotification>(
                      onNotification: _alMover,
                      child: widget.child,
                    ),
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: 16,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colores.fondoPantalla,
                              Colores.fondoPantalla.withValues(alpha: 0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: widget.pie == null
          ? null
          : SafeArea(
              minimum: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: widget.pie!,
            ),
    );
  }
}
