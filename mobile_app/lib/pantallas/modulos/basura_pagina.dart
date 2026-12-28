import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' show Distance;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../datos/modelos/colonia.dart';
import '../../datos/modelos/contenido.dart';
import '../../datos/repositorio.dart';
import '../../datos/simulador_camion.dart';
import '../../nucleo/tema/tema.dart';
import '../../nucleo/widgets/bento.dart';
import '../../nucleo/widgets/comunes.dart';
import '../../nucleo/widgets/mapa.dart';
import '../../nucleo/servicios/notificaciones.dart';

/// 14 · Basura en vivo (estilo bento).
///
/// El camión es SIMULADO ([SimuladorCamion]) hasta que las unidades tengan
/// GPS: recorre la ruta en un ciclo fijo según el reloj, así Inicio, esta
/// pantalla y la notificación siempre dicen lo mismo.
class BasuraPagina extends StatefulWidget {
  const BasuraPagina({
    super.key,
    this.colonia,
    this.direccion = '',
    this.alReportar,
  });

  final Colonia? colonia;
  final String direccion;

  /// "¿No pasó el camión? Reportar" → reporte tipo basura.
  final VoidCallback? alReportar;

  @override
  State<BasuraPagina> createState() => _BasuraPaginaState();
}

class _BasuraPaginaState extends State<BasuraPagina> {
  late final Repositorio _repo = context.read<Repositorio>();
  late final Future<RutaBasura?> _ruta = _cargarRuta();
  final Stream<EstadoCamion> _camion = SimuladorCamion.enVivo();

  /// Recorrido ajustado a las calles (Mapbox Directions).
  List<LatLng> _calles = const [];

  Future<RutaBasura?> _cargarRuta() async {
    final r = await _repo.rutaBasura(widget.colonia?.id ?? '');
    if (r != null && r.trazo.length >= 2) {
      final calles = await trazarPorCalles(r.trazo);
      if (mounted) setState(() => _calles = calles);
    }
    return r;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<RutaBasura?>(
      future: _ruta,
      builder: (context, s) {
        final r = s.data;
        if (r == null) {
          return PantallaBento(
            titulo: 'Camión de basura',
            subtitulo: 'Recolección en tu colonia',
            hijos: [
              if (s.connectionState == ConnectionState.done)
                const Vacio(
                  texto:
                      'El municipio aún no registra la ruta de recolección de tu colonia.',
                )
              else
                const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(child: CircularProgressIndicator()),
                ),
            ],
          );
        }
        final hoyPasa = r.minutos != null;
        // Sin GPS: la ruta y sus días, sin minutos ni camión inventados
        if (!r.enVivo) {
          return PantallaBento(
            titulo: 'Camión de basura',
            subtitulo: r.unidad.isEmpty
                ? r.nombre
                : '${r.nombre} · ${r.unidad}',
            hijos: [
              _HeroSinGps(hoyPasa: hoyPasa, ruta: r),
              if (r.trazo.length >= 2) ...[
                const SizedBox(height: 10),
                _Mapa(
                  trazo: _calles.length >= 2 ? _calles : r.trazo,
                  casa: widget.colonia?.tieneCentro == true
                      ? LatLng(widget.colonia!.lat!, widget.colonia!.lng!)
                      : null,
                ),
              ],
              const TituloBento('Días de recolección'),
              _Dias(dias: r.dias),
              const SizedBox(height: 16),
              if (widget.alReportar != null)
                _NoPaso(alReportar: widget.alReportar!),
            ],
          );
        }
        return StreamBuilder<EstadoCamion>(
          stream: _camion,
          builder: (context, sc) {
            final e = sc.data ?? SimuladorCamion.en(DateTime.now());
            final trazo = _calles.length >= 2 ? _calles : r.trazo;
            return PantallaBento(
              titulo: 'Camión de basura',
              subtitulo: '${r.nombre} · ${r.unidad}',
              hijos: [
                _Hero(estado: e, hoyPasa: hoyPasa, ruta: r),
                if (hoyPasa) ...[
                  const SizedBox(height: 10),
                  _Mapa(trazo: trazo, estado: e),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _Dato(
                          icono: LucideIcons.truck,
                          etiqueta: 'Unidad',
                          valor: r.unidad,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: _Dato(
                          icono: LucideIcons.user,
                          etiqueta: 'Chofer',
                          valor: SimuladorCamion.chofer,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _Carga(estado: e),
                  const TituloBento('Recorrido de hoy'),
                  _Recorrido(estado: e),
                ],
                const SizedBox(height: 10),
                InterruptorAviso(
                  titulo: 'Avísame 10 minutos antes',
                  leer: () => Notificaciones.instancia.quiere(
                    Notificaciones.claveCamion,
                  ),
                  alCambiar: (v) async {
                    await Notificaciones.instancia.preferir(
                      Notificaciones.claveCamion,
                      v,
                    );
                    return true;
                  },
                  detalle: 'Para que saques la basura a tiempo',
                  sinMargen: true,
                ),
                const TituloBento('Días de recolección'),
                _Dias(dias: r.dias),
                const SizedBox(height: 16),
                if (widget.alReportar != null)
                  _NoPaso(alReportar: widget.alReportar!),
              ],
            );
          },
        );
      },
    );
  }
}

class _NoPaso extends StatelessWidget {
  const _NoPaso({required this.alReportar});
  final VoidCallback alReportar;

