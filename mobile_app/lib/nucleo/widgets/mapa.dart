import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../tema/tema.dart';
import 'mapa_3d.dart';

export 'package:latlong2/latlong.dart' show LatLng;

/// Token publico de Mapbox (pk.…). Se pasa al compilar y NO se sube al repo:
///
///   flutter run --dart-define-from-file=.env     (con MAPBOX_TOKEN=pk.…)
///
/// Es el mismo que usa el panel (NEXT_PUBLIC_MAPBOX_TOKEN). Conviene
/// restringirlo en la cuenta de Mapbox.
const String mapboxToken = String.fromEnvironment('MAPBOX_TOKEN');

bool get hayMapbox => mapboxToken.startsWith('pk.');

/// Centro de Teocaltiche (respaldo cuando una colonia no tiene centroide).
const centroMunicipio = LatLng(21.4271, -102.5764);

/// El SDK 3D solo existe para iPhone y Android; en web y en pruebas se usa el
/// mapa plano.
bool get _soporta3D =>
    !kIsWeb &&
    hayMapbox &&
    (defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.android);

/// Mapa del municipio en 3D, con trazos y marcadores. Si el teléfono no puede
/// con el 3D cambia solo al plano, y sin token muestra [respaldo] (la
/// ilustración del Figma), para que la app corra igual en pruebas.
///
/// Dentro de una pantalla queda quieto para no estorbar al scroll; con
/// [titulo] se toca y se abre completo, ahí sí con todos los gestos.
class MapaMunicipio extends StatefulWidget {
  const MapaMunicipio({
    super.key,
    required this.centro,
    this.zoom = 15.5,
    this.trazos = const [],
    this.marcadores = const [],
    this.alto = 260,
    this.respaldo,
    this.titulo,
  });

  final LatLng centro;
  final double zoom;
  final List<Polyline> trazos;
  final List<Marker> marcadores;
  final double alto;
  final Widget? respaldo;

  /// Nombre de la pantalla completa. null = el mapa no se amplía.
  final String? titulo;

  /// Una vez que el 3D falló en este teléfono no se vuelve a intentar.
  static bool _solo2D = false;

  @override
  State<MapaMunicipio> createState() => _MapaMunicipioState();
}

class _MapaMunicipioState extends State<MapaMunicipio> {
  // La pantalla completa sigue al camión en vivo a través de esto
  late final _actual = ValueNotifier<MapaMunicipio>(widget);

