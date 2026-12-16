import 'package:flutter/material.dart';

import '../../datos/modelos/contenido.dart';
import '../../nucleo/animacion/movimiento.dart';
import '../../nucleo/tema/tema.dart';
import '../../nucleo/widgets/bento.dart';
import '../../nucleo/widgets/contacto.dart';

/// Detalle de una vacante o un clasificado: lo importante y cómo contactar.
class AnuncioPagina extends StatelessWidget {
  const AnuncioPagina._({
    required this.titulo,
    required this.subtitulo,
    required this.monto,
    required this.kicker,
    required this.texto,
    required this.contacto,
    required this.saludo,
    required this.consejo,
  });

  AnuncioPagina.vacante(Vacante v, {Key? key})
    : this._(
        titulo: v.puesto,
        subtitulo: [
          v.empresa,
          v.jornada,
        ].where((x) => x.isNotEmpty).join(' · '),
        monto: v.sueldo,
        kicker: 'Requisitos',
        texto: v.requisitos,
        contacto: v.contacto,
        saludo: 'Hola, vi en Nodex la vacante de ${v.puesto}.',
        consejo: 'Nunca pagues ni mandes dinero para obtener un empleo.',
      );

  AnuncioPagina.clasificado(Clasificado c, {Key? key})
    : this._(
        titulo: c.titulo,
        subtitulo: c.categoria,
        monto: c.precio,
        kicker: 'Descripción',
        texto: c.descripcion,
        contacto: c.contacto,
        saludo: 'Hola, vi en Nodex tu anuncio: ${c.titulo}.',
        consejo:
            'Revisa en persona antes de pagar. El municipio no participa en '
            'la venta.',
      );

  final String titulo;
  final String subtitulo;
  final String monto;
  final String kicker;
  final String texto;
  final String? contacto;
  final String saludo;
  final String consejo;

  @override
  Widget build(BuildContext context) => PantallaBento(
    titulo: titulo,
    subtitulo: subtitulo,
    hijos: escalonar([
      if (monto.isNotEmpty || texto.isNotEmpty) ...[
        Bento(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (monto.isNotEmpty)
                Text(monto, style: Tipografia.tituloPantalla),
              if (monto.isNotEmpty && texto.isNotEmpty)
                const SizedBox(height: 16),
              if (texto.isNotEmpty) ...[
                Kicker(kicker),
                const SizedBox(height: 6),
                Text(texto, style: Tipografia.cuerpoNormal),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
      ],
      Bento(
        child: BotonesContacto(numero: contacto, mensaje: saludo),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(6, 14, 6, 0),
        child: Text(consejo, style: Tipografia.micro),
      ),
    ]),
  );
}
