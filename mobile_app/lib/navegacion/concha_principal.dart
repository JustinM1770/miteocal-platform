import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../datos/modelos/colonia.dart';
import '../datos/repositorio.dart';
import '../datos/repositorio_demo.dart';
import '../datos/repositorio_firestore.dart';
import '../datos/sesion.dart';
import '../datos/simulador_camion.dart';
import '../nucleo/animacion/movimiento.dart';
import '../nucleo/servicios/conexion.dart';
import '../nucleo/servicios/notificaciones.dart';
import '../nucleo/servicios/push.dart';
import '../nucleo/servicios/widgets_inicio.dart';
import '../pantallas/avisos/aviso_pagina.dart';

import '../nucleo/tema/tema.dart';
import '../nucleo/widgets/vidrio.dart';
import '../nucleo/widgets/comunes.dart';
import '../pantallas/comercio_pagina.dart';
import '../pantallas/inicio_pagina.dart';
import '../pantallas/noticias_pagina.dart';
import '../pantallas/perfil/mis_reportes_pagina.dart';
import '../pantallas/servicios_pagina.dart';
import 'pestanas.dart';

/// Pestañas: Inicio, Noticias, Comercio y Servicios, en una píldora
/// flotante (Figma «01 · Inicio — Bento»). La activa muestra su nombre.
class ConchaPrincipal extends StatefulWidget {
  const ConchaPrincipal({super.key});

  @override
  State<ConchaPrincipal> createState() => _ConchaPrincipalState();
}

class _ConchaPrincipalState extends State<ConchaPrincipal> {
  static const _paginas = <Widget>[
    InicioPagina(),
    NoticiasPagina(),
    ComercioPagina(),
    ServiciosPagina(),
  ];

  /// (etiqueta, ícono, índice de la página)
  static const _destinos = <(String, IconData, int)>[
    ('Inicio', LucideIcons.house, Pestanas.inicio),
    ('Noticias', LucideIcons.newspaper, Pestanas.noticias),
    ('Comercio', LucideIcons.shoppingBag, Pestanas.comercio),
    ('Servicios', LucideIcons.layoutGrid, Pestanas.servicios),
  ];

  StreamSubscription<String>? _toques;
  StreamSubscription<Map<String, dynamic>>? _toquesPush;
  StreamSubscription<EstadoCamion>? _camion;
  int? _ultimoMinuto;

  @override
  void initState() {
    super.initState();
    _arrancarAvisos();
    _sesion.addListener(_siCambiaColonia);
  }

  late final Sesion _sesion = context.read<Sesion>();
  String? _coloniaEscuchada;

  /// Los avisos se filtran por colonia: al cambiarla hay que volver a escuchar
  void _siCambiaColonia() {
    final id = _sesion.perfil?.coloniaId;
    if (id != null && id != _coloniaEscuchada) _escucharAvisos();
  }

  Future<void> _escucharAvisos() async {
    final repo = context.read<Repositorio>();
    final coloniaId = _coloniaEscuchada = _sesion.perfil?.coloniaId;
    final colonias = await repo.colonias().catchError((_) => <Colonia>[]);
    if (!mounted || coloniaId != _coloniaEscuchada) return;
    final suya = colonias.where((c) => c.id == coloniaId).firstOrNull;
    // Una sola consulta de avisos para las notificaciones y los widgets
    final avisos = repo.avisos().asBroadcastStream(
      // Sin nadie escuchando se detiene la consulta periódica
      onCancel: (s) => s.cancel(),
    );
    unawaited(WidgetsInicio.instancia.escuchar(repo, avisos, suya));
    // Push con la app cerrada (solo con Firebase de verdad)
    final perfil = _sesion.perfil;
    if (repo is RepositorioFirestore && perfil != null) {
      unawaited(
        Push.instancia.registrar(
          perfil: perfil,
          municipioId: repo.id,
          coloniaNombre: suya?.nombre,
          silenciados: Notificaciones.instancia.silenciados,
        ),
      );
    }
    await Notificaciones.instancia.escuchar(
      avisos,
      suya?.nombre,
      pozo: suya?.pozo.isEmpty ?? true ? null : suya!.pozo,
    );
  }

