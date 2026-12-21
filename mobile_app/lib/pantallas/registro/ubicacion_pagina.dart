import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../datos/modelos/colonia.dart';
import '../../nucleo/animacion/movimiento.dart';
import '../../nucleo/servicios/ubicacion.dart';
import '../../nucleo/tema/tema.dart';
import '../../nucleo/widgets/botones.dart';
import '../../nucleo/widgets/mapa.dart';

/// Lo que regresa [UbicacionPagina] al confirmar.
class UbicacionElegida {
  const UbicacionElegida({required this.punto, this.direccion, this.colonia});

  final Punto punto;
  final String? direccion;
  final Colonia? colonia;
}

/// E8b · «¿Es aquí?»: el GPS pocas veces cae justo en la puerta, así que el
/// vecino ajusta su casa moviendo el mapa debajo de un pin fijo (como al
/// pedir un viaje). El pin se levanta mientras arrastra y cae al soltar; ahí
/// se busca la calle y el número.
///
/// Regresa null con «Escribir la dirección» o al volver.
class UbicacionPagina extends StatefulWidget {
  const UbicacionPagina({super.key, this.inicio, this.colonias = const []});

  final Punto? inicio;
  final List<Colonia> colonias;

  @override
  State<UbicacionPagina> createState() => _UbicacionPaginaState();
}

class _UbicacionPaginaState extends State<UbicacionPagina> {
  final _mapa = MapController();
  late LatLng _centro = widget.inicio != null
      ? LatLng(widget.inicio!.lat, widget.inicio!.lng)
      : centroMunicipio;
  bool _ubicando = false;
  bool _moviendo = false;
  bool _seMovio = false;
  bool _buscando = false;
  String? _direccion;
  Timer? _espera;
  int _consulta = 0;

  @override
  void initState() {
    super.initState();
    if (widget.inicio == null) {
      _recentrar();
    } else {
      _buscarDireccion();
    }
  }

  @override
  void dispose() {
    _espera?.cancel();
    _mapa.dispose();
    super.dispose();
  }

  Punto get _punto => Punto(_centro.latitude, _centro.longitude);

  Colonia? get _colonia => Ubicacion.coloniaCercana(_punto, widget.colonias);

