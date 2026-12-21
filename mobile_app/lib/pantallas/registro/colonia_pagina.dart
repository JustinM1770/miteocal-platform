import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../datos/modelos/colonia.dart';
import '../../datos/modelos/perfil.dart';
import '../../datos/repositorio.dart';
import '../../datos/sesion.dart';
import '../../nucleo/servicios/ubicacion.dart';
import '../../nucleo/tema/tema.dart';
import '../../nucleo/widgets/botones.dart';
import '../../nucleo/animacion/movimiento.dart';
import '../../nucleo/widgets/campos.dart';
import '../../nucleo/widgets/hoja_colonias.dart';
import '../../nucleo/widgets/mapa.dart';
import 'flujo_registro.dart';
import 'permisos_pagina.dart';
import 'registro_pasos.dart';
import 'ubicacion_pagina.dart';

/// E8 · Tu colonia: el mapa ocupa toda la pantalla y abajo una hoja con la
/// colonia, la dirección (opcional) y «Es mi colonia».
///
/// Si el teléfono ya dio permiso de ubicación se detecta sola; si no, se
/// ofrece «Usar mi ubicación» (abre el ajuste del pin, E8b) o elegirla de la
/// lista. Un paisano fuera del municipio también la elige de la lista.
class ColoniaPagina extends StatefulWidget {
  const ColoniaPagina({super.key, required this.borrador});

  final BorradorRegistro borrador;

  @override
  State<ColoniaPagina> createState() => _ColoniaPaginaState();
}

class _ColoniaPaginaState extends State<ColoniaPagina> {
  List<Colonia> _colonias = const [];
  Colonia? _colonia;
  bool _detectada = false;
  bool _cargando = true;
  bool _guardando = false;

  /// Paisano: sigue la colonia de su familia; sin GPS ni dirección.
  late bool _fuera = widget.borrador.vivoFuera;