  /// Notificaciones locales de los avisos de la colonia del vecino
  Future<void> _arrancarAvisos() async {
    final repo = context.read<Repositorio>();
    final n = Notificaciones.instancia;
    await n.iniciar();
    // Si ya pasó por la pantalla de permisos, respeta lo que eligió ahí
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool('permisos_vistos') != true) await n.pedirPermiso();
    if (!mounted) return;
    await _escucharAvisos();
    if (!mounted) return;
    await n.escucharReportes(repo.misReportes());
    if (!mounted) {
      n.detener();
      return;
    }
    // Aviso 5 minutos antes de que pase el camión (una vez por vuelta).
    // Solo con el simulador del modo demo: sin GPS real no hay minutos que
    // avisar y un «ya viene» inventado haría salir al vecino en balde.
    if (repo is! RepositorioDemo) return _escucharToques(n);
    _camion = SimuladorCamion.enVivo().listen((e) {
      if (_ultimoMinuto != null && _ultimoMinuto! > 5 && e.minutos == 5) {
        n.camionCerca(e.horaLlegada, e.calle);
      }
      _ultimoMinuto = e.minutos;
    });
    _escucharToques(n);
  }

  void _escucharToques(Notificaciones n) {
    // Tocar una push: reporte → Mis reportes; aviso → su página (si ya llegó
    // por la consulta en vivo; si no, basta con abrir la app)
    _toquesPush = Push.instancia.toques.listen((d) {
      final id = '${d['id'] ?? ''}';
      if (id.isEmpty) return;
      n.tocar(
        d['origen'] == 'reportes' ? '${Notificaciones.prefijoReporte}$id' : id,
      );
    });
    _toques = n.toques.listen((id) {
      if (id.startsWith(Notificaciones.prefijoReporte)) {
        llaveNavegador.currentState?.push(
          MaterialPageRoute(builder: (_) => const MisReportesPagina()),
        );
        return;
      }
      final aviso = n.aviso(id);
      if (aviso == null) return;
      llaveNavegador.currentState?.push(
        MaterialPageRoute(builder: (_) => AvisoPagina(aviso: aviso)),
      );
    });
  }

  @override
  void dispose() {
    _sesion.removeListener(_siCambiaColonia);
    _toques?.cancel();
    _toquesPush?.cancel();
    _camion?.cancel();
    Notificaciones.instancia.detener();
    WidgetsInicio.instancia.detener();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pestanas = context.watch<Pestanas>();
    return Scaffold(
      backgroundColor: Colores.fondoPantalla,
      extendBody: true,
      body: VeloSuperior(
        child: IndexedStack(index: pestanas.actual, children: _paginas),
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const _SinConexion(),
          _PildoraPestanas(
            actual: pestanas.actual,
            destinos: _destinos,
            alElegir: pestanas.ir,
          ),
        ],
      ),
    );
  }
}

/// Sin señal: una pastilla sobre las pestañas que entra y sale con resorte.
/// La app sigue mostrando lo último que tenía guardado.
class _SinConexion extends StatelessWidget {
  const _SinConexion();

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: Conexion.instancia.enLinea,
    // Con los datos de ejemplo no hace falta internet
    builder: (_, enLinea, _) => AnimatedSize(
      duration: const Duration(milliseconds: 380),
      curve: curvaResorte,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        transitionBuilder: (hijo, a) => FadeTransition(
          opacity: a,
          child: SlideTransition(
            position: Tween(
              begin: const Offset(0, 0.4),
              end: Offset.zero,
            ).animate(a),
            child: hijo,
          ),
        ),
        child: enLinea || context.read<Repositorio>() is RepositorioDemo
            ? const SizedBox(width: double.infinity)
            : Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Semantics(
                  liveRegion: true,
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
                          LucideIcons.wifiOff,
                          size: 15,
                          color: Colores.textoInverso,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Sin conexión · ves lo último guardado',
                          style: Tipografia.subtitulo.copyWith(
                            color: Colores.textoInverso,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    ),
  );
}

/// Píldora flotante: la pestaña activa en sólido con su nombre; las demás,
/// solo el ícono. En iPhone el fondo es liquid glass; en Android, translúcido
/// con desenfoque.
class _PildoraPestanas extends StatelessWidget {
  const _PildoraPestanas({
    required this.actual,
    required this.destinos,
    required this.alElegir,
  });

  final int actual;
  final List<(String, IconData, int)> destinos;
  final ValueChanged<int> alElegir;

  @override
  Widget build(BuildContext context) {
    final fila = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (etiqueta, icono, indice) in destinos)
          Semantics(
            button: true,
            selected: indice == actual,
            label: etiqueta,
            child: GestureDetector(
              onTap: () => alElegir(indice),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: EdgeInsets.symmetric(
                  horizontal: indice == actual ? 18 : 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: indice == actual
                      ? Colores.fondoInverso
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  children: [
                    Icon(
                      icono,
                      size: 20,
                      color: indice == actual
                          ? Colores.textoInverso
                          : Colores.textoPrimario,
                    ),
                    if (indice == actual) ...[
                      const SizedBox(width: 8),
                      Text(
                        etiqueta,
                        style: Tipografia.cuerpo.copyWith(
                          color: Colores.textoInverso,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
      ],
    );

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (usaVidrio(context))
            GlassContainer(
              useOwnLayer: true,
              quality: GlassQuality.premium,
              shape: const LiquidRoundedSuperellipse(borderRadius: 99),
              settings: ajustesCanto(
                Colores.fondoTarjeta.withValues(alpha: 0.3),
              ),
              padding: const EdgeInsets.all(6),
              child: fila,
            )
          else
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colores.fondoTarjeta.withValues(alpha: 0.78),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: Colores.fondoTarjeta),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x1A0E1116),
                        blurRadius: 24,
                        offset: Offset(0, 8),
                      ),
                    ],
                  ),
                  child: fila,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
