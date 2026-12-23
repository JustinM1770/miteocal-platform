import 'dart:convert';

import '../../datos/qboard.dart';
import 'pago_tarjeta_pagina.dart';
import 'pedido_real_pagina.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../datos/modelos/pedido.dart';
import '../../datos/modelos/regalo.dart' show pesos;
import '../../datos/sesion.dart';
import '../../nucleo/servicios/hapticos.dart';
import '../../nucleo/servicios/pedidos.dart';
import '../../nucleo/tema/tema.dart';
import '../../nucleo/widgets/botones.dart';
import '../../nucleo/widgets/hoja_editar.dart';
import '../../nucleo/widgets/pantalla_fija.dart';
import '../familia/comun.dart' show Opciones;
import 'tienda_pagina.dart' show Contador;

/// Revisar el pedido, elegir entrega y pago, y mandarlo: a qboard si el
/// negocio es real, SIMULADO si es de ejemplo.
class CarritoPagina extends StatefulWidget {
  const CarritoPagina({super.key});

  @override
  State<CarritoPagina> createState() => _CarritoPaginaState();
}

class _CarritoPaginaState extends State<CarritoPagina> {
  final _carrito = Carrito.instancia;
  late Entrega _entrega = (_carrito.tienda?.aDomicilio ?? true)
      ? Entrega.domicilio
      : Entrega.recoger;
  // Con tarjeta en línea disponible, esa va primero
  late Pago _pago = switch (_carrito.tienda?.pagos) {
    final pagos? when pagos.contains(Pago.tarjetaEnLinea) =>
      Pago.tarjetaEnLinea,
    final pagos? when pagos.isNotEmpty => pagos.first,
    _ => Pago.efectivo,
  };
  late String _direccion = context.read<Sesion>().perfil?.direccion ?? '';
  bool _enviando = false;

  /// Pedido con tarjeta ya creado en qboard pero sin pagar, el carrito con
  /// que se creó y cuándo. Si regresa del pago y vuelve a intentar con lo
  /// mismo, se usa ESE pedido en vez de crear otro, pero solo un rato: qboard
  /// cancela a los 30 minutos los que no se pagan (cancelar_pagos_sin_completar)
  /// y cobrar uno cancelado ya no se puede.
  (PedidoCreado, String, DateTime)? _sinPagar;
  static const _vigenciaSinPagar = Duration(minutes: 20);

  /// Identificador del intento de compra (qboard no duplica un pedido con el
  /// mismo). Cambia si cambia el carrito, la entrega o la dirección.
  (String firma, String referencia)? _intento;

  Future<void> _cambiarDireccion() async {
    final d = await editarDato(
      context,
      titulo: '¿A dónde te lo llevan?',
      valor: _direccion,
      valido: (v) => v.length >= 5,
      pista: 'Calle, número y colonia',
      nota: 'El repartidor te llama si no encuentra.',
      capitalizacion: TextCapitalization.sentences,
    );
    if (d != null && mounted) setState(() => _direccion = d);
  }

