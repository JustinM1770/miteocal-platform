import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart' show Marker, Polyline;
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart' as mb;

import '../tema/tema.dart';

/// Hacia dónde mira el mapa.
@immutable
class Camara {
  const Camara({
    required this.centro,
    required this.zoom,
    this.giro = 0,
    this.inclinacion = 0,
  });

  final LatLng centro;
  final double zoom;

  /// Grados, en el sentido del reloj desde el norte.
  final double giro;

  /// 0 = desde arriba; 60 = casi a nivel de calle.
  final double inclinacion;
}

/// En qué punto de la pantalla cae [p], con la misma perspectiva de Mapbox.
/// null si queda detrás de la cámara.
///
/// Se calcula aquí y no con `pixelForCoordinate`: esa va y viene al lado
/// nativo por cada marcador y los deja atrás al mover el mapa.
Offset? proyectar(LatLng p, Camara c, Size pantalla) {
  final mundo = 512 * pow(2, c.zoom).toDouble();
  double x(LatLng q) => (q.longitude + 180) / 360 * mundo;
  double y(LatLng q) {
    final s = sin(q.latitude * pi / 180);
    return (0.5 - log((1 + s) / (1 - s)) / (4 * pi)) * mundo;
  }

  final dx = x(p) - x(c.centro), dy = y(p) - y(c.centro);
  final g = c.giro * pi / 180;
  final rx = dx * cos(g) + dy * sin(g);
  final ry = -dx * sin(g) + dy * cos(g);

  // Mapbox usa una apertura vertical de 36.87°: la cámara queda a 1.5 altos
  final distancia = 1.5 * pantalla.height;
  final i = c.inclinacion * pi / 180;
  final fondo = distancia - ry * sin(i);
  if (fondo <= distancia * 0.05) return null;
  return Offset(
    pantalla.width / 2 + rx * distancia / fondo,
    pantalla.height / 2 + ry * cos(i) * distancia / fondo,
  );
}

/// Mapa 3D de Mapbox con el SDK nativo (iOS y Android). Los marcadores son
/// widgets de Flutter encima del mapa, los mismos del mapa plano.
class Mapa3D extends StatefulWidget {
  const Mapa3D({
    super.key,
    required this.token,
    required this.centro,
    required this.zoom,
    required this.trazos,
    required this.marcadores,
    required this.interactivo,
    required this.alFallar,
  });

  final String token;
  final LatLng centro;
  final double zoom;
  final List<Polyline> trazos;
  final List<Marker> marcadores;
  final bool interactivo;

  /// El teléfono no pudo con el 3D: quien lo usa pone el mapa plano.
  final VoidCallback alFallar;

  static const inclinacion = 55.0;
  static const giro = -18.0;

  @override
  State<Mapa3D> createState() => _Mapa3DState();
}

class _Mapa3DState extends State<Mapa3D> {
  static const _fuente = 'nodex-trazos';

  static bool _conToken = false;

  mb.MapboxMap? _mapa;
  Timer? _limite;
  bool _listo = false;
  String _dibujado = '';

  late final _camara = ValueNotifier<Camara>(
    Camara(centro: widget.centro, zoom: widget.zoom, giro: Mapa3D.giro),
  );

  @override
  void initState() {
    super.initState();
    if (!_conToken) {
      mb.MapboxOptions.setAccessToken(widget.token);
      _conToken = true;
    }
    // Teléfono muy viejo o sin internet: mejor el plano que un hueco
    _limite = Timer(const Duration(seconds: 12), () {
      if (mounted && !_listo) widget.alFallar();
    });
  }

  @override
  void didUpdateWidget(Mapa3D anterior) {
    super.didUpdateWidget(anterior);
    if (_listo) _dibujarTrazos();
  }

  @override
  void dispose() {
    _limite?.cancel();
    _camara.dispose();
    super.dispose();
  }

  static mb.Point _punto(LatLng p) =>
      mb.Point(coordinates: mb.Position(p.longitude, p.latitude));

  static String _rgba(Color c) {
    int n(double v) => (v * 255).round();
    return 'rgba(${n(c.r)},${n(c.g)},${n(c.b)},${c.a.toStringAsFixed(3)})';
  }

  String get _geojson => jsonEncode({
    'type': 'FeatureCollection',
    'features': [
      for (final t in widget.trazos)
        {
          'type': 'Feature',
          'properties': {'color': _rgba(t.color), 'ancho': t.strokeWidth},
          'geometry': {
            'type': 'LineString',
            'coordinates': [
              for (final p in t.points) [p.longitude, p.latitude],
            ],
          },
        },
    ],
  });

