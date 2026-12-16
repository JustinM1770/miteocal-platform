import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../datos/modelos/contenido.dart';
import '../../datos/modelos/propuesta.dart';
import '../../datos/repositorio.dart';
import '../../nucleo/animacion/movimiento.dart';
import '../../nucleo/tema/tema.dart';
import '../../nucleo/widgets/bento.dart';
import '../../nucleo/widgets/comunes.dart';
import '../../nucleo/widgets/mensaje_centro.dart';
import '../../nucleo/widgets/shimmer_placeholders.dart';
import '../comercio_pagina.dart';
import '../publicar/publicar_pagina.dart';
import 'negocio_pagina.dart';

/// El orden gira cada hora: todos los que pagan salen primero alguna vez.
List<Comercio> enTurno(List<Comercio> destacados, DateTime ahora) {
  if (destacados.length < 2) return destacados;
  final horas = ahora.millisecondsSinceEpoch ~/ Duration.millisecondsPerHour;
  final i = horas % destacados.length;
  return [...destacados.sublist(i), ...destacados.sublist(0, i)];
}

void _abrirNegocio(BuildContext context, Comercio c) => Navigator.of(
  context,
).push(MaterialPageRoute<void>(builder: (_) => NegocioPagina(c)));

/// Tarjeta de un negocio que paga por aparecer. Siempre dice «Patrocinado».
class TarjetaPatrocinada extends StatelessWidget {
  const TarjetaPatrocinada(this.negocio, {super.key});
  final Comercio negocio;

  @override
  Widget build(BuildContext context) => Bento(
    alTocar: () => _abrirNegocio(context, negocio),
    child: Row(
      children: [
        Burbuja(TarjetaComercio.iconoCategoria(negocio.categoria), tam: 44),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Kicker('Patrocinado'),
              const SizedBox(height: 3),
              Text(
                negocio.nombre,
                style: Tipografia.cuerpo,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                negocio.enviaPedidos
                    ? 'Pide en línea'
                    : negocio.descripcion.isNotEmpty
                    ? negocio.descripcion
                    : negocio.categoria,
                style: Tipografia.micro,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Icon(
          LucideIcons.chevronRight,
          size: 16,
          color: Colores.textoSecundario,
        ),
      ],
    ),
  );
}

/// Los destacados, deslizables, al principio de Comercio.
class CarruselDestacados extends StatelessWidget {
  const CarruselDestacados(this.negocios, {super.key});
  final List<Comercio> negocios;

  @override
  Widget build(BuildContext context) {
    final lista = enTurno(negocios, DateTime.now());
    final ancho = MediaQuery.sizeOf(context).width;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TituloSeccion(
          titulo: 'Destacados',
          accion: 'Ver todos',
          alTocar: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const DestacadosPagina()),
          ),
        ),
        const SizedBox(height: 14),
        if (lista.length == 1)
          Lateral(child: TarjetaPatrocinada(lista.first))
        else
          // Sin alto fijo: con letra grande las tarjetas crecen
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: Medidas.margenLateral,
            ),
            child: Row(
              children: [
                for (final (i, c) in lista.take(8).indexed) ...[
                  if (i > 0) const SizedBox(width: 10),
                  SizedBox(width: ancho * 0.74, child: TarjetaPatrocinada(c)),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

/// Todos los negocios destacados y cómo aparecer aquí.
class DestacadosPagina extends StatefulWidget {
  const DestacadosPagina({super.key});

  @override
  State<DestacadosPagina> createState() => _DestacadosPaginaState();
}

class _DestacadosPaginaState extends State<DestacadosPagina> {
  late Future<List<Comercio>> _negocios = context
      .read<Repositorio>()
      .destacados();

  void _anunciarme() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          const PublicarPagina(TipoPropuesta.negocio, destacado: true),
    ),
  );

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Comercio>>(
    future: _negocios,
    builder: (context, s) {
      final List<Widget> hijos;
      if (s.connectionState != ConnectionState.done) {
        hijos = const [ShimmerLista(cantidad: 3)];
      } else if (s.hasError) {
        hijos = [
          MensajeCentro(
            icono: LucideIcons.cloudOff,
            texto: 'No pudimos cargar los destacados.',
            accion: 'Intentar de nuevo',
            alTocar: () => setState(
              () => _negocios = context.read<Repositorio>().destacados(),
            ),
          ),
        ];
      } else {
        hijos = escalonar([
          for (final c in enTurno(s.data!, DateTime.now()))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: TarjetaPatrocinada(c),
            ),
          Bento(
            alTocar: _anunciarme,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Tu negocio aquí', style: Tipografia.titulo),
                const SizedBox(height: 4),
                Text(
                  '\$$precioDestacado al mes, con publicidad en la app y '
                  'tienda en línea.',
                  style: Tipografia.leyenda,
                ),
              ],
            ),
          ),
        ]);
      }
      return PantallaBento(
        titulo: 'Destacados',
        subtitulo: 'Negocios que pagan por aparecer aquí',
        hijos: hijos,
      );
    },
  );
}
