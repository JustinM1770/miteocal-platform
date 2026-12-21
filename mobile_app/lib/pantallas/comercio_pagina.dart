import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../datos/modelos/contenido.dart';
import '../datos/modelos/propuesta.dart';
import '../datos/repositorio.dart';
import '../nucleo/animacion/movimiento.dart';
import '../nucleo/servicios/favoritos.dart';
import '../nucleo/tema/tema.dart';
import '../nucleo/widgets/boton_favorito.dart';
import '../nucleo/widgets/comunes.dart';
import '../nucleo/widgets/shimmer_placeholders.dart';
import 'comercio/anuncio_pagina.dart';
import 'comercio/destacados.dart';
import 'comercio/negocio_pagina.dart';
import 'inicio/widgets/carrusel_noticias.dart' show haceCuanto;
import 'pedidos/pide_a_domicilio.dart';
import 'publicar/publicar_pagina.dart';

/// 03 · Comercio y Empleo
class ComercioPagina extends StatefulWidget {
  const ComercioPagina({super.key});

  @override
  State<ComercioPagina> createState() => _ComercioPaginaState();
}

class _ComercioPaginaState extends State<ComercioPagina> {
  late final Repositorio _repo = context.read<Repositorio>();
  final _buscar = TextEditingController();
  List<Comercio> _comercios = const [];
  LeySeca _ley = LeySeca.ninguna;
  bool _cargando = true;
  String _filtro = 'Todos';

  static const _categorias = [
    'Todos',
    'Restaurantes',
    'Servicios',
    'Salud',
    'Tiendas',
  ];

