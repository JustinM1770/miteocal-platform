import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../datos/modelos/agua.dart';
import '../datos/modelos/aviso.dart';
import 'package:latlong2/latlong.dart';

import '../datos/modelos/colonia.dart';
import '../datos/modelos/contenido.dart';
import '../datos/modelos/encuesta.dart';
import '../datos/modelos/municipio.dart';
import '../datos/repositorio.dart';
import '../datos/sesion.dart';
import '../datos/simulador_camion.dart';
import '../navegacion/modulos.dart';
import '../navegacion/pestanas.dart';
import '../nucleo/animacion/movimiento.dart';
import '../nucleo/tema/tema.dart';
import '../nucleo/widgets/bento.dart';
import '../nucleo/widgets/shimmer_placeholders.dart';
import 'avisos/avisos_pagina.dart';
import 'comercio/destacados.dart';
import 'elegir_colonia_pagina.dart';
import 'inicio/widgets/banner_alerta.dart';
import 'inicio/widgets/hero_agua.dart';
import 'inicio/widgets/tarjeta_encuesta.dart';
import 'inicio/widgets/tarjeta_sin_agua.dart';
import 'inicio/widgets/tarjetas_hoy.dart';
import 'familia/tarjeta_familia.dart';
import 'perfil/avatar.dart';
import 'perfil/perfil_pagina.dart';

/// 01 · Inicio (Figma «01 · Inicio — Bento»): agua, basura y corte, cierres
/// cerca, escuelas y accesos directos. Solo los cuatro servicios del reto.
class InicioPagina extends StatefulWidget {
  const InicioPagina({super.key});

  @override
  State<InicioPagina> createState() => _InicioPaginaState();
}

class _InicioPaginaState extends State<InicioPagina> {
  late final Repositorio _repo = context.read<Repositorio>();
  late final Stream<Municipio?> _municipio = _repo.municipio();
  Stream<EstadoAgua?>? _agua;
  String? _aguaDe;
  StreamSubscription<List<Aviso>>? _subAvisos;
  List<Aviso> _avisos = const [];
  final Stream<EstadoCamion> _camion = SimuladorCamion.enVivo();
  List<Colonia> _colonias = const [];

  // Cada servicio decide dónde va: si hay algo que avisar, tarjeta; si no,
  // una línea en «Sin novedad»
  AsyncSnapshot<RutaBasura?> _ruta = const AsyncSnapshot.waiting();
  String? _rutaDe;
  AsyncSnapshot<List<CorteProgramado>> _cortes = const AsyncSnapshot.waiting();
  AsyncSnapshot<List<Cierre>> _cierres = const AsyncSnapshot.waiting();
  Comercio? _patrocinado;
  List<Encuesta> _encuestas = const [];
  AsyncSnapshot<(List<Escuela>, List<AvisoEscolar>)> _escuelas =
      const AsyncSnapshot.waiting();

  Future<void> _cargar<T>(
    Future<T> futuro,
    void Function(AsyncSnapshot<T>) poner,
  ) async {
    AsyncSnapshot<T> r;
    try {
      r = AsyncSnapshot.withData(ConnectionState.done, await futuro);
    } catch (e) {
      debugPrint('Inicio: $e');
      r = AsyncSnapshot.withError(ConnectionState.done, e);
    }
    if (mounted) setState(() => poner(r));
  }

  @override
  void dispose() {
    _subAvisos?.cancel();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _subAvisos = _repo.avisos().listen((l) {
      if (mounted) setState(() => _avisos = l);
    }, onError: (Object e) => debugPrint('Inicio avisos: $e'));
    _repo.colonias().then((c) {
      if (mounted) setState(() => _colonias = c);
    });
    _cargar(_repo.cortesProgramados(), (r) => _cortes = r);
    _cargar(
      _repo.destacados(),
      (r) => _patrocinado = enTurno(
        r.data ?? const [],
        DateTime.now(),
      ).firstOrNull,
    );
    _cargar(_repo.cierres(), (r) => _cierres = r);
    _cargar(_repo.encuestas(), (r) => _encuestas = r.data ?? const []);
    _cargar(
      (_repo.escuelas(), _repo.avisosEscolares()).wait,
      (r) => _escuelas = r,
    );
  }

