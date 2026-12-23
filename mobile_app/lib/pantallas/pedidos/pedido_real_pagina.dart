import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../datos/modelos/pedido.dart';
import '../../datos/modelos/regalo.dart' show pesos;
import '../../datos/qboard.dart';
import '../../nucleo/servicios/hapticos.dart';
import '../../nucleo/servicios/pedidos.dart';
import '../../nucleo/tema/tema.dart';
import '../../nucleo/widgets/botones.dart';
import '../../nucleo/widgets/pantalla_fija.dart';
import 'pago_tarjeta_pagina.dart';
import 'pedido_pagina.dart';

/// La pantalla del pedido: real (qboard) o de ejemplo.
Widget paginaDePedido(Pedido p, {bool abrirPago = false}) => p.esReal
    ? PedidoRealPagina(pedido: p, abrirPago: abrirPago)
    : PedidoPagina(pedido: p);

String _hora(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

String _dinero(double v) =>
    v == v.roundToDouble() ? pesos(v.round()) : '\$${v.toStringAsFixed(2)}';

/// Seguimiento de un pedido REAL: el estado lo dice el negocio en qboard y
/// se vuelve a preguntar cada pocos segundos.
class PedidoRealPagina extends StatefulWidget {
  const PedidoRealPagina({
    super.key,
    required this.pedido,
    this.abrirPago = false,
  });

  final Pedido pedido;

  /// Recién hecho con tarjeta: abre el formulario de pago de una vez.
  final bool abrirPago;

  @override
  State<PedidoRealPagina> createState() => _PedidoRealPaginaState();
}

class _PedidoRealPaginaState extends State<PedidoRealPagina> {
  Timer? _reloj;
  SeguimientoQboard? _s;
  String? _error;

  Pedido get p => widget.pedido;
  bool get _recoger => p.entrega == Entrega.recoger;

  @override
  void initState() {
    super.initState();
    _consultar().then((_) {
      if (widget.abrirPago && mounted) _pagar();
    });
    _reloj = Timer.periodic(const Duration(seconds: 8), (_) => _consultar());
  }

  @override
  void dispose() {
    _reloj?.cancel();
    super.dispose();
  }

  Future<void> _consultar() async {
    try {
      final s = await seguimientoQboard(p.token!);
      if (!mounted) return;
      final antes = _s;
      if (antes != null && antes.clave != s.clave) {
        s.clave == 'entregado' || s.clave == 'listo'
            ? Hapticos.exito()
            : Hapticos.ligero();
      }
      setState(() {
        _s = s;
        _error = null;
      });
      if (s.terminado) _reloj?.cancel();
    } catch (e) {
      if (mounted && _s == null) setState(() => _error = '$e');
    }
  }

  Future<void> _pagar() async {
    final llave = p.tienda.llaveMercadoPago;
    if (llave == null) return;
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => PagoTarjetaPagina(
          token: p.token!,
          total: _s?.total ?? p.totalReal ?? p.total.toDouble(),
          llavePublica: llave,
          negocio: p.tienda.nombre,
        ),
      ),
    );
    if (ok == true) await _consultar();
  }

  Future<void> _quitar() async {
    final token = p.token;
    if (token != null && !await cancelarSinPagar(token)) {
      // Se pagó mientras tanto: el pedido sigue
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tu pago ya se registró; este pedido sigue en pie.'),
        ),
      );
      await _consultar();
      return;
    }
    await MisPedidos.instancia.quitar(p.id);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _llamar() async {
    final tel = p.tienda.telefono;
    if (tel != null) await launchUrl(Uri.parse('tel:$tel'));
  }

  Future<void> _copiar(String texto, String que) async {
    await Clipboard.setData(ClipboardData(text: texto));
    Hapticos.ligero();
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('$que copiada')));
  }

  String _titulo(SeguimientoQboard s) {
    if (s.pagoPendiente && s.clave == 'pendiente') {
      return 'Falta pagar tu pedido';
    }
    return switch (s.clave) {
      'pendiente' => 'Mandamos tu pedido a ${p.tienda.nombre}',
      'confirmado' => '${p.tienda.nombre} aceptó tu pedido',
      'preparando' => 'Están preparando tu pedido',
      'listo' => 'Tu pedido está listo, pasa por él',
      'en_camino' => 'Tu pedido va en camino',
      'entregado' => _recoger ? '¡Listo! Ya lo recogiste' : '¡Llegó tu pedido!',
      'cancelado' => 'Se canceló tu pedido',
      _ => s.etiqueta,
    };
  }

  /// Los pasos con el «orden» que usa qboard (1 a 5).
  List<(int, String)> get _pasos => [
    (1, 'Pedido recibido'),
    (2, 'Aceptado por el negocio'),
    (3, 'Preparando'),
    (4, _recoger ? 'Listo para recoger' : 'En camino a ${p.direccion}'),
    (5, 'Entregado'),
  ];

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final s = _s;
    final ticket = p.ticket;
    return PantallaFija(
      titulo: 'Tu pedido',
      subtitulo: [
        p.tienda.nombre,
        if (ticket != null && ticket.isNotEmpty) '#$ticket',
        _hora(p.creadoEn),
      ].join(' · '),
      margen: Medidas.margenLateral,
      pie: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (s != null &&
                s.pagoPendiente &&
                s.metodo == 'tarjeta_online' &&
                !s.cancelado)
              BotonPrimario(
                texto: 'Pagar ${_dinero(s.total)} con tarjeta',
                icono: LucideIcons.creditCard,
                alPresionar: _pagar,
              )
            else if (s != null && s.clave == 'entregado')
              BotonPrimario(
                texto: 'Pedir otra vez',
                icono: LucideIcons.rotateCcw,
                alPresionar: () => pedirOtraVez(context, p),
              ),
            // Quedó de antes sin pagar: no se cobró ni le llegó al negocio
            if (s != null &&
                s.pagoPendiente &&
                s.metodo == 'tarjeta_online' &&
                !s.cancelado)
              BotonTexto(texto: 'Ya no lo quiero', alPresionar: _quitar)
            else if (p.tienda.telefono != null)
              BotonTexto(
                texto: 'Llamar a ${p.tienda.nombre}',
                alPresionar: _llamar,
              ),
          ],
        ),
      ),
      child: RefreshIndicator.adaptive(
        onRefresh: _consultar,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            Medidas.margenLateral,
            14,
            Medidas.margenLateral,
            24,
          ),
          children: [
            if (s == null)
              Padding(
                padding: const EdgeInsets.only(top: 40),
                child: Center(
                  child: _error == null
                      ? const CircularProgressIndicator.adaptive()
                      : Text(_error!, style: Tipografia.leyenda),
                ),
              )
            else ...[
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: s.cancelado
                        ? Colores.peligroSuave
                        : s.terminado || s.clave == 'listo'
                        ? Colores.exitoSuave
                        : primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    s.etiqueta.toUpperCase(),
                    style: Tipografia.etiqueta.copyWith(
                      color: s.cancelado
                          ? Colores.peligro
                          : s.terminado || s.clave == 'listo'
                          ? Colores.exito
                          : primary,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(_titulo(s), style: Tipografia.tituloPantalla),
              if (!s.terminado && !s.pagoPendiente) ...[
                const SizedBox(height: 6),
                Text(
                  s.clave == 'pendiente'
                      ? 'Le llegó a ${p.tienda.nombre}. En cuanto lo acepte, lo ves aquí.'
                      : '${_recoger ? 'Listo' : 'Llega'} en unos ${s.minutos} min.',
                  style: Tipografia.leyenda,
                ),
              ],
              if (s.pagoPendiente && !s.cancelado) ...[
                const SizedBox(height: 14),
                _Pago(s: s, alCopiar: _copiar),
              ],
              if (!s.cancelado) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  decoration: BoxDecoration(
                    color: Colores.fondoTarjeta,
                    borderRadius: BorderRadius.circular(Medidas.radioLista),
                  ),
                  child: Column(
                    children: [
                      for (final (orden, texto) in _pasos)
                        Opacity(
                          opacity: orden <= s.orden ? 1 : 0.4,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              children: [
                                Container(
                                  width: 9,
                                  height: 9,
                                  decoration: BoxDecoration(
                                    color: orden <= s.orden
                                        ? Colores.exito
                                        : Colores.borde,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    texto,
                                    style: Tipografia.cuerpoNormal,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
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
                          ],
                        ),
                      ),
                    Divider(height: 14, color: Colores.borde),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            [
                              p.pago.etiqueta,
                              if (s.pagado) 'pagado',
                            ].join(' · '),
                            style: Tipografia.micro,
                          ),
                        ),
                        Text(
                          'Total ${_dinero(s.total)}',
                          style: Tipografia.cuerpo,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Lo que falta pagar: tarjeta (botón abajo) o transferencia (CLABE).
class _Pago extends StatelessWidget {
  const _Pago({required this.s, required this.alCopiar});

  final SeguimientoQboard s;
  final Future<void> Function(String texto, String que) alCopiar;

  @override
  Widget build(BuildContext context) {
    final clabe = s.clabe;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colores.avisoSuave,
        borderRadius: BorderRadius.circular(Medidas.radioLista),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.metodo == 'transferencia'
                ? 'Transfiere ${_dinero(s.total)} para que lo preparen'
                : 'Paga ${_dinero(s.total)} con tarjeta para que lo preparen',
            style: Tipografia.subtitulo,
          ),
          const SizedBox(height: 4),
          Text(
            s.metodo == 'transferencia'
                ? 'En cuanto llegue tu transferencia, el negocio lo confirma.'
                : 'El negocio lo recibe hasta que se apruebe el pago.',
            style: Tipografia.micro,
          ),
          if (s.metodo == 'transferencia' && clabe != null) ...[
            const SizedBox(height: 12),
            _Dato(
              etiqueta: 'CLABE',
              valor: clabe,
              alCopiar: () => alCopiar(clabe, 'CLABE'),
            ),
            if (s.banco != null) _Dato(etiqueta: 'Banco', valor: s.banco!),
            if (s.titular != null)
              _Dato(etiqueta: 'A nombre de', valor: s.titular!),
          ],
        ],
      ),
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato({required this.etiqueta, required this.valor, this.alCopiar});

  final String etiqueta;
  final String valor;
  final VoidCallback? alCopiar;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Row(
      children: [
        SizedBox(
          width: 92,
          child: Text(etiqueta.toUpperCase(), style: Tipografia.etiqueta),
        ),
        Expanded(child: Text(valor, style: Tipografia.cuerpo)),
        if (alCopiar != null)
          IconButton(
            onPressed: alCopiar,
            tooltip: 'Copiar',
            icon: const Icon(LucideIcons.copy, size: 18),
          ),
      ],
    ),
  );
}
