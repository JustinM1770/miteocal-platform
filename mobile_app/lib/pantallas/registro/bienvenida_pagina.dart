import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../datos/modelos/municipio.dart';
import '../../datos/repositorio.dart';
import '../../nucleo/animacion/movimiento.dart';
import '../../nucleo/tema/tema.dart';
import '../../nucleo/widgets/arranque_animado.dart';
import '../../nucleo/widgets/botones.dart';
import 'registro_pasos.dart';

/// 09 · Bienvenida: cuatro láminas que avanzan solas, como historias.
///
/// Los botones están siempre abajo, así que nadie tiene que ver todas para
/// entrar. Tocar a la derecha adelanta y a la izquierda regresa; deslizar
/// también funciona.
class BienvenidaPagina extends StatefulWidget {
  const BienvenidaPagina({super.key});

  /// Tiempo que se queda cada lámina antes de pasar a la siguiente.
  static const porLamina = Duration(milliseconds: 4800);

  @override
  State<BienvenidaPagina> createState() => _BienvenidaPaginaState();
}

class _BienvenidaPaginaState extends State<BienvenidaPagina>
    with SingleTickerProviderStateMixin {
  static const _total = 4;

  final _paginas = PageController();
  late final AnimationController _reloj = AnimationController(
    vsync: this,
    duration: BienvenidaPagina.porLamina,
  )..addStatusListener(_alTerminarLamina);
  int _actual = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Con «Reducir movimiento» no avanza sola
    final quieto = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (quieto) return;
    // Mientras el logo del splash viene volando, las láminas esperan
    if (DestinoLogo.enVuelo.value) {
      DestinoLogo.enVuelo.addListener(_alAterrizar);
    } else if (!_reloj.isAnimating && _actual < _total - 1) {
      _reloj.forward(from: 0);
    }
  }

  void _alAterrizar() {
    if (DestinoLogo.enVuelo.value) return;
    DestinoLogo.enVuelo.removeListener(_alAterrizar);
    if (mounted && _actual == 0) _reloj.forward(from: 0);
  }

  @override
  void dispose() {
    DestinoLogo.enVuelo.removeListener(_alAterrizar);
    _reloj.dispose();
    _paginas.dispose();
    super.dispose();
  }

  void _alTerminarLamina(AnimationStatus s) {
    if (s != AnimationStatus.completed) return;
    if (_actual < _total - 1) _ir(_actual + 1);
  }

  void _ir(int pagina) {
    if (pagina < 0 || pagina >= _total) return;
    _paginas.animateToPage(
      pagina,
      duration: const Duration(milliseconds: 520),
      curve: const Cubic(0.2, 0.8, 0.2, 1),
    );
  }

  void _alCambiar(int pagina) {
    setState(() => _actual = pagina);
    // En la última se queda quieta: es la que tiene sentido dejar a la vista
    if (pagina < _total - 1) {
      _reloj.forward(from: 0);
    } else {
      _reloj.value = 1;
    }
  }

  /// Pausa las láminas mientras está en otra pantalla y sigue al volver.
  Future<void> _abrir(Widget pagina) async {
    _reloj.stop();
    await Navigator.of(context).push(rutaRegistro<void>(pagina));
    if (mounted && _actual < _total - 1) _reloj.forward();
  }

  void _crear() => _abrir(const PasosRegistro());

  void _entrar() => _abrir(const PasosRegistro(entrar: true));

  @override
  Widget build(BuildContext context) {
    final laminas = <Widget>[
      StreamBuilder<Municipio?>(
        stream: context.read<Repositorio>().municipio(),
        builder: (_, s) => _LaminaMunicipio(
          controlador: _paginas,
          nombre: s.data?.nombre ?? '',
          estado: s.data?.estado ?? '',
        ),
      ),
      _Lamina(
        controlador: _paginas,
        indice: 1,
        ilustracion: const _Resumen(),
        titulo: 'Agua, basura y avisos, a la hora',
        detalle:
            'Sabe cuándo vuelve el agua, por dónde va el camión y qué pasa '
            'en tu calle.',
      ),
      _Lamina(
        controlador: _paginas,
        indice: 2,
        ilustracion: const _Fichas([
          (
            LucideIcons.siren,
            'Protección Civil',
            'Calor de 38 °C esta tarde',
            Colores.aviso,
          ),
          (LucideIcons.construction, 'Aviso', 'Cierre en calle Hidalgo', null),
        ]),
        titulo: 'Solo lo de tu colonia',
        detalle:
            'Cortes, cierres y alertas de Protección Civil, sin enterarte '
            'tarde.',
      ),
      _Lamina(
        controlador: _paginas,
        indice: 3,
        ilustracion: const _Seguimiento(),
        titulo: 'Reporta y ve el avance',
        detalle:
            'Un bache, una fuga o una lámpara: toma la foto y sigue cada '
            'paso hasta que se resuelva.',
      ),
    ];

    return Scaffold(
      backgroundColor: Colores.fondoTarjeta,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
              child: AnimatedBuilder(
                animation: _reloj,
                builder: (_, _) => Row(
                  children: [
                    for (var i = 0; i < _total; i++) ...[
                      if (i > 0) const SizedBox(width: 5),
                      Expanded(
                        child: _Segmento(
                          lleno: i < _actual
                              ? 1
                              : i == _actual
                              ? _reloj.value
                              : 0,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                // Como en historias: derecha adelanta, izquierda regresa
                onTapUp: (d) {
                  final ancho = MediaQuery.sizeOf(context).width;
                  _ir(
                    d.localPosition.dx > ancho * 0.35
                        ? _actual + 1
                        : _actual - 1,
                  );
                },
                child: PageView(
                  controller: _paginas,
                  onPageChanged: _alCambiar,
                  children: laminas,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              child: Column(
                children: [
                  BotonPrimario(texto: 'Crear mi cuenta', alPresionar: _crear),
                  const SizedBox(height: 8),
                  BotonTexto(texto: 'Ya tengo cuenta', alPresionar: _entrar),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Segmento extends StatelessWidget {
  const _Segmento({required this.lleno});
  final double lleno;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(2),
    child: SizedBox(
      height: 3,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: Colores.borde),
          FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: lleno.clamp(0, 1),
            child: ColoredBox(color: Colores.textoPrimario),
          ),
        ],
      ),
    ),
  );
}

/// Una lámina: ilustración arriba, texto abajo. La ilustración se desplaza
/// más lento que el texto al deslizar (paralaje).
class _Lamina extends StatelessWidget {
  const _Lamina({
    required this.controlador,
    required this.indice,
    required this.ilustracion,
    required this.titulo,
    this.detalle,
  });

  final PageController controlador;
  final int indice;
  final Widget ilustracion;
  final String titulo;
  final String? detalle;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controlador,
    builder: (context, _) {
      final pagina =
          controlador.hasClients && controlador.position.haveDimensions
          ? controlador.page ?? indice.toDouble()
          : indice.toDouble();
      final d = (pagina - indice).clamp(-1.0, 1.0);
      final ancho = MediaQuery.sizeOf(context).width;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Transform.translate(
                // Va a la mitad de velocidad que la página
                offset: Offset(d * ancho * 0.5, 0),
                child: Opacity(
                  opacity: (1 - d.abs() * 1.2).clamp(0, 1),
                  child: Center(child: ilustracion),
                ),
              ),
            ),
            Text(titulo, style: Tipografia.tituloPantalla),
            if (detalle != null) ...[
              const SizedBox(height: 10),
              Text(
                detalle!,
                style: Tipografia.cuerpoNormal.copyWith(
                  color: Colores.textoSecundario,
                ),
              ),
            ],
            const SizedBox(height: 12),
          ],
        ),
      );
    },
  );
}

/// Primera lámina: el logo del municipio, su nombre y para qué sirve.
///
/// El logo es el destino del splash: aquí se registra su lugar en pantalla
/// y se esconde mientras el del splash viene volando (ver ArranqueAnimado).
/// Los textos entran cuando el logo aterriza.
class _LaminaMunicipio extends StatefulWidget {
  const _LaminaMunicipio({
    required this.controlador,
    required this.nombre,
    required this.estado,
  });

  final PageController controlador;
  final String nombre;
  final String estado;

  static const tamLogo = 104.0;

  @override
  State<_LaminaMunicipio> createState() => _LaminaMunicipioState();
}

class _LaminaMunicipioState extends State<_LaminaMunicipio> {
  final _llave = GlobalKey();

  @override
  void initState() {
    super.initState();
    if (DestinoLogo.enVuelo.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _registrar());
    }
  }

  void _registrar() {
    final caja = _llave.currentContext?.findRenderObject() as RenderBox?;
    if (!mounted || caja == null || !caja.hasSize) return;
    DestinoLogo.rect.value = caja.localToGlobal(Offset.zero) & caja.size;
  }

  @override
  void dispose() {
    DestinoLogo.rect.value = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lugar = [
      if (widget.estado.isNotEmpty) widget.estado,
      'con Nodex',
    ].join(' · ');
    return ValueListenableBuilder<bool>(
      valueListenable: DestinoLogo.enVuelo,
      builder: (context, volando, _) => AnimatedBuilder(
        animation: widget.controlador,
        builder: (context, _) {
          final c = widget.controlador;
          final pagina = c.hasClients && c.position.haveDimensions
              ? c.page ?? 0
              : 0.0;
          final d = pagina.clamp(-1.0, 1.0);
          final ancho = MediaQuery.sizeOf(context).width;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Transform.translate(
                    offset: Offset(d * ancho * 0.5, 0),
                    child: Opacity(
                      opacity: (1 - d.abs() * 1.2).clamp(0, 1),
                      child: Center(
                        child: Opacity(
                          // El del splash está encima hasta que aterriza
                          opacity: volando ? 0 : 1,
                          child: KeyedSubtree(
                            key: _llave,
                            child: const LogoMunicipio(
                              tam: _LaminaMunicipio.tamLogo,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                _Entrar(
                  listo: !volando,
                  indice: 0,
                  child: Text(widget.nombre, style: Tipografia.display),
                ),
                const SizedBox(height: 2),
                _Entrar(
                  listo: !volando,
                  indice: 1,
                  child: Text(
                    lugar,
                    style: Tipografia.cuerpo.copyWith(
                      color: Colores.textoSecundario,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                _Entrar(
                  listo: !volando,
                  indice: 2,
                  child: Text(
                    'Lo que pasa en tu colonia, antes de que te afecte.',
                    style: Tipografia.titulo.copyWith(
                      color: Colores.textoSecundario,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Sube y aparece cuando [listo], escalonado por [indice].
class _Entrar extends StatelessWidget {
  const _Entrar({
    required this.listo,
    required this.indice,
    required this.child,
  });

  final bool listo;
  final int indice;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: listo ? 1 : 0),
    duration: Duration(milliseconds: 460 + 70 * indice),
    curve: Interval(
      0.14 * indice / (1 + 0.15 * indice),
      1,
      curve: const Cubic(0.16, 1, 0.3, 1),
    ),
    builder: (_, t, hijo) => Opacity(
      opacity: t.clamp(0, 1),
      child: Transform.translate(offset: Offset(0, 14 * (1 - t)), child: hijo),
    ),
    child: child,
  );
}

/// Segunda lámina: un vistazo a Inicio. Una notificación cae de arriba,
/// luego el agua, basura y alerta, y el camión avanzando por las calles.
class _Resumen extends StatelessWidget {
  const _Resumen();

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return SizedBox(
      width: 300,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // La notificación, como llega al teléfono
          Aparecer(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colores.fondoTarjeta,
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      width: 32,
                      height: 32,
                      color: Colores.fondoSutil,
                      padding: const EdgeInsets.all(4),
                      child: const LogoMunicipio(tam: 24),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Ya hay agua en tu colonia',
                          style: Tipografia.subtitulo,
                        ),
                        Text(
                          'Volvió a las 14:00 · ahora',
                          style: Tipografia.micro,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Aparecer(
                  indice: 2,
                  child: Container(
                    height: 132,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: primary,
                      borderRadius: BorderRadius.circular(Medidas.radioTarjeta),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          LucideIcons.droplet,
                          size: 18,
                          color: Colores.textoInverso,
                        ),
                        const Spacer(),
                        Text(
                          'AGUA',
                          style: Tipografia.etiqueta.copyWith(
                            color: Colores.textoInverso.withValues(alpha: 0.75),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Hoy, 14:00',
                          style: Tipografia.titulo.copyWith(
                            color: Colores.textoInverso,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  children: [
                    Aparecer(
                      indice: 3,
                      child: _Mini(
                        icono: LucideIcons.truck,
                        kicker: 'Basura',
                        texto: 'Mañana 7:00',
                        color: primary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Aparecer(
                      indice: 4,
                      child: _Mini(
                        icono: LucideIcons.siren,
                        kicker: 'Alerta',
                        texto: 'Calor 38 °C',
                        color: Colores.aviso,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Aparecer(indice: 5, child: _CamionEnVivo()),
        ],
      ),
    );
  }
}

class _Mini extends StatelessWidget {
  const _Mini({
    required this.icono,
    required this.kicker,
    required this.texto,
    required this.color,
  });

  final IconData icono;
  final String kicker;
  final String texto;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    height: 61,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: BoxDecoration(
      color: Colores.fondoSutil,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Row(
      children: [
        Icon(icono, size: 17, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                kicker.toUpperCase(),
                style: Tipografia.etiqueta.copyWith(color: color),
              ),
              Text(
                texto,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Tipografia.subtitulo,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// El camión de la basura avanzando por las calles hasta la tuya.
class _CamionEnVivo extends StatelessWidget {
  const _CamionEnVivo();

  static const _calles = ['Juárez', 'Hidalgo', 'Morelos', 'Tu calle'];

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: Colores.fondoSutil,
        borderRadius: BorderRadius.circular(Medidas.radioTarjeta),
      ),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 3400),
        curve: Curves.easeInOutCubic,
        builder: (context, t, _) {
          final minutos = (12 - 8 * t).round();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: Colores.exito,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'CAMIÓN EN VIVO',
                    style: Tipografia.etiqueta.copyWith(color: primary),
                  ),
                  const Spacer(),
                  Text('$minutos min', style: Tipografia.subtitulo),
                ],
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, c) {
                  final ancho = c.maxWidth;
                  return SizedBox(
                    height: 34,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned(
                          left: 4,
                          right: 4,
                          top: 9,
                          child: Container(height: 3, color: Colores.borde),
                        ),
                        Positioned(
                          left: 4,
                          top: 9,
                          child: Container(
                            height: 3,
                            width: (ancho - 8) * (0.08 + 0.6 * t),
                            color: primary,
                          ),
                        ),
                        for (var i = 0; i < _calles.length; i++)
                          Positioned(
                            left:
                                (ancho - 8) * i / (_calles.length - 1) -
                                (i == 0
                                    ? 0
                                    : i == _calles.length - 1
                                    ? 46
                                    : 22),
                            top: 18,
                            child: SizedBox(
                              width: 52,
                              child: Text(
                                _calles[i],
                                textAlign: i == 0
                                    ? TextAlign.left
                                    : i == _calles.length - 1
                                    ? TextAlign.right
                                    : TextAlign.center,
                                style: Tipografia.micro.copyWith(
                                  color: i == _calles.length - 1
                                      ? Colores.textoPrimario
                                      : null,
                                ),
                              ),
                            ),
                          ),
                        Positioned(
                          left: (ancho - 8) * (0.08 + 0.6 * t) - 6,
                          top: 0,
                          child: Container(
                            width: 20,
                            height: 20,
                            decoration: BoxDecoration(
                              color: primary,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colores.fondoTarjeta,
                                width: 2,
                              ),
                            ),
                            child: const Icon(
                              LucideIcons.truck,
                              size: 10,
                              color: Colores.textoInverso,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Fichas de ejemplo, como se ven en Inicio. Entran escalonadas.
class _Fichas extends StatelessWidget {
  const _Fichas(this.fichas);

  /// (ícono, encabezado, texto, color de acento)
  final List<(IconData, String, String, Color?)> fichas;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 0; i < fichas.length; i++) ...[
        if (i > 0) const SizedBox(height: 12),
        Aparecer(
          indice: i * 2,
          child: Transform.rotate(
            // Ligeramente torcidas para que no parezca formulario
            angle: i.isOdd ? 0.025 : -0.015,
            child: _Ficha(
              icono: fichas[i].$1,
              kicker: fichas[i].$2,
              texto: fichas[i].$3,
              acento: fichas[i].$4,
            ),
          ),
        ),
      ],
    ],
  );
}

class _Ficha extends StatelessWidget {
  const _Ficha({
    required this.icono,
    required this.kicker,
    required this.texto,
    this.acento,
  });

  final IconData icono;
  final String kicker;
  final String texto;
  final Color? acento;

  @override
  Widget build(BuildContext context) {
    final color = acento ?? Theme.of(context).colorScheme.primary;
    return Container(
      width: 280,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colores.fondoSutil,
        borderRadius: BorderRadius.circular(Medidas.radioTarjeta),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icono, size: 20, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  kicker.toUpperCase(),
                  style: Tipografia.etiqueta.copyWith(color: color),
                ),
                const SizedBox(height: 3),
                Text(texto, style: Tipografia.subtitulo),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Un reporte avanzando: la barra se llena sola, paso por paso.
class _Seguimiento extends StatelessWidget {
  const _Seguimiento();

  static const _pasos = ['Recibido', 'En camino', 'Resuelto'];

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Aparecer(
      child: Container(
        width: 280,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colores.fondoSutil,
          borderRadius: BorderRadius.circular(Medidas.radioTarjeta),
        ),
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 2600),
          curve: Curves.easeInOutCubic,
          builder: (context, t, _) {
            final paso = (t * 2.999).floor();
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(LucideIcons.camera, size: 17, color: primary),
                    const SizedBox(width: 8),
                    Text(
                      'BACHE · TEO-1042',
                      style: Tipografia.etiqueta.copyWith(color: primary),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text('Calle Morelos 18', style: Tipografia.subtitulo),
                const SizedBox(height: 2),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: Text(
                    _pasos[paso],
                    key: ValueKey(paso),
                    style: Tipografia.micro,
                  ),
                ),
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: 0.12 + 0.88 * t,
                    minHeight: 6,
                    color: paso == 2 ? Colores.exito : primary,
                    backgroundColor: Colores.borde,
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