  /// Tiene GPS pero cayó lejos de todas las colonias.
  bool _lejos = false;
  late final _direccion = TextEditingController(
    text: widget.borrador.direccion,
  );

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    _direccion.dispose();
    super.dispose();
  }

  Future<void> _cargar() async {
    final colonias = await context.read<Repositorio>().colonias();
    var punto = widget.borrador.punto;
    // Con permiso ya dado, se busca sin preguntar nada (no a un paisano)
    final permitida =
        !_fuera &&
        await Ubicacion.permitida().timeout(
          const Duration(milliseconds: 1500),
          onTimeout: () => false,
        );
    if (punto == null && permitida) {
      punto = await Ubicacion.actual();
      widget.borrador.punto = punto;
    }
    final cercana = punto == null
        ? null
        : Ubicacion.coloniaCercana(punto, colonias);
    if (!mounted) return;
    setState(() {
      _colonias = colonias;
      _colonia = cercana;
      _detectada = cercana != null;
      _lejos = punto != null && cercana == null;
      _cargando = false;
    });
    if (punto != null && cercana != null && _direccion.text.isEmpty) {
      final d = await direccionDe(LatLng(punto.lat, punto.lng));
      if (mounted && d != null && _direccion.text.isEmpty) {
        setState(() => _direccion.text = d);
      }
    }
  }

  Future<void> _ajustar() async {
    final r = await Navigator.of(context).push<UbicacionElegida>(
      rutaRegistro(
        UbicacionPagina(inicio: widget.borrador.punto, colonias: _colonias),
      ),
    );
    if (r == null || !mounted) return;
    widget.borrador.punto = r.punto;
    setState(() {
      if (r.direccion != null) _direccion.text = r.direccion!;
      if (r.colonia != null) {
        _colonia = r.colonia;
        _detectada = true;
      }
    });
    if (r.colonia == null) await _cambiar();
  }

  Future<void> _cambiar() async {
    final elegida = await elegirColonia(
      context,
      colonias: _colonias,
      actualId: _colonia?.id,
    );
    if (elegida != null && mounted) {
      setState(() {
        _colonia = elegida;
        _detectada = false;
      });
    }
  }

  Future<void> _entrar() async {
    final c = _colonia;
    if (c == null) return;
    FocusScope.of(context).unfocus();
    setState(() => _guardando = true);
    final b = widget.borrador
      ..direccion = _fuera ? '' : _direccion.text.trim()
      ..vivoFuera = _fuera;
    await terminarRegistro(
      context,
      Perfil(
        uid: Sesion.nuevoUid(),
        nombre: b.nombre,
        telefono: b.telefono,
        direccion: b.direccion,
        coloniaId: c.id,
        aceptoAvisoEn: b.aceptoAvisoEn,
        vivoFuera: b.vivoFuera,
      ),
    );
    // Si regresó desde los permisos, el botón vuelve a estar disponible
    if (mounted) setState(() => _guardando = false);
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final c = _colonia;
    final p = widget.borrador.punto;
    final centro = c != null && c.tieneCentro
        ? LatLng(c.lat!, c.lng!)
        : p != null
        ? LatLng(p.lat, p.lng)
        : centroMunicipio;
    final arriba = MediaQuery.paddingOf(context).top;
    final alto = MediaQuery.sizeOf(context).height;

    return Scaffold(
      backgroundColor: Colores.fondoSutil,
      body: Column(
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Llega más abajo que la hoja para que no se vea el corte
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: alto,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 500),
                    child: MapaMunicipio(
                      // La clave fuerza a recentrar cuando cambia la colonia
                      key: ValueKey(centro),
                      centro: centro,
                      zoom: c != null ? 15.8 : 14.2,
                      alto: alto,
                      marcadores: [
                        if (c != null || p != null)
                          Marker(
                            point: centro,
                            width: 96,
                            height: 96,
                            child: _Zona(color: primary),
                          ),
                      ],
                      respaldo: _MiniMapa(alto: alto),
                    ),
                  ),
                ),
                Positioned(
                  top: arriba + 8,
                  left: 16,
                  right: 16,
                  child: Row(
                    children: [
                      const BotonVolver(),
                      const SizedBox(width: 14),
                      Expanded(
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(begin: 3, end: c != null ? 4 : 3.5),
                          duration: const Duration(milliseconds: 620),
                          curve: const Cubic(0.2, 0.8, 0.2, 1),
                          builder: (_, v, _) => BarraAvance(
                            valor: v,
                            total: PasosRegistro.totalPasos,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Presionable(
                        alTocar: _cargando ? null : _ajustar,
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: Colores.fondoTarjeta,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            LucideIcons.locateFixed,
                            size: 19,
                            color: primary,
                            semanticLabel: 'Ajustar mi ubicación',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          _Hoja(
            child: AnimatedSize(
              duration: const Duration(milliseconds: 380),
              curve: curvaResorte,
              alignment: Alignment.bottomCenter,
              child: _cargando
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 36),
                      child: Center(
                        child: Text(
                          'Buscando tu colonia…',
                          style: Tipografia.leyenda,
                        ),
                      ),
                    )
                  : c == null
                  ? _sinColonia(primary)
                  : _conColonia(c, primary),
            ),
          ),
        ],
      ),
    );
  }

  void _cambiarModo(bool fuera) => setState(() {
    _fuera = fuera;
    if (fuera) _detectada = false;
  });

  Widget _sinColonia(Color primary) => _fuera
      ? Column(
          key: const ValueKey('fuera'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'DESDE FUERA',
              style: Tipografia.etiqueta.copyWith(color: primary),
            ),
            const SizedBox(height: 6),
            Text(
              '¿De qué colonia es tu familia?',
              style: Tipografia.tituloPantalla,
            ),
            const SizedBox(height: 6),
            Text(
              'Te avisamos de lo que pase allá: el agua, los cierres, las '
              'alertas y las fiestas.',
              style: Tipografia.leyenda,
            ),
            const SizedBox(height: 22),
            BotonPrimario(texto: 'Elegir la colonia', alPresionar: _cambiar),
            const SizedBox(height: 6),
            BotonTexto(
              texto: 'Sí vivo en el municipio',
              alPresionar: () => _cambiarModo(false),
            ),
          ],
        )
      : Column(
          key: const ValueKey('sin'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'TU COLONIA',
              style: Tipografia.etiqueta.copyWith(color: primary),
            ),
            const SizedBox(height: 6),
            Text('¿Dónde vives?', style: Tipografia.tituloPantalla),
            const SizedBox(height: 6),
            Text(
              _lejos
                  ? 'Parece que no estás en el municipio. Si vives fuera, '
                        'sigue la colonia de tu familia.'
                  : 'Así te avisamos solo de lo que pasa en tu zona.',
              style: Tipografia.leyenda,
            ),
            const SizedBox(height: 22),
            BotonPrimario(texto: 'Usar mi ubicación', alPresionar: _ajustar),
            const SizedBox(height: 6),
            BotonTexto(texto: 'Elegir de la lista', alPresionar: _cambiar),
            BotonTexto(
              texto: 'Vivo fuera del municipio',
              alPresionar: () => _cambiarModo(true),
            ),
          ],
        );

  Widget _conColonia(Colonia c, Color primary) => Column(
    key: const ValueKey('con'),
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        _fuera
            ? 'LA COLONIA DE TU FAMILIA'
            : _detectada
            ? 'TU COLONIA · DETECTADA'
            : 'TU COLONIA',
        style: Tipografia.etiqueta.copyWith(color: primary),
      ),
      const SizedBox(height: 6),
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        layoutBuilder: (actual, previos) => Stack(
          alignment: Alignment.centerLeft,
          children: [...previos, ?actual],
        ),
        child: Text(
          c.nombre,
          key: ValueKey(c.id),
          style: Tipografia.tituloPantalla,
        ),
      ),
      const SizedBox(height: 14),
      _Resumen(colonia: c, fuera: _fuera),
      if (!_fuera) ...[
        const SizedBox(height: 14),
        Entrada(
          controlador: _direccion,
          pista: 'Calle y número (opcional)',
          icono: LucideIcons.mapPin,
          capitalizacion: TextCapitalization.sentences,
          autocompletar: const [AutofillHints.streetAddressLine1],
        ),
      ],
      const SizedBox(height: 18),
      BotonPrimario(
        texto: _fuera ? 'Seguir esta colonia' : 'Es mi colonia',
        cargando: _guardando,
        alPresionar: _entrar,
      ),
      const SizedBox(height: 6),
      BotonTexto(texto: 'Elegir otra', alPresionar: _cambiar),
    ],
  );
}

