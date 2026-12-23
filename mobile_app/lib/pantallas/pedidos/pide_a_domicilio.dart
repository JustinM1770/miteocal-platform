import 'pedido_real_pagina.dart';
import 'foto_negocio.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../datos/modelos/pedido.dart';
import '../../datos/modelos/regalo.dart' show pesos;
import '../../datos/repositorio.dart';
import '../../nucleo/animacion/movimiento.dart';
import '../../nucleo/servicios/pedidos.dart';
import '../../nucleo/tema/tema.dart';
import '../../nucleo/widgets/comunes.dart';
import '../../nucleo/widgets/pantalla_fija.dart';
import 'pedido_pagina.dart';
import 'tienda_pagina.dart';

/// En Comercio: los negocios que reciben pedidos desde la app y, si hay
/// uno en curso, el pedido arriba.
class PideADomicilio extends StatefulWidget {
  const PideADomicilio({super.key});

  @override
  State<PideADomicilio> createState() => _PideADomicilioState();
}

class _PideADomicilioState extends State<PideADomicilio> {
  List<Tienda> _tiendas = const [];
  List<Pedido> _pedidos = const [];

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final t = await context.read<Repositorio>().tiendasEnLinea();
      final p = await MisPedidos.instancia.todos(t);
      if (mounted) {
        setState(() {
          _tiendas = t;
          _pedidos = p;
        });
      }
    } catch (e) {
      debugPrint('Pedidos: $e');
    }
  }

  Future<void> _ir(Widget pagina) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => pagina));
    if (mounted) _cargar();
  }

  @override
  Widget build(BuildContext context) {
    if (_tiendas.isEmpty) return const SizedBox.shrink();
    final ahora = DateTime.now();
    final enCurso = _pedidos
        .where((p) => p.estadoEn(ahora) != EstadoPedido.entregado)
        .firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (enCurso != null) ...[
          Lateral(
            child: _EnCurso(
              pedido: enCurso,
              alTocar: () => _ir(paginaDePedido(enCurso)),
            ),
          ),
          const SizedBox(height: 18),
        ],
        TituloSeccion(
          titulo: 'Pide a domicilio',
          accion: _pedidos.isEmpty ? null : 'Mis pedidos',
          alTocar: () => _ir(MisPedidosPagina(pedidos: _pedidos)),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 196,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: Medidas.margenLateral,
            ),
            itemCount: _tiendas.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, i) {
              final t = _tiendas[i];
              return Semantics(
                button: true,
                label: '${t.nombre}, ${t.giro}, ${t.minutos} minutos',
                excludeSemantics: true,
                child: Presionable(
                  radio: Medidas.radioTarjeta,
                  alTocar: () => _ir(TiendaPagina(tienda: t)),
                  child: Container(
                    width: 210,
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: Colores.fondoTarjeta,
                      borderRadius: BorderRadius.circular(Medidas.radioTarjeta),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FotoNegocio(
                          url: fotoDe(t),
                          color: t.color,
                          leyenda: t.giro,
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(6, 10, 6, 0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                t.nombre,
                                style: Tipografia.subtitulo,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${t.minutos}–${t.minutos + 10} min · ${t.envio == 0 ? 'envío gratis' : 'envío ${pesos(t.envio)}'}',
                                style: Tipografia.micro,
                                maxLines: 1,
                              ),
                              if (t.calificacion > 0)
                                Text(
                                  '★ ${t.calificacion.toStringAsFixed(1)}',
                                  style: Tipografia.micro,
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _EnCurso extends StatelessWidget {
  const _EnCurso({required this.pedido, required this.alTocar});

  final Pedido pedido;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final e = pedido.estadoEn(DateTime.now());
    return Presionable(
      radio: Medidas.radioTarjeta,
      alTocar: alTocar,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: primary,
          borderRadius: BorderRadius.circular(Medidas.radioTarjeta),
        ),
        child: Row(
          children: [
            const Icon(LucideIcons.bike, color: Colors.white, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'TU PEDIDO · ${e.etiqueta.toUpperCase()}',
                    style: Tipografia.etiqueta.copyWith(
                      color: Colors.white.withValues(alpha: 0.8),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    pedido.tienda.nombre,
                    style: Tipografia.cuerpo.copyWith(color: Colors.white),
                  ),
                ],
              ),
            ),
            const Icon(LucideIcons.chevronRight, color: Colors.white, size: 18),
          ],
        ),
      ),
    );
  }
}

/// Historial: lo más reciente primero, con «Pedir otra vez».
class MisPedidosPagina extends StatelessWidget {
  const MisPedidosPagina({super.key, required this.pedidos});

  final List<Pedido> pedidos;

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

  @override
  Widget build(BuildContext context) {
    return PantallaFija(
      titulo: 'Mis pedidos',
      margen: Medidas.margenLateral,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(
          Medidas.margenLateral,
          14,
          Medidas.margenLateral,
          40,
        ),
        itemCount: pedidos.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, i) {
          final p = pedidos[i];
          final d = p.creadoEn;
          final listo = p.estadoEn(DateTime.now()) == EstadoPedido.entregado;
          return TarjetaBorde(
            alTocar: () => Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => paginaDePedido(p))),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.tienda.nombre, style: Tipografia.cuerpo),
                      const SizedBox(height: 2),
                      Text(
                        '${d.day} ${_meses[d.month - 1]} · ${p.piezas} ${p.piezas == 1 ? 'cosa' : 'cosas'} · ${pesos(p.total)}',
                        style: Tipografia.micro,
                      ),
                    ],
                  ),
                ),
                if (listo)
                  TextButton(
                    onPressed: () => pedirOtraVez(context, p),
                    child: const Text('Pedir otra vez'),
                  )
                else
                  Pastilla(
                    texto: 'En curso',
                    fondo: Theme.of(
                      context,
                    ).colorScheme.primary.withValues(alpha: 0.12),
                    color: Theme.of(context).colorScheme.primary,
                    radio: 999,
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