  Future<void> _pedir() async {
    final t = _carrito.tienda;
    if (t == null) return;
    if (_entrega == Entrega.domicilio && _direccion.trim().length < 5) {
      return _cambiarDireccion();
    }
    if (t.esReal) return _pedirReal(t);
    setState(() => _enviando = true);
    final pedido = await MisPedidos.instancia.hacer(
      tienda: t,
      lineas: _carrito.lineas,
      entrega: _entrega,
      pago: _pago,
      direccion: _direccion,
    );
    _carrito.vaciar();
    Hapticos.exito();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => paginaDePedido(pedido)),
      (ruta) => ruta.isFirst,
    );
  }

  /// Negocio real: el pedido se crea en qboard y le llega al negocio.
  /// Con tarjeta, el pedido solo queda en «Mis pedidos» cuando se aprueba el
  /// pago; si se regresa sin pagar, sigue en el carrito y no se cobra nada
  /// (qboard tampoco se lo muestra al negocio).
  Future<void> _pedirReal(Tienda t) async {
    final perfil = context.read<Sesion>().perfil;
    if (perfil == null ||
        perfil.nombre.trim().length < 2 ||
        telefonoQboard(perfil.telefono).length < 10) {
      _aviso('Para pedir necesitamos tu nombre y tu teléfono (Mi perfil).');
      return;
    }
    final conTarjeta = _pago == Pago.tarjetaEnLinea;
    final firma = jsonEncode([
      for (final l in _carrito.lineas) l.aMapa(),
      _entrega.name,
      _direccion.trim(),
    ]);
    setState(() => _enviando = true);
    try {
      final previo = _sinPagar;
      final reusar = conTarjeta &&
          previo != null &&
          previo.$2 == firma &&
          DateTime.now().difference(previo.$3) < _vigenciaSinPagar;
      final creado = reusar
          ? previo.$1
          : await crearPedidoQboard(
              tienda: t,
              lineas: _carrito.lineas,
              entrega: _entrega,
              pago: _pago,
              nombre: perfil.nombre,
              telefono: perfil.telefono,
              direccion: _direccion,
              referencia: _referenciaPara(firma),
            );
      if (conTarjeta) {
        if (!reusar) _sinPagar = (creado, firma, DateTime.now());
        final llave = t.llaveMercadoPago;
        if (llave == null || !mounted) return;
        final pagado = await Navigator.of(context).push<bool>(
          MaterialPageRoute(
            builder: (_) => PagoTarjetaPagina(
              token: creado.token,
              total: creado.total,
              llavePublica: llave,
              negocio: t.nombre,
            ),
          ),
        );
        if (pagado != true) {
          if (mounted) {
            setState(() => _enviando = false);
            _aviso('No se cobró nada. Tu pedido sigue aquí.');
          }
          return;
        }
        _sinPagar = null;
      }
      final pedido = Pedido(
        id: 'qb-${creado.token}',
        tienda: t,
        lineas: List.of(_carrito.lineas),
        entrega: _entrega,
        pago: _pago,
        creadoEn: DateTime.now(),
        direccion: _entrega == Entrega.domicilio ? _direccion.trim() : '',
        token: creado.token,
        ticket: creado.ticket,
        totalReal: creado.total,
      );
      await MisPedidos.instancia.guardar(pedido);
      _carrito.vaciar();
      Hapticos.exito();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => paginaDePedido(pedido)),
        (ruta) => ruta.isFirst,
      );
    } on ErrorQboard catch (e) {
      if (!mounted) return;
      setState(() => _enviando = false);
      // Se cortó la red: el pedido pudo llegar al negocio aunque no nos
      // contestara. Con tarjeta no pasa nada (sin pago no le llega y qboard lo
      // cancela solo); con efectivo o transferencia, mejor confirmar antes de
      // pedir otra vez y que le lleguen dos.
      final tel = t.telefono;
      if (e.codigo == null && !conTarjeta && tel != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 12),
            content: const Text(
              'Se cortó la conexión y no sabemos si tu pedido llegó. '
              'Llama al negocio antes de pedir otra vez.',
            ),
            action: SnackBarAction(
              label: 'Llamar',
              onPressed: () => launchUrl(Uri.parse('tel:$tel')),
            ),
          ),
        );
        return;
      }
      _aviso(e.mensaje);
    }
  }

  String _referenciaPara(String firma) {
    final i = _intento;
    if (i != null && i.$1 == firma) return i.$2;
    final nueva = referenciaNueva();
    _intento = (firma, nueva);
    return nueva;
  }

  void _aviso(String texto) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(texto)));

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _carrito,
      builder: (context, _) {
        final t = _carrito.tienda;
        if (t == null || _carrito.vacio) {
          return PantallaFija(
            titulo: 'Tu pedido',
            margen: Medidas.margenLateral,
            child: Center(
              child: Text('Tu pedido está vacío.', style: Tipografia.leyenda),
            ),
          );
        }
        final envio = _entrega == Entrega.domicilio ? t.envio : 0;
        final subtotal = _carrito.subtotal;
        final total = subtotal + envio;
        final falta = t.minimo - subtotal;

        return PantallaFija(
          titulo: 'Tu pedido',
          subtitulo: t.nombre,
          margen: Medidas.margenLateral,
          pie: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                BotonPrimario(
                  texto: falta > 0
                      ? 'Te faltan ${pesos(falta)} para el mínimo'
                      : t.esReal && _pago == Pago.tarjetaEnLinea
                      ? 'Pedir y pagar · ${pesos(total)}'
                      : 'Hacer pedido · ${pesos(total)}',
                  cargando: _enviando,
                  alPresionar: falta > 0 ? null : _pedir,
                ),
                const SizedBox(height: 8),
                Text(
                  t.esReal
                      ? 'Se lo mandamos a ${t.nombre} en este momento.'
                      : 'Modo demo: el negocio todavía no recibe este pedido.',
                  style: Tipografia.micro,
                  textAlign: TextAlign.center,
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
              _Caja(
                child: Column(
                  children: [
                    for (final (i, l) in _carrito.lineas.indexed) ...[
                      if (i > 0) Divider(height: 18, color: Colores.borde),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l.producto.nombre,
                                  style: Tipografia.cuerpo,
                                ),
                                if (l.detalle.isNotEmpty)
                                  Text(l.detalle, style: Tipografia.micro),
                                const SizedBox(height: 2),
                                Text(
                                  pesos(l.total),
                                  style: Tipografia.subtitulo,
                                ),
                              ],
                            ),
                          ),
                          Contador(
                            valor: l.cantidad,
                            alCambiar: (n) => _carrito.cambiar(i, n),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(LucideIcons.plus, size: 16),
                        label: const Text('Agregar más'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Text('¿CÓMO LO QUIERES?', style: Tipografia.etiqueta),
              const SizedBox(height: 9),
              Opciones(
                opciones: [if (t.aDomicilio) 'A domicilio', 'Paso por él'],
                elegida: _entrega == Entrega.domicilio
                    ? 'A domicilio'
                    : 'Paso por él',
                alElegir: (o) {
                  Hapticos.seleccion();
                  setState(
                    () => _entrega = o == 'A domicilio'
                        ? Entrega.domicilio
                        : Entrega.recoger,
                  );
                },
              ),
              const SizedBox(height: 10),
              if (_entrega == Entrega.domicilio)
                _Fila(
                  icono: LucideIcons.mapPin,
                  titulo: _direccion.isEmpty
                      ? 'Agrega tu dirección'
                      : _direccion,
                  detalle:
                      'Llega en ${t.minutos}–${t.minutos + 10} min · ${t.envio == 0 ? 'envío gratis' : 'envío ${pesos(t.envio)}'}',
                  accion: _direccion.isEmpty ? 'Agregar' : 'Cambiar',
                  alTocar: _cambiarDireccion,
                )
              else
                _Fila(
                  icono: LucideIcons.store,
                  titulo: t.direccion.isEmpty ? t.nombre : t.direccion,
                  detalle:
                      'Listo en ${(t.minutos - 10).clamp(10, 120)} min aprox. · sin envío',
                ),
              const SizedBox(height: 20),
              Text('¿CÓMO PAGAS?', style: Tipografia.etiqueta),
              const SizedBox(height: 9),
              Opciones(
                opciones: [for (final p in t.pagos) p.corta],
                elegida: _pago.corta,
                alElegir: (o) {
                  Hapticos.seleccion();
                  setState(
                    () => _pago = t.pagos.firstWhere((p) => p.corta == o),
                  );
                },
              ),
              const SizedBox(height: 8),
              Text(switch (_pago) {
                Pago.efectivo =>
                  'Pagas ${pesos(total)} ${_entrega == Entrega.recoger ? 'al recoger' : 'al recibir'}.',
                Pago.tarjetaEnLinea =>
                  'Pagas con el formulario de Mercado Pago. '
                      'El cobro va directo a ${t.nombre}.',
                Pago.transferencia =>
                  'Al pedir te damos la CLABE de ${t.nombre} para transferir.',
                Pago.tarjeta =>
                  'Tarjeta de prueba •••• 4242 · modo demo, no se cobra.',
              }, style: Tipografia.micro),
              const SizedBox(height: 20),
              _Caja(
                child: Column(
                  children: [
                    _Linea('Productos', pesos(subtotal)),
                    _Linea('Envío', envio == 0 ? 'Sin costo' : pesos(envio)),
                    Divider(height: 14, color: Colores.borde),
                    _Linea('Total', pesos(total), fuerte: true),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Caja extends StatelessWidget {
  const _Caja({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 14, 12, 8),
    decoration: BoxDecoration(
      color: Colores.fondoTarjeta,
      borderRadius: BorderRadius.circular(Medidas.radioTarjeta),
    ),
    child: child,
  );
}

class _Linea extends StatelessWidget {
  const _Linea(this.a, this.b, {this.fuerte = false});
  final String a;
  final String b;
  final bool fuerte;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6, right: 4),
    child: Row(
      children: [
        Expanded(
          child: Text(
            a,
            style: fuerte
                ? Tipografia.cuerpo
                : Tipografia.cuerpoNormal.copyWith(
                    color: Colores.textoSecundario,
                  ),
          ),
        ),
        Text(b, style: fuerte ? Tipografia.cuerpo : Tipografia.cuerpoNormal),
      ],
    ),
  );
}

class _Fila extends StatelessWidget {
  const _Fila({
    required this.icono,
    required this.titulo,
    required this.detalle,
    this.accion,
    this.alTocar,
  });

  final IconData icono;
  final String titulo;
  final String detalle;
  final String? accion;
  final VoidCallback? alTocar;

  @override
  Widget build(BuildContext context) => Material(
    color: Colores.fondoTarjeta,
    borderRadius: BorderRadius.circular(Medidas.radioLista),
    child: InkWell(
      borderRadius: BorderRadius.circular(Medidas.radioLista),
      onTap: alTocar,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(icono, size: 20, color: Colores.textoSecundario),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(titulo, style: Tipografia.subtitulo),
                  const SizedBox(height: 2),
                  Text(detalle, style: Tipografia.micro),
                ],
              ),
            ),
            if (accion != null)
              Text(
                accion!,
                style: Tipografia.subtitulo.copyWith(
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
