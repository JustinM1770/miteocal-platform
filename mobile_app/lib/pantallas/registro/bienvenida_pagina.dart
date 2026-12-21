import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../datos/modelos/municipio.dart';
import '../../datos/repositorio.dart';
import '../../nucleo/animacion/movimiento.dart';
import '../../nucleo/tema/tema.dart';
import '../../nucleo/widgets/botones.dart';
import 'datos_pagina.dart';
import 'entrar_pagina.dart';
import 'flujo_registro.dart';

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
    if (!quieto && !_reloj.isAnimating && _actual < _total - 1) {
      _reloj.forward(from: 0);
    }
  }

  @override
  void dispose() {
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
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => pagina));
    if (mounted && _actual < _total - 1) _reloj.forward();
  }

  void _crear() => _abrir(DatosPagina(borrador: BorradorRegistro()));

  void _entrar() => _abrir(const EntrarPagina());

  @override
  Widget build(BuildContext context) {
    final nombre = StreamBuilder<Municipio?>(
      stream: context.read<Repositorio>().municipio(),
      builder: (_, s) => Text(
        s.data?.nombre ?? '',
        style: Tipografia.cuerpo.copyWith(color: Colores.textoSecundario),
      ),
    );

    final laminas = <Widget>[
      _Lamina(
        controlador: _paginas,
        indice: 0,
        ilustracion: const _Marca(),
        titulo: 'Lo que pasa en tu colonia, antes de que te afecte.',
        encabezado: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Nodex', style: Tipografia.display),
            const SizedBox(height: 2),
            nombre,
          ],
        ),
      ),
      _Lamina(
        controlador: _paginas,
        indice: 1,
        ilustracion: const _Fichas([
          (LucideIcons.droplet, 'Agua', 'Vuelve hoy a las 14:00', null),
          (LucideIcons.truck, 'Basura', 'Pasa mañana a las 7:00', null),
        ]),
        titulo: 'Agua y basura, a la hora',
        detalle:
            'Sabe cuándo vuelve el agua y a qué hora pasa el camión por '
            'tu calle.',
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
    this.encabezado,
  });

  final PageController controlador;
  final int indice;
  final Widget ilustracion;
  final String titulo;
  final String? detalle;
  final Widget? encabezado;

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
            if (encabezado != null) ...[
              encabezado!,
              const SizedBox(height: 14),
            ],
            Text(
              titulo,
              style: encabezado != null
                  ? Tipografia.titulo.copyWith(color: Colores.textoSecundario)
                  : Tipografia.tituloPantalla,
            ),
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

/// El ícono de la app: aparece con resorte y respira despacio.
class _Marca extends StatefulWidget {
  const _Marca();

  @override
  State<_Marca> createState() => _MarcaState();
}

class _MarcaState extends State<_Marca> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final quieto = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (!quieto && !_c.isAnimating) _c.repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 800),
    curve: curvaResorte,
    builder: (_, t, hijo) => Opacity(
      opacity: t.clamp(0, 1),
      child: Transform.scale(scale: 0.7 + 0.3 * t, child: hijo),
    ),
    child: AnimatedBuilder(
      animation: _c,
      builder: (_, hijo) => Transform.scale(
        scale: 1 + 0.03 * Curves.easeInOut.transform(_c.value),
        child: hijo,
      ),
      child: Container(
        width: 132,
        height: 132,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.18),
              blurRadius: 40,
              offset: const Offset(0, 18),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Image.asset(
          'assets/imagenes/nodex-icono.png',
          semanticLabel: 'Nodex',
        ),
      ),
    ),
  );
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
