import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../datos/modelos/pedido.dart';
import '../../datos/modelos/regalo.dart' show pesos;
import '../../nucleo/servicios/hapticos.dart';
import '../../nucleo/servicios/pedidos.dart';
import '../../nucleo/tema/tema.dart';
import '../../nucleo/widgets/botones.dart';
import '../../nucleo/widgets/campos.dart';
import '../familia/comun.dart' show Opciones;
import 'foto_negocio.dart';
import 'carrito_pagina.dart';
import '../../nucleo/widgets/vidrio.dart';

/// El menú de un negocio: se agrega al carrito y se pide desde aquí.
class TiendaPagina extends StatelessWidget {
  const TiendaPagina({super.key, required this.tienda});

  final Tienda tienda;

  Future<void> _agregar(BuildContext context, Producto p) async {
    final carrito = Carrito.instancia;
    final linea = await _hojaProducto(context, p);
    if (linea == null || !context.mounted) return;
    if (carrito.esDeOtra(tienda)) {
      final ok = await showDialog<bool>(
        context: context,
        barrierColor: barreraVidrio,
        builder: (c) => DialogoVidrio(
          title: const Text('¿Empezar otro pedido?'),
          content: Text(
            'Tu pedido de ${carrito.tienda!.nombre} se va a borrar. '
            'Cada pedido es de un solo negocio.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancelar'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Empezar otro'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    carrito.agregar(tienda, linea);
    Hapticos.ligero();
  }

  @override
  Widget build(BuildContext context) {
    final t = tienda;
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: Colores.fondoPantalla,
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          Medidas.margenLateral,
          top + 8,
          Medidas.margenLateral,
          120,
        ),
        children: [
          Stack(
            children: [
              FotoNegocio(
                url: fotoDe(t),
                color: t.color,
                leyenda: '${t.nombre} · foto del negocio',
                alto: 170,
                radio: Medidas.radioHero,
              ),
              const Positioned(left: 12, top: 12, child: BotonVolver()),
            ],
          ),
          const SizedBox(height: 16),
          Text(t.nombre, style: Tipografia.tituloPantalla),
          const SizedBox(height: 4),
          Text(
            [
              t.giro,
              if (t.calificacion > 0) '★ ${t.calificacion.toStringAsFixed(1)}',
              t.direccion,
            ].where((x) => x.isNotEmpty).join(' · '),
            style: Tipografia.leyenda,
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _Dato(
                icono: LucideIcons.clock,
                texto: '${t.minutos}–${t.minutos + 10} min',
              ),
              const SizedBox(width: 8),
              _Dato(
                icono: LucideIcons.bike,
                texto: t.aDomicilio
                    ? (t.envio == 0
                          ? 'Envío gratis'
                          : 'Envío ${pesos(t.envio)}')
                    : 'Solo para recoger',
              ),
              if (t.minimo > 0) ...[
                const SizedBox(width: 8),
                _Dato(
                  icono: LucideIcons.receipt,
                  texto: 'Mínimo ${pesos(t.minimo)}',
                ),
              ],
            ],
          ),
          if (!t.abierta) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colores.avisoSuave,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                'Cerrado ahora. Puedes ver su menú.',
                style: Tipografia.subtitulo,
              ),
            ),
          ],
          for (final s in t.secciones) ...[
            const SizedBox(height: 22),
            Text(s, style: Tipografia.titulo),
            const SizedBox(height: 10),
            Container(
              decoration: BoxDecoration(
                color: Colores.fondoTarjeta,
                borderRadius: BorderRadius.circular(Medidas.radioTarjeta),
              ),
              child: Column(
                children: [
                  for (final (i, p)
                      in t.menu.where((p) => p.seccion == s).indexed) ...[
                    if (i > 0)
                      Divider(
                        height: 1,
                        indent: 16,
                        endIndent: 16,
                        color: Colores.borde,
                      ),
                    _Renglon(
                      producto: p,
                      abierta: t.abierta,
                      alAgregar: () => _agregar(context, p),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: ListenableBuilder(
        listenable: Carrito.instancia,
        builder: (context, _) {
          final c = Carrito.instancia;
          if (c.vacio || c.tienda?.id != t.id) return const SizedBox.shrink();
          return SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
              child: BotonPrimario(
                texto:
                    'Ver pedido · ${c.piezas} ${c.piezas == 1 ? 'cosa' : 'cosas'} · ${pesos(c.subtotal)}',
                icono: LucideIcons.shoppingBag,
                alPresionar: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const CarritoPagina(),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato({required this.icono, required this.texto});

  final IconData icono;
  final String texto;

  @override
  Widget build(BuildContext context) => Flexible(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colores.fondoTarjeta,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icono, size: 14, color: Colores.textoSecundario),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              texto,
              style: Tipografia.micro.copyWith(color: Colores.textoPrimario),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    ),
  );
}

class _Renglon extends StatelessWidget {
  const _Renglon({
    required this.producto,
    required this.abierta,
    required this.alAgregar,
  });

  final Producto producto;
  final bool abierta;
  final VoidCallback alAgregar;

  @override
  Widget build(BuildContext context) {
    final p = producto;
    final primary = Theme.of(context).colorScheme.primary;
    final puede = p.disponible && abierta;
    return InkWell(
      onTap: puede ? alAgregar : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 13, 12, 13),
        child: Row(
          children: [
            if (p.imagen != null) ...[
              Opacity(
                opacity: p.disponible ? 1 : 0.5,
                child: FotoNegocio(
                  url: p.imagen,
                  color: 0xFFE9E9EC,
                  leyenda: '',
                  alto: 64,
                  ancho: 64,
                  radio: 14,
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Opacity(
                opacity: p.disponible ? 1 : 0.5,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.nombre, style: Tipografia.cuerpo),
                    if (p.descripcion.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(p.descripcion, style: Tipografia.micro),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      p.disponible
                          ? (!p.precioVariable
                                ? pesos(p.mxn)
                                : 'Desde ${pesos(p.mxn)}')
                          : 'Agotado hoy',
                      style: Tipografia.subtitulo.copyWith(
                        color: p.disponible
                            ? Colores.textoPrimario
                            : Colores.textoSecundario,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (puede)
              ListenableBuilder(
                listenable: Carrito.instancia,
                builder: (context, _) {
                  final n = Carrito.instancia.cantidadDe(p.id);
                  return Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: n > 0 ? primary : Colores.fondoSutil,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: n > 0
                        ? Text(
                            '$n',
                            style: Tipografia.subtitulo.copyWith(
                              color: Colors.white,
                            ),
                          )
                        : Icon(LucideIcons.plus, size: 18, color: primary),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

// ─── Hoja: elegir y agregar ─────────────────────────────────────────────

Future<Linea?> _hojaProducto(BuildContext context, Producto p) =>
    showModalBottomSheet<Linea>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      barrierColor: barreraVidrio,
      builder: (_) => _HojaProducto(producto: p),
    );

class _HojaProducto extends StatefulWidget {
  const _HojaProducto({required this.producto});

  final Producto producto;

  @override
  State<_HojaProducto> createState() => _HojaProductoState();
}

class _HojaProductoState extends State<_HojaProducto> {
  Producto get p => widget.producto;
  late final Map<String, String> _eleccion = p.eleccionInicial;
  int _cantidad = 1;
  final _nota = TextEditingController();

  @override
  void dispose() {
    _nota.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final total = p.precioCon(_eleccion) * _cantidad;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        minimum: const EdgeInsets.all(12),
        child: SuperficieVidrio(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (p.imagen != null) ...[
                  FotoNegocio(
                    url: p.imagen,
                    color: 0xFFE9E9EC,
                    leyenda: '',
                    alto: 180,
                    radio: 18,
                  ),
                  const SizedBox(height: 16),
                ],
                Text(p.nombre, style: Tipografia.titulo),
                if (p.descripcion.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(p.descripcion, style: Tipografia.leyenda),
                ],
                for (final g in p.grupos) ...[
                  const SizedBox(height: 16),
                  Text(g.nombre.toUpperCase(), style: Tipografia.etiqueta),
                  const SizedBox(height: 8),
                  Opciones(
                    opciones: [for (final o in g.opciones) o.etiqueta],
                    elegida: g.opciones
                        .firstWhere(
                          (o) => o.nombre == _eleccion[g.nombre],
                          orElse: () => g.opciones.first,
                        )
                        .etiqueta,
                    sobreTarjeta: true,
                    alElegir: (et) {
                      Hapticos.seleccion();
                      final o = g.opciones.firstWhere((o) => o.etiqueta == et);
                      setState(() => _eleccion[g.nombre] = o.nombre);
                    },
                  ),
                ],
                const SizedBox(height: 16),
                CampoFormulario(
                  etiqueta: 'Nota para el negocio (opcional)',
                  child: Entrada(
                    controlador: _nota,
                    pista: pistaDeNota(widget.producto),
                    capitalizacion: TextCapitalization.sentences,
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Contador(
                      valor: _cantidad,
                      minimo: 1,
                      alCambiar: (n) => setState(() => _cantidad = n),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: BotonPrimario(
                        texto: 'Agregar · ${pesos(total)}',
                        relleno: 12,
                        alPresionar: () => Navigator.of(context).pop(
                          Linea(
                            producto: p,
                            cantidad: _cantidad,
                            eleccion: Map.of(_eleccion),
                            nota: _nota.text.trim(),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Botones − y + con el número en medio. Con [minimo] 0, el − en 1 quita.
class Contador extends StatelessWidget {
  const Contador({
    super.key,
    required this.valor,
    required this.alCambiar,
    this.minimo = 0,
    this.maximo = 20,
  });

  final int valor;
  final int minimo;
  final int maximo;
  final ValueChanged<int> alCambiar;

  @override
  Widget build(BuildContext context) {
    Widget boton(IconData i, String etiqueta, int? nuevo) => Semantics(
      button: true,
      label: etiqueta,
      child: InkResponse(
        onTap: nuevo == null
            ? null
            : () {
                Hapticos.seleccion();
                alCambiar(nuevo);
              },
        radius: 22,
        child: SizedBox(
          width: 36,
          height: 36,
          child: Icon(
            i,
            size: 17,
            color: nuevo == null
                ? Colores.textoSecundario.withValues(alpha: 0.4)
                : Colores.textoPrimario,
          ),
        ),
      ),
    );
    return Container(
      decoration: BoxDecoration(
        color: Colores.fondoSutil,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          boton(
            valor <= 1 && minimo == 0 ? LucideIcons.trash2 : LucideIcons.minus,
            'Quitar uno',
            valor > minimo ? valor - 1 : null,
          ),
          SizedBox(
            width: 22,
            child: Text(
              '$valor',
              textAlign: TextAlign.center,
              style: Tipografia.cuerpo,
            ),
          ),
          boton(
            LucideIcons.plus,
            'Agregar uno',
            valor < maximo ? valor + 1 : null,
          ),
        ],
      ),
    );
  }
}

/// Ejemplo de nota que tenga sentido para lo que se está pidiendo: a un agua
/// no se le pide «sin cebolla».
String pistaDeNota(Producto p) {
  final s = '${p.seccion} ${p.nombre}'.toLowerCase();
  const pistas = {
    'Con poco hielo, sin popote…': ['agua', 'bebida', 'refresco', 'horchata'],
    'Sin azúcar, bien caliente…': ['café', 'cafe', 'frapp', 'latte'],
    'De las recién hechas…': ['pan', 'concha', 'pastel'],
    'Bien dorada, cortada en cuadritos…': ['pizza'],
    'Sin cebolla, salsa aparte…': ['taco', 'quesadilla', 'birria'],
    'Salsa aparte…': ['acompañar', 'alitas', 'papas'],
    'Si no hay, me lo cambian por…': ['básicos', 'basicos', 'abarrote'],
  };
  for (final e in pistas.entries) {
    if (e.value.any(s.contains)) return e.key;
  }
  return 'Algo que deba saber el negocio…';
}