  @override
  Widget build(BuildContext context) => Center(
    child: GestureDetector(
      onTap: alReportar,
      child: Text.rich(
        TextSpan(
          style: Tipografia.leyenda,
          children: [
            const TextSpan(text: '¿No pasó el camión?  '),
            TextSpan(
              text: 'Reportar',
              style: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Tarjeta verde sin camión en vivo: si pasa hoy o qué día le toca.
class _HeroSinGps extends StatelessWidget {
  const _HeroSinGps({required this.hoyPasa, required this.ruta});
  final bool hoyPasa;
  final RutaBasura ruta;

  @override
  Widget build(BuildContext context) {
    final blanco = Colores.textoInverso;
    final proximo = _Hero.proximoDia(ruta.dias);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
      decoration: BoxDecoration(
        color: Colores.marcaVerde,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Kicker(
            hoyPasa ? 'Basura · hoy' : 'Basura',
            color: blanco.withValues(alpha: 0.8),
          ),
          const SizedBox(height: 14),
          Text(
            hoyPasa ? 'Hoy pasa\nel camión' : 'Hoy no pasa',
            style: Tipografia.display.copyWith(
              color: blanco,
              fontSize: 40,
              height: 1.0,
              letterSpacing: -1.6,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            hoyPasa
                ? 'Ten lista tu basura. Aún no vemos al camión en vivo.'
                : proximo == null
                ? 'Sin días de recolección'
                : 'Pasa el ${_Hero.dias[proximo - 1]}',
            style: Tipografia.cuerpoNormal.copyWith(
              color: blanco.withValues(alpha: 0.88),
            ),
          ),
        ],
      ),
    );
  }
}

/// Tarjeta negra: cuánto falta, por dónde va y la barra de avance.
class _Hero extends StatelessWidget {
  const _Hero({
    required this.estado,
    required this.hoyPasa,
    required this.ruta,
  });
  final EstadoCamion estado;
  final bool hoyPasa;
  final RutaBasura ruta;

  /// Siguiente día de recolección después de hoy (o el primero de la semana)
  static int? proximoDia(List<int> dias) => dias.isEmpty
      ? null
      : dias.firstWhere(
          (d) => d > fechaMunicipio().weekday,
          orElse: () => dias.first,
        );

  static const dias = [
    'lunes',
    'martes',
    'miércoles',
    'jueves',
    'viernes',
    'sábado',
    'domingo',
  ];

  @override
  Widget build(BuildContext context) {
    final e = estado;
    final blanco = Colores.textoInverso;
    final proximo = proximoDia(ruta.dias);
    final llegando = e.minutos <= 2;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
      decoration: BoxDecoration(
        color: Colores.marcaVerde,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Kicker(
                  hoyPasa ? 'Basura · hoy' : 'Basura',
                  color: blanco.withValues(alpha: 0.8),
                ),
              ),
              if (hoyPasa) ...[
                _PuntoVivo(color: blanco),
                const SizedBox(width: 6),
                Text(
                  'En vivo',
                  style: Tipografia.subtitulo.copyWith(
                    color: blanco,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          Text(
            !hoyPasa
                ? 'Hoy no pasa'
                : llegando
                ? 'Está llegando\na tu calle'
                : 'Llega en\n${e.minutos} min',
            style: Tipografia.display.copyWith(
              color: blanco,
              fontSize: 40,
              height: 1.0,
              letterSpacing: -1.6,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            !hoyPasa
                ? (proximo == null
                      ? 'Sin días de recolección'
                      : 'Pasa el ${dias[proximo - 1]}')
                : e.cuadras == 0
                ? 'Va por ${e.calle} · sal con tu basura'
                : 'A ${e.cuadras} ${e.cuadras == 1 ? 'cuadra' : 'cuadras'} · va por ${e.calle}',
            style: Tipografia.cuerpoNormal.copyWith(
              color: blanco.withValues(alpha: 0.88),
            ),
          ),
          if (hoyPasa) ...[
            const SizedBox(height: 18),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: Stack(
                children: [
                  Container(height: 6, color: blanco.withValues(alpha: 0.28)),
                  FractionallySizedBox(
                    widthFactor: e.avance.clamp(0.02, 1),
                    child: Container(height: 6, color: blanco),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Text(
                  'Salió ${e.paradas.first.horaTexto}',
                  style: Tipografia.micro.copyWith(
                    color: blanco.withValues(alpha: 0.75),
                  ),
                ),
                const Spacer(),
                Text(
                  'Tu calle ~${e.horaLlegada}',
                  style: Tipografia.micro.copyWith(
                    color: blanco.withValues(alpha: 0.9),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Mapa con la ruta: lo recorrido en azul, lo que falta en gris.
class _Mapa extends StatelessWidget {
  const _Mapa({required this.trazo, this.estado, this.casa});
  final List<LatLng> trazo;

  /// Dónde marcar «Tu casa». En la ruta simulada es el final del trazo; en
  /// una ruta real, el centro de la colonia (null = sin marcador).
  final LatLng? casa;

  /// null = sin camión en vivo: solo la ruta y la casa.
  final EstadoCamion? estado;

  /// Puntos de la ruta hasta la fracción [t] del recorrido
  static List<LatLng> _hasta(List<LatLng> pts, double t) {
    if (pts.length < 2) return pts;
    const d = Distance();
    final tramos = [
      for (var i = 0; i < pts.length - 1; i++) d(pts[i], pts[i + 1]),
    ];
    final total = tramos.fold<double>(0, (a, b) => a + b);
    var falta = total * t.clamp(0, 1);
    final salida = <LatLng>[pts.first];
    for (var i = 0; i < tramos.length; i++) {
      if (falta <= tramos[i]) {
        final f = tramos[i] == 0 ? 0 : falta / tramos[i];
        salida.add(
          LatLng(
            pts[i].latitude + (pts[i + 1].latitude - pts[i].latitude) * f,
            pts[i].longitude + (pts[i + 1].longitude - pts[i].longitude) * f,
          ),
        );
        return salida;
      }
      falta -= tramos[i];
      salida.add(pts[i + 1]);
    }
    return salida;
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final e = estado;
    final casa =
        this.casa ?? (e != null && trazo.isNotEmpty ? trazo.last : null);
    final centroTrazo = trazo.isEmpty
        ? centroMunicipio
        : LatLng(
            (trazo.first.latitude + trazo.last.latitude) / 2,
            (trazo.first.longitude + trazo.last.longitude) / 2,
          );
    return Bento(
      relleno: const EdgeInsets.all(6),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: MapaMunicipio(
          centro: e != null && casa != null && trazo.isNotEmpty
              ? LatLng(
                  (trazo.first.latitude + casa.latitude) / 2,
                  (trazo.first.longitude + casa.longitude) / 2,
                )
              : centroTrazo,
          zoom: 15,
          alto: 280,
          titulo: 'Ruta del camión',
          trazos: [
            if (trazo.length >= 2) ...[
              Polyline(
                points: trazo,
                strokeWidth: 6,
                color: e == null
                    ? primary
                    : Colores.textoPrimario.withValues(alpha: 0.18),
              ),
              if (e != null)
                Polyline(
                  points: _hasta(trazo, e.avance),
                  strokeWidth: 6,
                  color: primary,
                ),
            ],
          ],
          marcadores: [
            if (casa != null)
              Marker(
                point: casa,
                width: 96,
                height: 58,
                alignment: Alignment.topCenter,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    EtiquetaMapa(texto: 'Tu casa'),
                    SizedBox(height: 4),
                    PuntoMapa(
                      color: Colores.textoPrimario,
                      icono: LucideIcons.house,
                      tam: 26,
                    ),
                  ],
                ),
              ),
            if (e != null && trazo.length >= 2)
              Marker(
                point: puntoEnRuta(trazo, e.avance),
                width: 120,
                height: 70,
                alignment: Alignment.topCenter,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    EtiquetaMapa(
                      texto: 'Llega ~${e.horaLlegada}',
                      fondo: primary,
                      color: Colors.white,
                    ),
                    const SizedBox(height: 4),
                    PuntoMapa(
                      color: primary,
                      tam: 32,
                      icono: LucideIcons.truck,
                    ),
                  ],
                ),
              ),
          ],
          // Sin token de Mapbox: el dibujo del camión solo tiene sentido en vivo
          respaldo: e == null
              ? const SizedBox.shrink()
              : SizedBox(
                  height: 280,
                  child: CustomPaint(
                    painter: _MapaRuta(avance: e.avance),
                    child: Stack(
                      children: [
                        const Positioned(
                          left: 66,
                          top: 95,
                          child: _Marcador(texto: 'Tu casa'),
                        ),
                        Positioned(
                          left: 196,
                          top: 26,
                          child: _Marcador(
                            texto: 'Llega ~${e.horaLlegada}',
                            verde: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato({
    required this.icono,
    required this.etiqueta,
    required this.valor,
  });
  final IconData icono;
  final String etiqueta;
  final String valor;

  @override
  Widget build(BuildContext context) => Bento(
    child: Row(
      children: [
        Burbuja(icono),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Kicker(etiqueta),
              const SizedBox(height: 3),
              Text(
                valor,
                style: Tipografia.cuerpo.copyWith(fontWeight: FontWeight.w600),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Qué tan llena va la caja del camión.
class _Carga extends StatelessWidget {
  const _Carga({required this.estado});
  final EstadoCamion estado;

  @override
  Widget build(BuildContext context) {
    final pct = (estado.carga * 100).round();
    final color = pct >= 85 ? Colores.aviso : Colores.textoPrimario;
    return Bento(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Kicker('Capacidad de la caja'),
              const Spacer(),
              Text(
                '$pct%',
                style: Tipografia.cuerpo.copyWith(
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: Stack(
              children: [
                Container(height: 8, color: Colores.fondoSutil),
                FractionallySizedBox(
                  widthFactor: estado.carga,
                  child: Container(height: 8, color: color),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            pct >= 85
                ? 'Casi llena: puede regresar a descargar antes de terminar.'
                : 'Hay lugar para tu basura.',
            style: Tipografia.leyenda.copyWith(fontSize: 12),
          ),
        ],
      ),
    );
  }
}

/// Paradas del recorrido: hechas, la siguiente y las que faltan.
class _Recorrido extends StatelessWidget {
  const _Recorrido({required this.estado});
  final EstadoCamion estado;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final paradas = estado.paradas;
    return Bento(
      relleno: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      child: Column(
        children: [
          for (final (i, p) in paradas.indexed)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 26,
                    child: Column(
                      children: [
                        Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: p.pasada
                                ? Colores.textoPrimario
                                : p.actual
                                ? primary
                                : Colores.fondoSutil,
                          ),
                          child: p.pasada
                              ? const Icon(
                                  LucideIcons.check,
                                  size: 13,
                                  color: Colores.textoInverso,
                                )
                              : p.actual
                              ? const Icon(
                                  LucideIcons.truck,
                                  size: 12,
                                  color: Colores.textoInverso,
                                )
                              : null,
                        ),
                        if (i < paradas.length - 1)
                          Expanded(
                            child: Container(
                              width: 2,
                              margin: const EdgeInsets.symmetric(vertical: 3),
                              color: p.pasada
                                  ? Colores.textoPrimario
                                  : Colores.borde,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.nombre,
                            style: Tipografia.cuerpo.copyWith(
                              fontWeight: p.actual || i == paradas.length - 1
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              color:
                                  p.pasada ||
                                      p.actual ||
                                      i == paradas.length - 1
                                  ? Colores.textoPrimario
                                  : Colores.textoSecundario,
                            ),
                          ),
                          if (p.actual)
                            Text(
                              'Va para allá',
                              style: Tipografia.micro.copyWith(color: primary),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Text(
                    p.pasada ? p.horaTexto : '~${p.horaTexto}',
                    style: Tipografia.etiqueta.copyWith(
                      fontSize: 12,
                      color: p.pasada
                          ? Colores.textoSecundario
                          : Colores.textoPrimario,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Dias extends StatelessWidget {
  const _Dias({required this.dias});
  final List<int> dias;

  @override
  Widget build(BuildContext context) {
    final hoy = DateTime.now().weekday;
    return Bento(
      child: Row(
        children: [
          for (final (i, d) in const [
            'L',
            'M',
            'X',
            'J',
            'V',
            'S',
            'D',
          ].indexed) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: Container(
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: dias.contains(i + 1)
                      ? Colores.fondoInverso
                      : Colores.fondoSutil,
                  borderRadius: BorderRadius.circular(12),
                  border: i + 1 == hoy
                      ? Border.all(
                          color: Theme.of(context).colorScheme.primary,
                          width: 2,
                        )
                      : null,
                ),
                child: Text(
                  d,
                  style: Tipografia.subtitulo.copyWith(
                    color: dias.contains(i + 1)
                        ? Colores.textoInverso
                        : Colores.textoSecundario,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Punto que late, para "En vivo".
class _PuntoVivo extends StatefulWidget {
  const _PuntoVivo({required this.color});
  final Color color;

  @override
  State<_PuntoVivo> createState() => _PuntoVivoState();
}

class _PuntoVivoState extends State<_PuntoVivo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: Tween(begin: 0.35, end: 1.0).animate(_c),
    child: Punto(widget.color, tam: 8),
  );
}

class _Marcador extends StatelessWidget {
  const _Marcador({required this.texto, this.verde = false});

  final String texto;
  final bool verde;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: verde ? Colores.exito : Colores.fondoTarjeta,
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
          color: verde ? Colors.white : Colores.textoPrimario,
        ),
      ),
    );
  }
}

/// Ilustracion de calles del Figma con la ruta del camion.
class _MapaRuta extends CustomPainter {
  /// Para repintar al cambiar de apariencia
  final bool _oscuro = Colores.oscuro;

  _MapaRuta({required this.avance});

  /// 0..1 a lo largo de la ruta.
  final double avance;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..color = Colores.oscuro
            ? const Color(0xFF1B1E23)
            : const Color(0xFFEDEFF3),
    );
    final calle = Paint()
      ..color = Colores.oscuro ? const Color(0xFF2E3238) : Colors.white;
    final manzana = Paint()
      ..color = Colores.oscuro
          ? const Color(0xFF24282E)
          : const Color(0xFFDFE3EA);

    // Calles: 2 verticales y 3 horizontales, como en el Figma.
    final xs = [size.width * 0.27, size.width * 0.66];
    final ys = [size.height * 0.24, size.height * 0.53, size.height * 0.84];
    for (final x in xs) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 14, size.height), calle);
    }
    for (final y in ys) {
      canvas.drawRect(Rect.fromLTWH(0, y, size.width, 12), calle);
    }
    // Manzanas
    final bordesX = [0.0, xs[0] + 14, xs[1] + 14, size.width];
    final finX = [xs[0], xs[1], size.width];
    final bordesY = [0.0, ys[0] + 12, ys[1] + 12];
    final finY = [ys[0], ys[1], ys[2]];
    for (var i = 0; i < 3; i++) {
      for (var j = 0; j < 3; j++) {
        final r = Rect.fromLTRB(
          bordesX[i] + 12,
          bordesY[j] + 12,
          finX[i] - 12,
          finY[j] - 12,
        );
        if (r.width > 0 && r.height > 0) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(r, const Radius.circular(6)),
            manzana,
          );
        }
      }
    }

    // Ruta: sube por la calle izquierda y dobla a la derecha hacia la casa.
    final verde = const Color(0xFF12A150);
    final casa = Offset(xs[0] + 7, ys[0] + 6);
    final ruta = Path()
      ..moveTo(xs[0] + 7, size.height)
      ..lineTo(xs[0] + 7, ys[1] + 6)
      ..lineTo(xs[1] + 7, ys[1] + 6)
      ..lineTo(xs[1] + 7, ys[0] + 6);
    canvas.drawPath(
      ruta,
      Paint()
        ..color = verde
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );

    // Tramo que falta: punteado del camion a la casa.
    final camion = ruta.computeMetrics().first;
    final punto = camion
        .getTangentForOffset(camion.length * (0.55 + 0.45 * avance))!
        .position;
    final pinturaPunto = Paint()..color = verde.withValues(alpha: 0.5);
    final dx = punto.dx - casa.dx;
    for (var t = 0.08; t < 0.95; t += 0.09) {
      canvas.drawCircle(Offset(casa.dx + dx * t, casa.dy), 2.5, pinturaPunto);
    }

    canvas.drawCircle(casa, 9, Paint()..color = const Color(0xFF1552E0));
    canvas.drawCircle(
      casa,
      9,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    canvas.drawCircle(punto, 12, Paint()..color = verde);
    canvas.drawCircle(
      punto,
      12,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(_MapaRuta old) =>
      old.avance != avance || old._oscuro != _oscuro;
}