  Future<void> _recentrar() async {
    setState(() => _ubicando = true);
    final p = await Ubicacion.actual();
    if (!mounted) return;
    setState(() => _ubicando = false);
    if (p == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No pudimos obtener tu ubicación. Mueve el mapa hasta tu casa.',
          ),
        ),
      );
      return;
    }
    _centro = LatLng(p.lat, p.lng);
    _mapa.move(_centro, 17.5);
    _buscarDireccion();
  }

  void _alMover(MapCamera camara, bool conGesto) {
    if (!conGesto) return;
    _espera?.cancel();
    if (!_moviendo) {
      HapticFeedback.selectionClick();
      setState(() {
        _moviendo = true;
        _seMovio = true;
      });
    }
    _centro = camara.center;
  }

  void _alEvento(MapEvent e) {
    final fin =
        e is MapEventMoveEnd ||
        e is MapEventFlingAnimationEnd ||
        e is MapEventDoubleTapZoomEnd ||
        e is MapEventScrollWheelZoom;
    if (!fin) return;
    _centro = e.camera.center;
    // Espera un poco por si vuelve a arrastrar enseguida
    _espera?.cancel();
    _espera = Timer(const Duration(milliseconds: 260), () {
      if (!mounted) return;
      if (_moviendo) HapticFeedback.lightImpact();
      setState(() => _moviendo = false);
      _buscarDireccion();
    });
  }

  Future<void> _buscarDireccion() async {
    final n = ++_consulta;
    setState(() => _buscando = true);
    final d = await direccionDe(_centro);
    // Solo vale la respuesta de la última vez que se soltó el mapa
    if (!mounted || n != _consulta) return;
    setState(() {
      _direccion = d;
      _buscando = false;
    });
  }

  void _confirmar() {
    Navigator.of(context).pop(
      UbicacionElegida(punto: _punto, direccion: _direccion, colonia: _colonia),
    );
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final arriba = MediaQuery.paddingOf(context).top;
    final colonia = _colonia;

    final titulo = _moviendo
        ? 'Suelta para elegir'
        : _buscando && _direccion == null
        ? 'Buscando la dirección…'
        : _direccion ?? colonia?.nombre ?? 'Tu casa';
    final detalle = [
      if (_direccion != null && colonia != null) colonia.nombre,
      if (_direccion == null && colonia == null) _punto.texto,
      'precisión ±15 m',
    ].join(' · ');

    return Scaffold(
      backgroundColor: Colores.fondoSutil,
      body: Column(
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                FlutterMap(
                  mapController: _mapa,
                  options: MapOptions(
                    initialCenter: _centro,
                    initialZoom: 17.5,
                    minZoom: 13,
                    maxZoom: 19.5,
                    backgroundColor: Colores.fondoSutil,
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                    ),
                    onPositionChanged: _alMover,
                    onMapEvent: _alEvento,
                  ),
                  children: [
                    if (hayMapbox) capaMapbox(),
                    const RichAttributionWidget(
                      showFlutterMapAttribution: false,
                      attributions: [
                        TextSourceAttribution('Mapbox'),
                        TextSourceAttribution('OpenStreetMap'),
                      ],
                    ),
                  ],
                ),
                // El pin no se mueve: el mapa pasa por debajo
                IgnorePointer(
                  child: Center(
                    child: _Pin(
                      levantado: _moviendo,
                      cargando: _ubicando,
                      color: primary,
                    ),
                  ),
                ),
                Positioned(
                  top: arriba + 8,
                  left: 16,
                  child: const BotonVolver(),
                ),
                Positioned(
                  top: arriba + 14,
                  left: 72,
                  right: 72,
                  child: IgnorePointer(
                    child: AnimatedOpacity(
                      opacity: _seMovio ? 0 : 1,
                      duration: const Duration(milliseconds: 300),
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colores.fondoInverso,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                LucideIcons.move,
                                size: 14,
                                color: Colores.textoInverso,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  'Mueve el mapa para ajustar el pin',
                                  overflow: TextOverflow.ellipsis,
                                  style: Tipografia.micro.copyWith(
                                    color: Colores.textoInverso,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: 16,
                  // Arriba de la «i» de créditos del mapa
                  bottom: 52,
                  child: Presionable(
                    alTocar: _ubicando ? null : _recentrar,
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: Colores.fondoTarjeta,
                        shape: BoxShape.circle,
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x24000000),
                            blurRadius: 10,
                            offset: Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Icon(
                        LucideIcons.locateFixed,
                        size: 20,
                        color: primary,
                        semanticLabel: 'Ir a mi ubicación',
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Hoja de abajo
          Container(
            decoration: BoxDecoration(
              color: Colores.fondoTarjeta,
              boxShadow: const [
                BoxShadow(
                  color: Color(0x14000000),
                  blurRadius: 24,
                  offset: Offset(0, -4),
                ),
              ],
            ),
            padding: EdgeInsets.fromLTRB(
              24,
              22,
              24,
              16 + MediaQuery.paddingOf(context).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '¿ES AQUÍ?',
                  style: Tipografia.etiqueta.copyWith(color: primary),
                ),
                const SizedBox(height: 6),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  layoutBuilder: (actual, previos) => Stack(
                    alignment: Alignment.centerLeft,
                    children: [...previos, ?actual],
                  ),
                  child: Text(
                    titulo,
                    key: ValueKey(titulo),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Tipografia.titulo,
                  ),
                ),
                const SizedBox(height: 3),
                AnimatedOpacity(
                  opacity: _moviendo ? 0.4 : 1,
                  duration: const Duration(milliseconds: 180),
                  child: Text(detalle, style: Tipografia.leyenda),
                ),
                const SizedBox(height: 20),
                BotonPrimario(
                  texto: 'Confirmar ubicación',
                  alPresionar: _moviendo || _ubicando ? null : _confirmar,
                ),
                const SizedBox(height: 6),
                BotonTexto(
                  texto: 'Escribir la dirección',
                  alPresionar: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Pin con su sombra. Al arrastrar se levanta y la sombra se achica; al
/// soltar cae con un pequeño rebote. Debajo, el círculo de precisión.
class _Pin extends StatelessWidget {
  const _Pin({
    required this.levantado,
    required this.cargando,
    required this.color,
  });

  final bool levantado;
  final bool cargando;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: levantado ? 1 : 0),
      duration: Duration(milliseconds: levantado ? 180 : 420),
      curve: levantado ? Curves.easeOut : curvaResorte,
      builder: (context, t, _) => SizedBox(
        width: 120,
        height: 120,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            // Precisión: se esconde mientras se mueve
            Opacity(
              opacity: (1 - t).clamp(0, 1),
              child: Container(
                width: 92,
                height: 92,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color.withValues(alpha: 0.12),
                  border: Border.all(
                    color: color.withValues(alpha: 0.35),
                    width: 1,
                  ),
                ),
              ),
            ),
            // Sombra en el suelo
            Container(
              width: 14 - 6 * t,
              height: 5 - 2 * t,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.28 - 0.12 * t),
                borderRadius: BorderRadius.circular(9),
              ),
            ),
            // El pin: la punta toca el centro
            Transform.translate(
              offset: Offset(0, -26 - 14 * t),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 3),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x40000000),
                          blurRadius: 10,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: cargando
                        ? const Padding(
                            padding: EdgeInsets.all(8),
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(
                            LucideIcons.house,
                            size: 16,
                            color: Colors.white,
                          ),
                  ),
                  Container(width: 3, height: 12, color: color),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