  @override
  void didUpdateWidget(MapaMunicipio anterior) {
    super.didUpdateWidget(anterior);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _actual.value = widget;
    });
  }

  @override
  void dispose() {
    _actual.dispose();
    super.dispose();
  }

  void _ampliar() => Navigator.of(context, rootNavigator: true).push(
    PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 280),
      pageBuilder: (_, _, _) => _MapaCompleto(_actual),
      transitionsBuilder: (_, entrada, _, hijo) =>
          FadeTransition(opacity: entrada, child: hijo),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final conMapa = hayMapbox || widget.respaldo == null;
    final ampliable = conMapa && widget.titulo != null;
    return ClipRRect(
      borderRadius: BorderRadius.circular(Medidas.radioModulo),
      child: SizedBox(
        height: widget.alto,
        child: !conMapa
            ? widget.respaldo
            : Stack(
                fit: StackFit.expand,
                children: [
                  _Lienzo(widget, interactivo: false),
                  if (ampliable) ...[
                    Positioned.fill(
                      child: Semantics(
                        button: true,
                        label: 'Ampliar el mapa',
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: _ampliar,
                        ),
                      ),
                    ),
                    const Positioned(
                      top: 10,
                      right: 10,
                      child: IgnorePointer(
                        child: _BotonMapa(LucideIcons.maximize2, tam: 36),
                      ),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}

/// 3D si se puede; si no, plano.
class _Lienzo extends StatefulWidget {
  const _Lienzo(this.mapa, {required this.interactivo});
  final MapaMunicipio mapa;
  final bool interactivo;

  @override
  State<_Lienzo> createState() => _LienzoState();
}

class _LienzoState extends State<_Lienzo> {
  @override
  Widget build(BuildContext context) {
    final m = widget.mapa;
    if (_soporta3D && !MapaMunicipio._solo2D) {
      return Mapa3D(
        // Cambiar de tema vuelve a cargar el estilo
        key: ValueKey(Colores.oscuro),
        token: mapboxToken,
        centro: m.centro,
        zoom: m.zoom,
        trazos: m.trazos,
        marcadores: m.marcadores,
        interactivo: widget.interactivo,
        alFallar: () => setState(() => MapaMunicipio._solo2D = true),
      );
    }
    return FlutterMap(
      options: MapOptions(
        initialCenter: m.centro,
        initialZoom: m.zoom,
        backgroundColor: Colores.fondoSutil,
        interactionOptions: InteractionOptions(
          flags: widget.interactivo
              ? InteractiveFlag.all & ~InteractiveFlag.rotate
              : InteractiveFlag.none,
        ),
      ),
      children: [
        if (hayMapbox) capaMapbox(),
        if (m.trazos.isNotEmpty) PolylineLayer(polylines: m.trazos),
        if (m.marcadores.isNotEmpty) MarkerLayer(markers: m.marcadores),
        // Mapbox exige mostrar la atribucion.
        // Botón «i» discreto que despliega los créditos.
        const RichAttributionWidget(
          showFlutterMapAttribution: false,
          attributions: [
            TextSourceAttribution('Mapbox'),
            TextSourceAttribution('OpenStreetMap'),
          ],
        ),
      ],
    );
  }
}

class _MapaCompleto extends StatelessWidget {
  const _MapaCompleto(this.mapa);
  final ValueListenable<MapaMunicipio> mapa;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colores.fondoSutil,
    body: ValueListenableBuilder<MapaMunicipio>(
      valueListenable: mapa,
      builder: (context, m, _) => Stack(
        fit: StackFit.expand,
        children: [
          _Lienzo(m, interactivo: true),
          SafeArea(
            child: Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                child: Row(
                  children: [
                    Semantics(
                      button: true,
                      label: 'Cerrar el mapa',
                      child: GestureDetector(
                        onTap: () => Navigator.of(context).pop(),
                        child: const _BotonMapa(LucideIcons.x),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Flexible(child: EtiquetaMapa(texto: m.titulo ?? '')),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Sin vidrio: el efecto no alcanza a leer lo que dibuja el mapa nativo.
class _BotonMapa extends StatelessWidget {
  const _BotonMapa(this.icono, {this.tam = 44});
  final IconData icono;
  final double tam;

  @override
  Widget build(BuildContext context) => Container(
    width: tam,
    height: tam,
    decoration: BoxDecoration(
      color: Colores.fondoTarjeta,
      shape: BoxShape.circle,
      boxShadow: const [
        BoxShadow(
          color: Color(0x24000000),
          blurRadius: 8,
          offset: Offset(0, 2),
        ),
      ],
    ),
    child: Icon(icono, size: tam * 0.44, color: Colores.textoPrimario),
  );
}

/// Calles de Mapbox para un FlutterMap (claro u oscuro según el tema).
TileLayer capaMapbox() => TileLayer(
  urlTemplate:
      'https://api.mapbox.com/styles/v1/mapbox/${Colores.oscuro ? 'dark-v11' : 'light-v11'}/tiles/512/{z}/{x}/{y}@2x?access_token={token}',
  additionalOptions: const {'token': mapboxToken},
  tileDimension: 512,
  zoomOffset: -1,
  maxZoom: 20,
  userAgentPackageName: 'mx.miteocal.app',
);

/// Punto redondo con borde blanco (tu casa, el camion, un cierre).
class PuntoMapa extends StatelessWidget {
  const PuntoMapa({super.key, required this.color, this.tam = 18, this.icono});

  final Color color;
  final double tam;
  final IconData? icono;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: tam,
      height: tam,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: icono == null
          ? null
          : Icon(icono, size: tam * 0.5, color: Colors.white),
    );
  }
}

/// Etiqueta blanca o de color sobre el mapa ("Tu casa", "Llega ~7:25").
class EtiquetaMapa extends StatelessWidget {
  const EtiquetaMapa({super.key, required this.texto, this.fondo, this.color});

  final String texto;
  final Color? fondo;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: fondo ?? Colores.fondoTarjeta,
        borderRadius: BorderRadius.circular(8),
        boxShadow: const [
          BoxShadow(
            color: Color(0x24000000),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Text(
        texto,
        style: Tipografia.micro.copyWith(
          color: (color ?? Colores.textoPrimario),
        ),
      ),
    );
  }
}

/// Punto a una fraccion [t] (0..1) del recorrido de [puntos].
LatLng puntoEnRuta(List<LatLng> puntos, double t) {
  if (puntos.length < 2) return puntos.isEmpty ? centroMunicipio : puntos.first;
  const d = Distance();
  final tramos = [
    for (var i = 0; i < puntos.length - 1; i++) d(puntos[i], puntos[i + 1]),
  ];
  final total = tramos.fold<double>(0, (a, b) => a + b);
  var objetivo = total * t.clamp(0, 1);
  for (var i = 0; i < tramos.length; i++) {
    if (objetivo <= tramos[i] || i == tramos.length - 1) {
      final f = tramos[i] == 0 ? 0.0 : (objetivo / tramos[i]).clamp(0.0, 1.0);
      final a = puntos[i], b = puntos[i + 1];
      return LatLng(
        a.latitude + (b.latitude - a.latitude) * f,
        a.longitude + (b.longitude - a.longitude) * f,
      );
    }
    objetivo -= tramos[i];
  }
  return puntos.last;
}

/// Ajusta un recorrido a las calles con Mapbox Directions (igual que el
/// panel). Sin token o sin red devuelve los puntos tal cual.
Future<List<LatLng>> trazarPorCalles(List<LatLng> puntos) async {
  if (!hayMapbox || puntos.length < 2) return puntos;
  final coords = puntos.map((p) => '${p.longitude},${p.latitude}').join(';');
  final url = Uri.parse(
    'https://api.mapbox.com/directions/v5/mapbox/driving/$coords'
    '?geometries=geojson&overview=full&access_token=$mapboxToken',
  );
  try {
    final r = await http.get(url).timeout(const Duration(seconds: 8));
    if (r.statusCode != 200) return puntos;
    final rutas =
        (jsonDecode(r.body) as Map<String, dynamic>)['routes'] as List?;
    final linea =
        (rutas?.firstOrNull as Map?)?['geometry']?['coordinates'] as List?;
    if (linea == null || linea.length < 2) return puntos;
    return [
      for (final c in linea)
        LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()),
    ];
  } catch (_) {
    return puntos;
  }
}

/// Calle y número más cercanos a [punto] («Hidalgo 12»), con la geocodificación
/// inversa de Mapbox. null sin token, sin red o si no hay una dirección cerca.
Future<String?> direccionDe(LatLng punto) async {
  if (!hayMapbox) return null;
  final url = Uri.parse(
    'https://api.mapbox.com/search/geocode/v6/reverse'
    '?longitude=${punto.longitude}&latitude=${punto.latitude}'
    '&types=address&language=es&limit=1&access_token=$mapboxToken',
  );
  try {
    final r = await http.get(url).timeout(const Duration(seconds: 6));
    if (r.statusCode != 200) return null;
    final lugares =
        (jsonDecode(r.body) as Map<String, dynamic>)['features'] as List?;
    final props = (lugares?.firstOrNull as Map?)?['properties'] as Map?;
    final nombre = props?['name'] as String?;
    return nombre == null || nombre.trim().isEmpty ? null : nombre.trim();
  } catch (_) {
    return null;
  }
}
