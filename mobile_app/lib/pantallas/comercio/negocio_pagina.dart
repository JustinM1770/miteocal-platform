import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../datos/modelos/contenido.dart';
import '../../datos/repositorio.dart' show municipioId;
import '../../nucleo/widgets/bento.dart';
import '../../nucleo/widgets/contacto.dart';
import '../../nucleo/tema/tema.dart';
import '../comercio_pagina.dart';

/// Tienda de qboard.mx del negocio. Lleva de dónde viene la visita, para medir
/// cuántos pedidos salen de la app; nada del vecino.
Uri? enlacePedido(Comercio c) {
  if (!c.enviaPedidos) return null;
  final u = Uri.tryParse(c.qboard!);
  return u?.replace(
    queryParameters: {
      ...u.queryParameters,
      'ref': 'miteocal',
      'utm_source': 'miteocal',
      'utm_campaign': municipioId,
    },
  );
}

/// Página de un negocio.
class NegocioPagina extends StatelessWidget {
  const NegocioPagina(this.negocio, {super.key});
  final Comercio negocio;

  @override
  Widget build(BuildContext context) {
    final c = negocio;
    final pedido = enlacePedido(c);
    final extras = [
      if (c.aceptaUsd) 'Acepta dólares',
      if (c.enviosAlExtranjero) 'Envía a tu familia desde EE. UU.',
    ];
    return PantallaBento(
      titulo: c.nombre,
      subtitulo: c.categoria,
      hijos: [
        TarjetaComercio(comercio: c, enlazada: false),
        if (pedido != null) ...[
          const SizedBox(height: 10),
          Bento(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                BotonSuave(
                  'Pedir en línea',
                  icono: LucideIcons.shoppingBag,
                  fondo: Colores.fondoInverso,
                  color: Colores.textoInverso,
                  alTocar: () =>
                      launchUrl(pedido, mode: LaunchMode.externalApplication),
                ),
                const SizedBox(height: 10),
                Text(
                  'Se abre su tienda en qboard.mx',
                  textAlign: TextAlign.center,
                  style: Tipografia.micro,
                ),
              ],
            ),
          ),
        ],
        if (c.descripcion.isNotEmpty || extras.isNotEmpty) ...[
          const SizedBox(height: 10),
          Bento(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (c.descripcion.isNotEmpty)
                  Text(c.descripcion, style: Tipografia.cuerpoNormal),
                for (final (i, x) in extras.indexed) ...[
                  if (i > 0 || c.descripcion.isNotEmpty)
                    const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(
                        LucideIcons.check,
                        size: 16,
                        color: Colores.textoSecundario,
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Text(x, style: Tipografia.leyenda)),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}