/// Hoja blanca pegada abajo; sube al entrar.
class _Hoja extends StatelessWidget {
  const _Hoja({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 620),
    curve: const Cubic(0.16, 1, 0.3, 1),
    builder: (_, t, hijo) =>
        FractionalTranslation(translation: Offset(0, 1 - t), child: hijo),
    child: Container(
      decoration: BoxDecoration(
        color: Colores.fondoTarjeta,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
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
        24,
        24,
        16 + MediaQuery.paddingOf(context).bottom,
      ),
      child: child,
    ),
  );
}

/// La zona de la colonia: un halo que late despacio alrededor del punto.
class _Zona extends StatefulWidget {
  const _Zona({required this.color});
  final Color color;

  @override
  State<_Zona> createState() => _ZonaState();
}

class _ZonaState extends State<_Zona> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final quieto = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (!quieto && !_c.isAnimating) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, _) {
      final t = Curves.easeOut.transform(_c.value);
      return Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 40 + 56 * t,
            height: 40 + 56 * t,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.color.withValues(alpha: 0.22 * (1 - t)),
            ),
          ),
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.color.withValues(alpha: 0.16),
            ),
          ),
          PuntoMapa(color: widget.color),
        ],
      );
    },
  );
}

class _Resumen extends StatelessWidget {
  const _Resumen({required this.colonia, this.fuera = false});

  final Colonia colonia;
  final bool fuera;

  @override
  Widget build(BuildContext context) {
    final datos = <(IconData, String)>[
      if (colonia.pozo.isNotEmpty)
        (LucideIcons.droplet, 'Te abastece el pozo ${colonia.pozo}'),
      if (colonia.basura.isNotEmpty)
        (LucideIcons.truck, 'Basura: ${colonia.basura.toLowerCase()}'),
      if (colonia.escuelas > 0)
        (
          LucideIcons.graduationCap,
          colonia.escuelas == 1
              ? '1 escuela ${fuera ? 'en la colonia' : 'cerca de tu domicilio'}'
              : '${colonia.escuelas} escuelas '
                    '${fuera ? 'en la colonia' : 'cerca de tu domicilio'}',
        ),
    ];
    if (datos.isEmpty) return const SizedBox.shrink();
    final primary = Theme.of(context).colorScheme.primary;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colores.fondoSutil,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          for (var i = 0; i < datos.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            Row(
              children: [
                Icon(datos[i].$1, size: 19, color: primary),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    datos[i].$2,
                    style: Tipografia.leyenda.copyWith(
                      color: Colores.textoPrimario,
                    ),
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

/// Ilustracion de calles del Figma (no es un mapa real).
class _MiniMapa extends StatelessWidget {
  const _MiniMapa({this.alto = 178});

  final double alto;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final manzana = Colores.oscuro
        ? const Color(0xFF24282E)
        : const Color(0xFFDFE3EA);
    final calle = Colores.oscuro ? const Color(0xFF2E3238) : Colors.white;
    Widget bloque(double h) => Container(
      height: h,
      decoration: BoxDecoration(
        color: manzana,
        borderRadius: BorderRadius.circular(5),
      ),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        height: alto,
        color: Colores.oscuro
            ? const Color(0xFF1B1E23)
            : const Color(0xFFEDEFF3),
        child: Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: 72,
              child: SizedBox(height: 12, child: ColoredBox(color: calle)),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 132,
              child: SizedBox(height: 10, child: ColoredBox(color: calle)),
            ),
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        children: [
                          bloque(48),
                          const SizedBox(height: 32),
                          bloque(28),
                          const SizedBox(height: 30),
                          bloque(16),
                        ],
                      ),
                    ),
                    const SizedBox(width: 36),
                    Expanded(
                      child: Column(
                        children: [
                          bloque(48),
                          const SizedBox(height: 32),
                          bloque(28),
                          const SizedBox(height: 30),
                          bloque(16),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Align(
              alignment: Alignment.center,
              child: SizedBox(
                width: 12,
                height: alto,
                child: ColoredBox(color: calle),
              ),
            ),
            Align(
              alignment: const Alignment(0, -0.13),
              child: Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: primary.withValues(alpha: 0.18),
                ),
                alignment: Alignment.center,
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: primary,
                    border: Border.all(color: Colors.white, width: 3),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
