import 'package:flutter/material.dart';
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
import 'pedido_pagina.dart';
import 'tienda_pagina.dart' show Contador;

/// Revisar el pedido, elegir entrega y pago, y mandarlo (SIMULADO).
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
  Pago _pago = Pago.efectivo;
  late String _direccion = context.read<Sesion>().perfil?.direccion ?? '';
  bool _enviando = false;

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
      MaterialPageRoute<void>(builder: (_) => PedidoPagina(pedido: pedido)),
      (ruta) => ruta.isFirst,
    );
  }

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
                      : 'Hacer pedido · ${pesos(total)}',
                  cargando: _enviando,
                  alPresionar: falta > 0 ? null : _pedir,
                ),
                const SizedBox(height: 8),
                Text(
                  'Modo demo: el negocio todavía no recibe este pedido.',
                  style: Tipografia.micro,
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
                      'Llega en ${t.minutos}–${t.minutos + 10} min · envío ${pesos(t.envio)}',
                  accion: _direccion.isEmpty ? 'Agregar' : 'Cambiar',
                  alTocar: _cambiarDireccion,
                )
              else
                _Fila(
                  icono: LucideIcons.store,
                  titulo: t.direccion,
                  detalle: 'Listo en ${t.minutos - 10} min aprox. · sin envío',
                ),
              const SizedBox(height: 20),
              Text('¿CÓMO PAGAS?', style: Tipografia.etiqueta),
              const SizedBox(height: 9),
              Opciones(
                opciones: [for (final p in Pago.values) p.etiqueta],
                elegida: _pago.etiqueta,
                alElegir: (o) {
                  Hapticos.seleccion();
                  setState(
                    () =>
                        _pago = Pago.values.firstWhere((p) => p.etiqueta == o),
                  );
                },
              ),
              if (_pago == Pago.efectivo) ...[
                const SizedBox(height: 8),
                Text(
                  'Pagas ${pesos(total)} al recibir.',
                  style: Tipografia.micro,
                ),
              ] else ...[
                const SizedBox(height: 8),
                Text(
                  'Tarjeta de prueba •••• 4242 · modo demo, no se cobra.',
                  style: Tipografia.micro,
                ),
              ],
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