  /// Cambia para que las secciones vuelvan a pedir sus datos.
  int _vuelta = 0;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      _comercios = await _repo.comercios();
      _ley = await _repo.leySeca();
    } catch (e) {
      debugPrint('Comercio: $e');
    }
    if (mounted) setState(() => _cargando = false);
  }

  Future<void> _actualizar() async {
    await _cargar();
    if (mounted) setState(() => _vuelta++);
  }

  void _publicar(TipoPropuesta t) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => PublicarPagina(t)));

  @override
  void dispose() {
    _buscar.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _buscar.text.trim().toLowerCase();
    final visibles = _comercios
        .where((c) => _filtro == 'Todos' || c.categoria == _filtro)
        .where(
          (c) =>
              q.isEmpty ||
              '${c.nombre} ${c.categoria} ${c.direccion}'
                  .toLowerCase()
                  .contains(q),
        )
        .toList();
    final destacados = _comercios.where((c) => c.destacado).toList();

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: _actualizar,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          // En iPhone la barra de pestañas flota sobre el contenido
          padding: EdgeInsets.only(
            top: 12,
            bottom: 24 + MediaQuery.paddingOf(context).bottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const EncabezadoPestana(
                titulo: 'Comercio',
                leyenda: 'Negocios, empleo y clasificados',
              ),
              const SizedBox(height: 20),
              Lateral(
                child: TextField(
                  controller: _buscar,
                  onChanged: (_) => setState(() {}),
                  style: Tipografia.leyenda.copyWith(
                    color: Colores.textoPrimario,
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: 'Buscar negocio o servicio',
                    hintStyle: Tipografia.leyenda,
                    prefixIcon: Icon(
                      LucideIcons.search,
                      size: 18,
                      color: Colores.textoSecundario,
                    ),
                    filled: true,
                    fillColor: Colores.fondoSutil,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              if (_ley.activa) ...[
                const SizedBox(height: 12),
                Aparecer(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: Colores.avisoSuave,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          LucideIcons.wineOff,
                          size: 16,
                          color: Colores.aviso,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${_ley.texto}. No se venden bebidas alcohólicas.',
                            style: Tipografia.leyenda.copyWith(
                              color: Colores.textoPrimario,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              // Pedir en línea: lo primero para quien abre sin buscar
              if (q.isEmpty && _filtro == 'Todos') ...[
                const SizedBox(height: 20),
                PideADomicilio(key: ValueKey('pedidos-$_vuelta')),
              ],
              // Quien busca o filtra quiere resultados, no anuncios
              if (destacados.isNotEmpty && q.isEmpty && _filtro == 'Todos') ...[
                const SizedBox(height: 20),
                Aparecer(child: CarruselDestacados(destacados)),
              ],
              const SizedBox(height: 20),
              FiltroChips(
                opciones: _categorias,
                elegida: _filtro,
                alElegir: (f) => setState(() => _filtro = f),
              ),
              const SizedBox(height: 20),
              if (_cargando)
                const Lateral(child: ShimmerLista(cantidad: 3, alto: 110))
              else if (visibles.isEmpty)
                Vacio(
                  texto: q.isEmpty
                      ? 'Todavía no hay negocios registrados en esta categoría.'
                      : 'Ningún negocio coincide con "$q".',
                )
              else
                Lateral(
                  child: Column(
                    children: [
                      for (final (i, c) in visibles.indexed) ...[
                        if (i > 0) const SizedBox(height: 14),
                        TarjetaComercio(comercio: c),
                      ],
                    ],
                  ),
                ),
              const SizedBox(height: 14),
              Lateral(
                child: _TuNegocio(
                  alTocar: () => _publicar(TipoPropuesta.negocio),
                ),
              ),
              const SizedBox(height: 20),
              Cargar<List<Vacante>>(
                key: ValueKey('vacantes-$_vuelta'),
                futuro: _repo.vacantes,
                builder: (context, vacantes) => _Seccion(
                  titulo: 'Bolsa de trabajo',
                  accion: 'Publicar vacante',
                  alPublicar: () => _publicar(TipoPropuesta.vacante),
                  vacio: 'Sin vacantes por ahora.',
                  hijos: [
                    for (final v in vacantes ?? const <Vacante>[])
                      _TarjetaVacante(vacante: v),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Cargar<List<Clasificado>>(
                key: ValueKey('clasificados-$_vuelta'),
                futuro: _repo.clasificados,
                builder: (context, clasificados) => _Seccion(
                  titulo: 'Clasificados',
                  accion: 'Publicar gratis',
                  alPublicar: () => _publicar(TipoPropuesta.clasificado),
                  vacio: 'Sin clasificados por ahora.',
                  hijos: [
                    for (final c in clasificados ?? const <Clasificado>[])
                      _TarjetaClasificado(clasificado: c),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Invitación a registrar un negocio, al final del directorio.
class _TuNegocio extends StatelessWidget {
  const _TuNegocio({required this.alTocar});
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) => TarjetaBorde(
    radio: Medidas.radioModulo,
    alTocar: alTocar,
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('¿Tienes un negocio?', style: Tipografia.cuerpo),
              const SizedBox(height: 2),
              Text(
                'Regístralo gratis o destácalo con tienda en línea.',
                style: Tipografia.micro,
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Icon(LucideIcons.plus, size: 20, color: Colores.textoPrimario),
      ],
    ),
  );
}

class _Seccion extends StatelessWidget {
  const _Seccion({
    required this.titulo,
    required this.accion,
    required this.alPublicar,
    required this.vacio,
    required this.hijos,
  });

  final String titulo;
  final String accion;
  final VoidCallback alPublicar;
  final String vacio;
  final List<Widget> hijos;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TituloSeccion(titulo: titulo, accion: accion, alTocar: alPublicar),
        const SizedBox(height: 14),
        if (hijos.isEmpty)
          Vacio(texto: vacio)
        else
          Lateral(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, h) in hijos.indexed) ...[
                  if (i > 0) const SizedBox(height: 10),
                  h,
                ],
              ],
            ),
          ),
      ],
    );
  }
}

/// Tarjeta de negocio con foto, calificacion y WhatsApp.
class TarjetaComercio extends StatelessWidget {
  const TarjetaComercio({
    super.key,
    required this.comercio,
    this.enlazada = true,
  });

  final Comercio comercio;

  /// Abre la página del negocio al tocarla (false dentro de esa página).
  final bool enlazada;

  static Color fondoCategoria(String categoria) => switch (categoria) {
    'Salud' => Colores.exitoSuave,
    'Restaurantes' => Colores.avisoSuave,
    'Servicios' => Colores.soft,
    _ => Colores.oscuro ? const Color(0xFF2A2236) : const Color(0xFFF3EEFC),
  };

  @override
  Widget build(BuildContext context) {
    final c = comercio;
    final detalle = [
      c.direccion,
      c.categoria,
    ].where((x) => x.isNotEmpty).join(' · ');
    return TarjetaBorde(
      relleno: const EdgeInsets.all(14),
      radio: Medidas.radioModulo,
      alTocar: enlazada
          ? () => Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => NegocioPagina(c)))
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: fondoCategoria(c.categoria),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  iconoCategoria(c.categoria),
                  size: 24,
                  color: Colores.textoSecundario.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.nombre,
                      style: Tipografia.cuerpo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Text(
                          c.abierto ? 'Abierto' : 'Cerrado',
                          style: Tipografia.micro.copyWith(
                            color: c.abierto
                                ? Colores.exito
                                : Colores.textoSecundario,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (c.calificacion > 0) ...[
                          Text('  ·  ', style: Tipografia.micro),
                          const Icon(
                            Icons.star_rounded,
                            size: 15,
                            color: Color(0xFFF5A524),
                          ),
                          const SizedBox(width: 2),
                          Text(
                            c.calificacion.toStringAsFixed(1),
                            style: Tipografia.micro.copyWith(
                              color: Colores.textoPrimario,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Flexible(
                            child: Text(
                              ' (${c.resenas})',
                              style: Tipografia.micro,
                              maxLines: 1,
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (detalle.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        detalle,
                        style: Tipografia.micro,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                children: [
                  BotonFavorito(TipoFavorito.negocio, c.id),
                  if (enlazada) ...[
                    const SizedBox(height: 2),
                    BotonWhatsApp(
                      numero: c.whatsapp,
                      mensaje: 'Hola, te encontré en Nodex.',
                      compacto: true,
                    ),
                  ],
                ],
              ),
            ],
          ),
          // En la página del negocio sí va el botón grande: ahí es la acción principal.
          if (!enlazada) ...[
            const SizedBox(height: 14),
            BotonWhatsApp(
              numero: c.whatsapp,
              mensaje: 'Hola, te encontré en Nodex.',
            ),
          ],
        ],
      ),
    );
  }

  static IconData iconoCategoria(String categoria) => switch (categoria) {
    'Salud' => LucideIcons.pill,
    'Restaurantes' => LucideIcons.utensils,
    'Servicios' => LucideIcons.wrench,
    _ => LucideIcons.store,
  };
}

class _TarjetaVacante extends StatelessWidget {
  const _TarjetaVacante({required this.vacante});

  final Vacante vacante;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return TarjetaBorde(
      relleno: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      alTocar: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => AnuncioPagina.vacante(vacante)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(vacante.puesto, style: Tipografia.cuerpo),
          const SizedBox(height: 2),
          Text(vacante.empresa, style: Tipografia.micro),
          const SizedBox(height: 9),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (vacante.jornada.isNotEmpty)
                Pastilla(
                  texto: vacante.jornada,
                  fondo: Colores.fondoSutil,
                  color: Colores.textoSecundario,
                  radio: 7,
                ),
              if (vacante.sueldo.isNotEmpty)
                Pastilla(
                  texto: vacante.sueldo,
                  fondo: Colores.soft,
                  color: primary,
                  radio: 7,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TarjetaClasificado extends StatelessWidget {
  const _TarjetaClasificado({required this.clasificado});

  final Clasificado clasificado;

  @override
  Widget build(BuildContext context) {
    final c = clasificado;
    final icono = switch (c.categoria) {
      'Vehículo' => LucideIcons.car,
      'Inmueble' => LucideIcons.house,
      'Servicio' => LucideIcons.wrench,
      _ => LucideIcons.tag,
    };
    return TarjetaBorde(
      relleno: const EdgeInsets.fromLTRB(12, 12, 14, 12),
      alTocar: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => AnuncioPagina.clasificado(c)),
      ),
      child: Row(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: Colores.fondoSutil,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icono, size: 24, color: Colores.textoSecundario),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.titulo, style: Tipografia.subtitulo),
                const SizedBox(height: 4),
                if (c.precio.isNotEmpty)
                  Text(
                    c.precio,
                    style: Tipografia.cuerpo.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                const SizedBox(height: 4),
                Text(
                  '${c.categoria} · ${haceCuanto(c.publicado)}',
                  style: Tipografia.micro,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