  void _abrir(Modulo m, Municipio? municipio, Colonia? colonia) {
    final perfil = context.read<Sesion>().perfil;
    abrirModulo(
      context,
      m,
      municipio: municipio,
      colonia: colonia,
      perfil: perfil,
      alReportarBasura: () {
        Navigator.of(context).pop();
        context.read<Pestanas>().ir(Pestanas.servicios);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final perfil = context.watch<Sesion>().perfil;
    final colonia = _colonias
        .where((c) => c.id == perfil?.coloniaId)
        .firstOrNull;
    final coloniaId = colonia?.id ?? perfil?.coloniaId;
    // El agua que ve el vecino es la de su colonia y su pozo
    if (_agua == null || (colonia != null && colonia.id != _aguaDe)) {
      _aguaDe = colonia?.id;
      _agua = _repo.aguaDeHoy(colonia: colonia);
    }
    if (coloniaId != null && coloniaId != _rutaDe) {
      _rutaDe = coloniaId;
      _cargar(_repo.rutaBasura(coloniaId), (r) {
        // Si cambió de colonia mientras cargaba, esta ya no es su ruta
        if (coloniaId == _rutaDe) _ruta = r;
      });
    }
    final primary = Theme.of(context).colorScheme.primary;

    return StreamBuilder<Municipio?>(
      stream: _municipio,
      builder: (context, snapM) {
        final municipio = snapM.data;
        bool activo(Modulo m) => municipio?.tieneModulo(m.clave) ?? true;
        void abrir(Modulo m) => _abrir(m, municipio, colonia);

        // La tarjeta con minutos solo cuando hay GPS del camión; una ruta
        // de calendario se queda en la línea tranquila («Hoy pasa»)
        final pasaHoy =
            _ruta.data?.enVivo == true && _ruta.data?.minutos != null;
        final hoy = DateUtils.dateOnly(DateTime.now());
        final corte = (_cortes.data ?? const <CorteProgramado>[])
            .where((c) => !c.fecha.isBefore(hoy))
            .firstOrNull;
        // Solo los vigentes, del más cercano a la colonia del vecino
        final cierres = Cierre.vigentesCercanos(
          _cierres.data ?? const <Cierre>[],
          colonia != null && colonia.tieneCentro
              ? LatLng(colonia.lat!, colonia.lng!)
              : null,
        );
        final escuelas = _escuelas.data?.$1 ?? const <Escuela>[];
        final avisosEscolares = [
          ...(_escuelas.data?.$2 ?? const <AvisoEscolar>[]),
        ]..sort((a, b) => b.fecha.compareTo(a.fecha));

        // Sin dato no se afirma que todo está bien
        Tranquilo linea(
          Modulo m,
          IconData icono,
          String nombre,
          AsyncSnapshot<Object?> s,
          String estado,
        ) => Tranquilo(
          icono,
          nombre,
          s.hasError ? 'No disponible' : estado,
          () => abrir(m),
          color: _colorDe(m),
        );
        bool listo(AsyncSnapshot<Object?> s) =>
            s.connectionState == ConnectionState.done;
        final tranquilos = [
          if (activo(Modulo.basura) && listo(_ruta) && !pasaHoy)
            linea(
              Modulo.basura,
              LucideIcons.truck,
              'Basura',
              _ruta,
              // No es «todo en orden»: falta que el municipio cargue la ruta
              _ruta.data == null
                  ? 'Ruta pendiente'
                  : _ruta.data!.minutos != null
                  ? 'Hoy pasa el camión'
                  : _proximoDia(_ruta.data!.dias),
            ),
          if (activo(Modulo.agua) && listo(_cortes) && corte == null)
            linea(
              Modulo.agua,
              LucideIcons.calendar,
              'Agua',
              _cortes,
              'Sin cortes',
            ),
          if (activo(Modulo.cierres) && listo(_cierres) && cierres.isEmpty)
            linea(
              Modulo.cierres,
              LucideIcons.trafficCone,
              'Cierres',
              _cierres,
              'Ninguno',
            ),
          if (activo(Modulo.escuelas) &&
              listo(_escuelas) &&
              avisosEscolares.isEmpty)
            linea(
              Modulo.escuelas,
              LucideIcons.graduationCap,
              'Escuelas',
              _escuelas,
              'Sin avisos',
            ),
        ];
        final misAvisos = _avisos
            .where((a) => a.esPara(colonia?.nombre, pozoVecino: colonia?.pozo))
            .toList();
        // Los demás ya tienen su lugar en esta pantalla
        final otros = [
          if (municipio != null)
            for (final m in const [Modulo.feria, Modulo.paisanos])
              if (municipio.tieneModulo(m.clave)) m,
        ];

        return SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              14,
              8,
              14,
              110 + MediaQuery.paddingOf(context).bottom,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: escalonar([
                // ── Encabezado
                Padding(
                  padding: const EdgeInsets.fromLTRB(0, 6, 0, 16),
                  child: Row(
                    children: [
                      if (perfil != null) ...[
                        Avatar(
                          perfil.iniciales,
                          alTocar: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const PerfilPagina(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Un nombre largo se achica en vez de partirse
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                perfil != null
                                    ? 'Hola, ${perfil.nombreCorto}'
                                    : (municipio?.nombre ?? ''),
                                style: Tipografia.display,
                              ),
                            ),
                            const SizedBox(height: 4),
                            GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const ElegirColoniaPagina(),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    LucideIcons.mapPin,
                                    size: 14,
                                    color: Colores.textoSecundario,
                                  ),
                                  const SizedBox(width: 5),
                                  Flexible(
                                    child: Text(
                                      [
                                        if (perfil?.direccion.isNotEmpty ??
                                            false)
                                          perfil!.direccion,
                                        // «Zaragoza 45, Centro · Centro»: no se
                                        // repite la colonia si ya va en la dirección.
                                        if (colonia != null &&
                                            !(perfil?.direccion ?? '')
                                                .toLowerCase()
                                                .contains(
                                                  _coloniaCorta(
                                                    colonia,
                                                  ).toLowerCase(),
                                                ))
                                          _coloniaCorta(colonia),
                                      ].join(' · '),
                                      style: Tipografia.leyenda,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      BotonCirculo(
                        LucideIcons.bell,
                        punto: misAvisos.isNotEmpty,
                        alTocar: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => AvisosPagina(
                              colonia: colonia?.nombre,
                              pozo: colonia?.pozo,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // ── Protección Civil (solo si hay alerta)
                BannerAlerta(
                  alertas: [
                    for (final a in misAvisos)
                      if (a.esAlerta) a,
                  ],
                ),

                // ── Paisano: mandarle algo a la familia
                if ((perfil?.vivoFuera ?? false) && activo(Modulo.paisanos))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: TarjetaFamilia(municipio: municipio?.nombre ?? ''),
                  ),

                // ── Agua
                if (activo(Modulo.agua))
                  StreamBuilder<EstadoAgua?>(
                    stream: _agua,
                    builder: (context, s) {
                      if (s.connectionState == ConnectionState.waiting &&
                          !s.hasData) {
                        return const ShimmerHeroAgua();
                      }
                      final e = s.data;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          HeroAgua(
                            estado: e,
                            color: primary,
                            colonia: colonia,
                            alDetalle: () =>
                                _abrir(Modulo.agua, municipio, colonia),
                          ),
                          // Sin colonia no se sabe de qué pozo es el aviso
                          if (colonia != null)
                            TarjetaSinAgua(
                              key: ValueKey('sin-agua-${colonia.id}'),
                              coloniaId: colonia.id,
                              coloniaNombre: colonia.nombre,
                              municipioYaSabe:
                                  e != null && !e.activo && !e.sinDato,
                            ),
                        ],
                      );
                    },
                  ),

                // ── Lo que pasa hoy o viene
                if (activo(Modulo.basura) && pasaHoy) ...[
                  const SizedBox(height: 10),
                  TarjetaCamion(
                    estado: _camion,
                    alTocar: () => abrir(Modulo.basura),
                  ),
                ],
                if (activo(Modulo.agua) && corte != null) ...[
                  const SizedBox(height: 10),
                  TarjetaCorte(
                    dia: DateUtils.isSameDay(corte.fecha, hoy)
                        ? 'Hoy'
                        : '${_dias[corte.fecha.weekday - 1]} ${corte.fecha.day}',
                    horario: corte.horario,
                    motivo: corte.titulo,
                    alTocar: () => abrir(Modulo.agua),
                  ),
                ],

                // ── Cierres cerca
                if (activo(Modulo.cierres) && cierres.isNotEmpty)
                  Builder(
                    builder: (context) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TituloBento(
                            'Cerca de ti',
                            accion: 'Ver mapa',
                            alTocar: () =>
                                _abrir(Modulo.cierres, municipio, colonia),
                          ),
                          Bento(
                            relleno: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 4,
                            ),
                            alTocar: () =>
                                _abrir(Modulo.cierres, municipio, colonia),
                            child: Column(
                              children: [
                                for (final (i, c) in cierres.take(2).indexed)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                    decoration: BoxDecoration(
                                      border: i == 0
                                          ? null
                                          : Border(
                                              top: BorderSide(
                                                color: Colores.borde,
                                              ),
                                            ),
                                    ),
                                    child: Row(
                                      children: [
                                        Burbuja.tinte(
                                          LucideIcons.trafficCone,
                                          Colores.marcaNaranja,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                c.calle,
                                                style: Tipografia.cuerpo,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                [c.detalle, c.vigencia]
                                                    .where((x) => x.isNotEmpty)
                                                    .join(' · '),
                                                style: Tipografia.leyenda
                                                    .copyWith(fontSize: 12),
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (c.distanciaM != null) ...[
                                          const SizedBox(width: 8),
                                          Text(
                                            c.distanciaM! >= 1000
                                                ? '${(c.distanciaM! / 1000).toStringAsFixed(1)} km'
                                                : '${c.distanciaM} m',
                                            style: Tipografia.etiqueta.copyWith(
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),

                // ── Escuelas
                if (activo(Modulo.escuelas) && avisosEscolares.isNotEmpty)
                  Builder(
                    builder: (context) {
                      final avisos = avisosEscolares;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TituloBento(
                            'Tus escuelas',
                            accion: 'Gestionar',
                            alTocar: () =>
                                _abrir(Modulo.escuelas, municipio, colonia),
                          ),
                          IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (final (i, a)
                                    in avisos.take(2).indexed) ...[
                                  if (i > 0) const SizedBox(width: 10),
                                  Expanded(
                                    child: _AvisoEscuela(
                                      aviso: a,
                                      escuela:
                                          escuelas
                                              .where((e) => e.id == a.escuelaId)
                                              .firstOrNull
                                              ?.nombre ??
                                          '',
                                      alTocar: () => _abrir(
                                        Modulo.escuelas,
                                        municipio,
                                        colonia,
                                      ),
                                    ),
                                  ),
                                ],
                                if (avisos.length == 1)
                                  const Expanded(child: SizedBox.shrink()),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),

                // ── Feria, paisanos y lo que se contrate después
                if (otros.isNotEmpty) ...[
                  const TituloBento('Tu municipio'),
                  _Modulos(modulos: otros, alAbrir: abrir),
                ],

                // ── Lo que está en orden, en chico
                if (tranquilos.isNotEmpty) ...[
                  TituloBento(
                    tranquilos.any((t) => t.estado == 'No disponible')
                        ? 'Otros servicios'
                        : 'Sin novedad',
                  ),
                  SinNovedad(tranquilos),
                ],

                // ── La encuesta abierta (una a la vez)
                if (_encuestas
                        .where((e) => e.esPara(colonia?.nombre))
                        .firstOrNull
                    case final e?) ...[
                  const SizedBox(height: 10),
                  TarjetaEncuesta(
                    key: ValueKey(e.id),
                    encuesta: e,
                    colonia: colonia?.nombre,
                  ),
                ],

                // ── Un solo negocio destacado, y solo si alguno paga
                if ((municipio?.tieneModulo('comercio') ?? false) &&
                    _patrocinado != null) ...[
                  const SizedBox(height: 10),
                  TarjetaPatrocinada(_patrocinado!),
                ],

                const SizedBox(height: 10),
                _Reportar(
                  alTocar: () =>
                      context.read<Pestanas>().ir(Pestanas.servicios),
                ),
              ]),
            ),
          ),
        );
      },
    );
  }
}

const _dias = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];

/// "Pasa mañana", "Pasa el jueves"
String _proximoDia(List<int> dias) {
  const nombres = [
    'lunes',
    'martes',
    'miércoles',
    'jueves',
    'viernes',
    'sábado',
    'domingo',
  ];
  final hoy = fechaMunicipio().weekday;
  for (var i = 1; i <= 7; i++) {
    final d = (hoy + i - 1) % 7 + 1;
    if (dias.contains(d)) {
      return i == 1 ? 'Pasa mañana' : 'Pasa el ${nombres[d - 1]}';
    }
  }
  return 'Hoy no pasa';
}

class _AvisoEscuela extends StatelessWidget {
  const _AvisoEscuela({
    required this.aviso,
    required this.escuela,
    required this.alTocar,
  });
  final AvisoEscolar aviso;
  final String escuela;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final (texto, color) = switch (aviso.tipo) {
      TipoAvisoEscolar.suspension => ('Suspensión', Colores.peligro),
      TipoAvisoEscolar.examen => ('Examen', Colores.aviso),
      TipoAvisoEscolar.aviso => ('Aviso', Colores.textoSecundario),
    };
    return Bento(
      alTocar: alTocar,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Burbuja.tinte(LucideIcons.graduationCap, Colores.marcaCarmin),
              const Spacer(),
              Text(
                haceTiempo(aviso.fecha).replaceFirst('hace ', 'Hace '),
                style: Tipografia.micro,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Punto(color, tam: 6),
              const SizedBox(width: 5),
              Flexible(child: Kicker(texto, color: color)),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            escuela,
            style: Tipografia.cuerpo.copyWith(
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            aviso.texto,
            style: Tipografia.leyenda.copyWith(fontSize: 12),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

/// La acción de Inicio: avisar de una falla.
class _Reportar extends StatelessWidget {
  const _Reportar({required this.alTocar});
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Bento(
      color: primary,
      alTocar: alTocar,
      child: Row(
        children: [
          Burbuja(
            LucideIcons.triangleAlert,
            fondo: Colores.textoInverso,
            color: primary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Reportar una falla',
              style: Tipografia.cuerpo.copyWith(
                color: Colores.textoInverso,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const Icon(
            LucideIcons.arrowUpRight,
            size: 16,
            color: Colores.textoInverso,
          ),
        ],
      ),
    );
  }
}

/// Carrusel de los módulos contratados por el municipio. Caben tres a lo
/// ancho, repartidos de orilla a orilla; si hay más, se deslizan. Cada
/// tarjeta trae un dato en vivo de su módulo.
class _Modulos extends StatefulWidget {
  const _Modulos({required this.modulos, required this.alAbrir});

  final List<Modulo> modulos;
  final ValueChanged<Modulo> alAbrir;

  @override
  State<_Modulos> createState() => _ModulosState();
}

class _ModulosState extends State<_Modulos> {
  static const _separacion = 10.0;
  final _datos = <Modulo, Future<(String, bool)?>>{};

  static const _meses = [
    'ene',
    'feb',
    'mar',
    'abr',
    'may',
    'jun',
    'jul',
    'ago',
    'sep',
    'oct',
    'nov',
    'dic',
  ];

  /// (texto, enVivo). null si no hay nada que decir.
  Future<(String, bool)?> _dato(Modulo m) async {
    final repo = context.read<Repositorio>();
    try {
      switch (m) {
        case Modulo.feria:
          final hoy = DateUtils.dateOnly(DateTime.now());
          final eventos = [...await repo.eventosFeria()]
            ..sort((a, b) => a.fecha.compareTo(b.fecha));
          final deHoy = eventos.where((e) => DateUtils.isSameDay(e.fecha, hoy));
          if (deHoy.isNotEmpty) {
            final e = deHoy.last;
            return (
              'Hoy: ${e.artista.isNotEmpty ? e.artista : e.titulo}',
              true,
            );
          }
          final prox = eventos.where((e) => e.fecha.isAfter(hoy));
          if (prox.isEmpty) {
            if (eventos.isEmpty) return ('Ver programa', false);
            final fin = eventos.last.fecha;
            return ('Terminó el ${fin.day} ${_meses[fin.month - 1]}', false);
          }
          final f = prox.first.fecha;
          return ('Inicia ${f.day} ${_meses[f.month - 1]}', false);
        case Modulo.paisanos:
          final t = await repo.transmisionEnVivo();
          if (t != null && t.enVivo) return ('Transmisión en vivo', true);
          final c = await repo.comunidadPaisana();
          return c == null ? null : ('${c.conectados} conectados', false);
        case Modulo.agua ||
            Modulo.basura ||
            Modulo.cierres ||
            Modulo.escuelas ||
            Modulo.tramites:
          return null; // tienen su propio lugar en Inicio
      }
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        // Inicio ya trae su margen lateral
        final util = c.maxWidth;
        // Uno o dos llenan el ancho; de tres en adelante se deslizan
        final columnas = widget.modulos.length.clamp(1, 3);
        final ancho = (util - _separacion * (columnas - 1)) / columnas;
        return SizedBox(
          height: 128,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.zero,
            itemCount: widget.modulos.length,
            separatorBuilder: (_, _) => const SizedBox(width: _separacion),
            itemBuilder: (context, i) {
              final m = widget.modulos[i];
              final dato = _datos.putIfAbsent(m, () => _dato(m));
              return SizedBox(
                width: ancho,
                child: _TarjetaModulo(
                  modulo: m,
                  dato: dato,
                  alTocar: () => widget.alAbrir(m),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _TarjetaModulo extends StatelessWidget {
  const _TarjetaModulo({
    required this.modulo,
    required this.dato,
    required this.alTocar,
  });

  final Modulo modulo;
  final Future<(String, bool)?> dato;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Material(
      color: Colores.fondoTarjeta,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Medidas.radioTarjeta),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(Medidas.radioTarjeta),
        onTap: alTocar,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Burbuja.tinte(modulo.icono, _colorDe(modulo), tam: 34),
                  const Spacer(),
                  Icon(
                    LucideIcons.arrowUpRight,
                    size: 15,
                    color: Colores.textoSecundario,
                  ),
                ],
              ),
              const Spacer(),
              Text(
                modulo.nombre,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Tipografia.cuerpo.copyWith(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 3),
              FutureBuilder<(String, bool)?>(
                future: dato,
                builder: (context, snap) {
                  final d = snap.data;
                  if (d == null) {
                    return Text(' ', style: Tipografia.micro);
                  }
                  final (texto, enVivo) = d;
                  return Row(
                    children: [
                      if (enVivo) ...[
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 5),
                      ],
                      Flexible(
                        child: Text(
                          texto,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Tipografia.micro.copyWith(
                            color: enVivo ? primary : Colores.textoSecundario,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Color de la paleta de la administración para cada módulo
Color _colorDe(Modulo m) => switch (m) {
  Modulo.agua => Colores.marcaAzul,
  Modulo.basura => Colores.marcaVerde,
  Modulo.cierres => Colores.marcaNaranja,
  Modulo.escuelas => Colores.marcaCarmin,
  Modulo.feria => Colores.marcaRojo,
  Modulo.paisanos => Colores.marcaLima,
  Modulo.tramites => Colores.marcaCarmin,
};

String _coloniaCorta(Colonia c) => c.nombre.replaceFirst('Teocaltiche ', '');