  Future<void> _dibujarTrazos() async {
    final datos = _geojson;
    if (datos == _dibujado) return;
    _dibujado = datos;
    try {
      await _mapa?.setStyleSourceProperty(_fuente, 'data', datos);
    } catch (e) {
      debugPrint('Mapa: $e');
    }
  }

  void _alCrear(mb.MapboxMap mapa) {
    _mapa = mapa;
    final m = widget.interactivo;
    unawaited(
      mapa.scaleBar.updateSettings(mb.ScaleBarSettings(enabled: false)),
    );
    unawaited(mapa.compass.updateSettings(mb.CompassSettings(enabled: false)));
    unawaited(
      mapa.gestures.updateSettings(
        mb.GesturesSettings(
          scrollEnabled: m,
          rotateEnabled: m,
          pitchEnabled: m,
          pinchToZoomEnabled: m,
          doubleTapToZoomInEnabled: m,
          doubleTouchToZoomOutEnabled: m,
          quickZoomEnabled: m,
        ),
      ),
    );
  }

  Future<void> _alCargarEstilo() async {
    final mapa = _mapa;
    if (mapa == null || !mounted) return;
    final sinMovimiento = MediaQuery.disableAnimationsOf(context);
    try {
      // Una sola tinta: lo que resalta es la ruta o el cierre, no el mapa
      await mapa.setStyleImportConfigProperties('basemap', {
        'theme': 'monochrome',
        'lightPreset': Colores.oscuro ? 'night' : 'day',
        'show3dObjects': true,
        'showPointOfInterestLabels': false,
        'showTransitLabels': false,
      });
      _dibujado = _geojson;
      await mapa.addSource(mb.GeoJsonSource(id: _fuente, data: _dibujado));
      await mapa.addLayer(
        mb.LineLayer(
          id: _fuente,
          sourceId: _fuente,
          slot: mb.LayerSlot.MIDDLE,
          lineCap: mb.LineCap.ROUND,
          lineJoin: mb.LineJoin.ROUND,
          lineColorExpression: ['get', 'color'],
          lineWidthExpression: ['get', 'ancho'],
          // De noche la luz del mapa apagaría el color
          lineEmissiveStrength: 1,
        ),
      );
    } catch (e) {
      debugPrint('Mapa: $e');
    }
    if (!mounted) return;
    _limite?.cancel();
    setState(() => _listo = true);
    _dibujarTrazos();
    // Entra desde arriba y se inclina
    await mapa.easeTo(
      mb.CameraOptions(pitch: Mapa3D.inclinacion),
      mb.MapAnimationOptions(duration: sinMovimiento ? 0 : 1100),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) => Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(
          ignoring: !widget.interactivo,
          child: mb.MapWidget(
            viewport: mb.CameraViewportState(
              center: _punto(widget.centro),
              zoom: widget.zoom,
              bearing: Mapa3D.giro,
              pitch: 0,
            ),
            gestureRecognizers: {
              if (widget.interactivo)
                Factory<OneSequenceGestureRecognizer>(
                  EagerGestureRecognizer.new,
                ),
            },
            onMapCreated: _alCrear,
            onStyleLoadedListener: (_) => _alCargarEstilo(),
            onCameraChangeListener: (e) {
              if (!mounted) return;
              final s = e.cameraState;
              _camara.value = Camara(
                centro: LatLng(
                  s.center.coordinates.lat.toDouble(),
                  s.center.coordinates.lng.toDouble(),
                ),
                zoom: s.zoom,
                giro: s.bearing,
                inclinacion: s.pitch,
              );
            },
          ),
        ),
        // Cubre el parpadeo blanco mientras llega el estilo
        IgnorePointer(
          child: AnimatedOpacity(
            opacity: _listo ? 0 : 1,
            duration: const Duration(milliseconds: 350),
            child: ColoredBox(color: Colores.fondoSutil),
          ),
        ),
        IgnorePointer(
          child: ValueListenableBuilder<Camara>(
            valueListenable: _camara,
            builder: (context, camara, _) => Stack(
              clipBehavior: Clip.none,
              children: [
                for (final m in widget.marcadores)
                  ?_marcador(m, proyectar(m.point, camara, c.biggest)),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  Widget? _marcador(Marker m, Offset? p) {
    if (p == null) return null;
    final a = m.alignment ?? Alignment.center;
    return Positioned(
      left: p.dx - m.width + 0.5 * m.width * (a.x + 1),
      top: p.dy - m.height + 0.5 * m.height * (a.y + 1),
      width: m.width,
      height: m.height,
      child: m.child,
    );
  }
}
