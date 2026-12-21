import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../datos/modelos/pedido.dart';
import '../../datos/modelos/regalo.dart' show pesos;
import '../../nucleo/servicios/hapticos.dart';
import '../../nucleo/servicios/pedidos.dart';
import '../../nucleo/tema/tema.dart';
import '../../nucleo/widgets/botones.dart';
import '../../nucleo/widgets/pantalla_fija.dart';
import 'carrito_pagina.dart';

String _hora(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// Agrega al carrito lo de [p] que todavía se puede pedir y lo abre.
/// Regresa cuántos productos ya no están.
Future<int> pedirOtraVez(BuildContext context, Pedido p) async {
  final c = Carrito.instancia..vaciar();
  var faltan = 0;
  for (final l in p.lineas) {
    final actual = p.tienda.producto(l.producto.id);
    if (actual == null || !actual.disponible) {
      faltan++;
      continue;
    }
    c.agregar(
      p.tienda,
      Linea(
        producto: actual,
        cantidad: l.cantidad,
        eleccion: l.eleccion,
        nota: l.nota,
      ),
    );
  }
  if (!c.vacio && context.mounted) {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const CarritoPagina()));
  }
  return faltan;
}

/// Seguimiento del pedido. En la demo avanza solo (ver [Pedido.pasoDemo]).
class PedidoPagina extends StatefulWidget {
  const PedidoPagina({super.key, required this.pedido});

  final Pedido pedido;

  @override
  State<PedidoPagina> createState() => _PedidoPaginaState();
}

class _PedidoPaginaState extends State<PedidoPagina> {
  Timer? _reloj;
  late EstadoPedido _estado = p.estadoEn(DateTime.now());

  Pedido get p => widget.pedido;
  bool get _listo => _estado == EstadoPedido.entregado;
  bool get _recoger => p.entrega == Entrega.recoger;

  @override
  void initState() {
    super.initState();
    if (!_listo) {
      _reloj = Timer.periodic(const Duration(seconds: 1), (_) {
        final e = p.estadoEn(DateTime.now());
        if (e == _estado) return;
        setState(() => _estado = e);
        if (_listo) {
          Hapticos.exito();
          _reloj?.cancel();
        } else {
          Hapticos.ligero();
        }
      });
    }
  }

  @override
  void dispose() {
    _reloj?.cancel();
    super.dispose();
  }

  String get _titulo => switch (_estado) {
    EstadoPedido.recibido => 'Mandamos tu pedido a ${p.tienda.nombre}',
    EstadoPedido.aceptado => '${p.tienda.nombre} aceptó tu pedido',
    EstadoPedido.preparando => 'Están preparando tu pedido',
    EstadoPedido.enCamino => 'Tu pedido va en camino',
    EstadoPedido.entregado =>
      _recoger ? 'Tu pedido está listo, pasa por él' : '¡Llegó tu pedido!',
  };

  String _paso(EstadoPedido e) => switch (e) {
    EstadoPedido.recibido => 'Pedido enviado',
    EstadoPedido.aceptado => 'Aceptado por el negocio',
    EstadoPedido.preparando => 'Preparando',
    EstadoPedido.enCamino => 'En camino a ${p.direccion}',
    EstadoPedido.entregado => _recoger ? 'Listo para recoger' : 'Entregado',
  };

  Future<void> _llamar() async {
    final tel = p.tienda.telefono;
    if (tel == null) return;
    await launchUrl(Uri.parse('tel:$tel'));
  }

  Future<void> _otraVez() async {
    final faltan = await pedirOtraVez(context, p);
    if (faltan > 0 && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            faltan == 1
                ? 'Una cosa ya no está disponible hoy.'
                : '$faltan cosas ya no están disponibles hoy.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return PantallaFija(
      titulo: 'Tu pedido',
      subtitulo: '${p.tienda.nombre} · ${_hora(p.creadoEn)}',
      margen: Medidas.margenLateral,
      pie: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_listo)
              BotonPrimario(
                texto: 'Pedir otra vez',
                icono: LucideIcons.rotateCcw,
                alPresionar: _otraVez,
              ),
            if (p.tienda.telefono != null)
              BotonTexto(
                texto: 'Llamar a ${p.tienda.nombre}',
                alPresionar: _llamar,
              ),
          ],
        ),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          Medidas.margenLateral,
          14,
          Medidas.margenLateral,
          24,
        ),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: _listo
                    ? Colores.exitoSuave
                    : primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                _listo
                    ? (_recoger
                          ? 'LISTO'
                          : 'ENTREGADO · ${_hora(p.horaDe(_estado))}')
                    : _estado.etiqueta.toUpperCase(),
                style: Tipografia.etiqueta.copyWith(
                  color: _listo ? Colores.exito : primary,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            layoutBuilder: (actual, previos) => Stack(
              alignment: Alignment.topLeft,
              children: [...previos, ?actual],
            ),
            child: Text(
              _titulo,
              key: ValueKey(_estado),
              style: Tipografia.tituloPantalla,
            ),
          ),
          if (!_listo) ...[
            const SizedBox(height: 6),
            Text(
              _estado == EstadoPedido.recibido
                  ? 'Si no lo acepta en 10 minutos, se cancela solo y no pagas nada.'
                  : '${_recoger ? 'Listo' : 'Llega'} como a las ${_hora(p.llegaA)}.',
              style: Tipografia.leyenda,
            ),
          ],
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: BoxDecoration(
              color: Colores.fondoTarjeta,
              borderRadius: BorderRadius.circular(Medidas.radioLista),
            ),
            child: Column(
              children: [
                for (final e in p.pasos)
                  Builder(
                    builder: (context) {
                      final hecho = e.index <= _estado.index;
                      return AnimatedOpacity(
                        duration: const Duration(milliseconds: 300),
                        opacity: hecho ? 1 : 0.4,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 300),
                                width: 9,
                                height: 9,
                                decoration: BoxDecoration(
                                  color: hecho ? Colores.exito : Colores.borde,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 12),
                              SizedBox(
                                width: 44,
                                child: Text(
                                  hecho ? _hora(p.horaDe(e)) : '—',
                                  style: Tipografia.etiqueta,
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  _paso(e),
                                  style: Tipografia.cuerpoNormal,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Demo: el pedido avanza en segundos para que lo veas completo.',
            style: Tipografia.micro,
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            decoration: BoxDecoration(
              color: Colores.fondoTarjeta,
              borderRadius: BorderRadius.circular(Medidas.radioLista),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final l in p.lineas)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 28,
                          child: Text(
                            '${l.cantidad}×',
                            style: Tipografia.subtitulo,
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l.producto.nombre,
                                style: Tipografia.cuerpoNormal,
                              ),
                              if (l.detalle.isNotEmpty)
                                Text(l.detalle, style: Tipografia.micro),
                            ],
                          ),
                        ),
                        Text(pesos(l.total), style: Tipografia.cuerpoNormal),
                      ],
                    ),
                  ),
                Divider(height: 14, color: Colores.borde),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${p.pago.etiqueta}${p.envio > 0 ? ' · envío ${pesos(p.envio)}' : ''}',
                        style: Tipografia.micro,
                      ),
                    ),
                    Text('Total ${pesos(p.total)}', style: Tipografia.cuerpo),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
