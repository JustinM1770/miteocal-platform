import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../datos/modelos/propuesta.dart';
import '../../datos/repositorio.dart';
import '../../nucleo/animacion/movimiento.dart';
import '../../nucleo/tema/tema.dart';
import '../../nucleo/widgets/bento.dart';
import '../../nucleo/widgets/hoja_confirmar.dart';
import '../../nucleo/widgets/mensaje_centro.dart';
import '../../nucleo/widgets/shimmer_placeholders.dart';
import '../publicar/publicar_pagina.dart';

IconData iconoPropuesta(TipoPropuesta t) => switch (t) {
  TipoPropuesta.negocio => LucideIcons.store,
  TipoPropuesta.vacante => LucideIcons.briefcase,
  TipoPropuesta.clasificado => LucideIcons.tag,
  TipoPropuesta.esquela => LucideIcons.flower2,
};

/// Qué quiere publicar. Se abre desde «Mis publicaciones».
class ElegirPublicacionPagina extends StatelessWidget {
  const ElegirPublicacionPagina({super.key});

  static const _detalle = {
    TipoPropuesta.negocio: 'En el directorio o como destacado',
    TipoPropuesta.vacante: 'Busca a alguien para tu negocio',
    TipoPropuesta.clasificado: 'Vende, renta u ofrece un servicio',
    TipoPropuesta.esquela: 'Avisa de una misa',
  };

  @override
  Widget build(BuildContext context) => PantallaBento(
    titulo: 'Publicar',
    hijos: escalonar([
      for (final t in TipoPropuesta.values)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Bento(
            alTocar: () => Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => PublicarPagina(t))),
            child: Row(
              children: [
                Burbuja(iconoPropuesta(t), tam: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t.nombre, style: Tipografia.cuerpo),
                      const SizedBox(height: 2),
                      Text(_detalle[t]!, style: Tipografia.micro),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
    ]),
  );
}

/// Mis publicaciones: lo que el vecino propuso y en qué va.
class MisPublicacionesPagina extends StatefulWidget {
  const MisPublicacionesPagina({super.key});

  @override
  State<MisPublicacionesPagina> createState() => _MisPublicacionesPaginaState();
}

class _MisPublicacionesPaginaState extends State<MisPublicacionesPagina> {
  late Stream<List<Propuesta>> _propuestas = context
      .read<Repositorio>()
      .misPropuestas();

  void _publicar() => Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => const ElegirPublicacionPagina()),
  );

  Future<void> _quitar(Propuesta p) async {
    final repo = context.read<Repositorio>();
    final publicada = p.estado == EstadoPropuesta.publicada;
    await confirmar(
      context,
      titulo: publicada ? '¿Retirar el anuncio?' : '¿Quitar de la lista?',
      texto: publicada
          ? '«${p.titulo}» deja de verse en la app. No se puede deshacer.'
          : '«${p.titulo}» se borra y el municipio ya no la verá.',
      accion: publicada ? 'Retirar' : 'Quitar',
      peligro: true,
      alConfirmar: () async {
        try {
          await repo.quitarPropuesta(p);
          return null;
        } catch (e) {
          debugPrint('No se pudo quitar: $e');
          return 'No pudimos quitarla. Revisa tu conexión e intenta de nuevo.';
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<Propuesta>>(
    stream: _propuestas,
    builder: (context, s) {
      final lista = s.data;
      final List<Widget> hijos;
      if (s.hasError && lista == null) {
        hijos = [
          MensajeCentro(
            icono: LucideIcons.cloudOff,
            texto: 'No pudimos cargar tus publicaciones.',
            accion: 'Intentar de nuevo',
            alTocar: () => setState(
              () => _propuestas = context.read<Repositorio>().misPropuestas(),
            ),
          ),
        ];
      } else if (lista == null) {
        hijos = const [ShimmerLista(cantidad: 3)];
      } else if (lista.isEmpty) {
        hijos = [
          MensajeCentro(
            icono: LucideIcons.megaphone,
            texto: 'Publica tu negocio, una vacante o algo que vendas.',
            accion: 'Publicar',
            alTocar: _publicar,
          ),
        ];
      } else {
        hijos = escalonar([
          for (final p in lista)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _Tarjeta(p, alQuitar: () => _quitar(p)),
            ),
        ]);
      }
      return PantallaBento(
        titulo: 'Mis publicaciones',
        pie: lista == null || lista.isEmpty
            ? null
            : BotonPildora('Publicar', alTocar: _publicar),
        hijos: hijos,
      );
    },
  );
}

class _Tarjeta extends StatelessWidget {
  const _Tarjeta(this.p, {required this.alQuitar});
  final Propuesta p;
  final VoidCallback alQuitar;

  @override
  Widget build(BuildContext context) => Bento(
    relleno: const EdgeInsets.fromLTRB(16, 14, 6, 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Burbuja(iconoPropuesta(p.tipo), tam: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.titulo, style: Tipografia.cuerpo),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Punto(switch (p.estado) {
                        EstadoPropuesta.pendiente => Colores.aviso,
                        EstadoPropuesta.publicada => Colores.exito,
                        EstadoPropuesta.rechazada => Colores.peligro,
                      }),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          '${p.estado.etiqueta} · ${haceTiempo(p.creadoEn)}',
                          style: Tipografia.micro,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: alQuitar,
              tooltip: p.estado == EstadoPropuesta.publicada
                  ? 'Retirar'
                  : 'Quitar',
              icon: Icon(
                LucideIcons.trash2,
                size: 18,
                color: Colores.textoSecundario,
              ),
            ),
          ],
        ),
        if (p.estado == EstadoPropuesta.rechazada && p.motivo.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 12, 10, 0),
            child: Text(p.motivo, style: Tipografia.leyenda),
          ),
      ],
    ),
  );
}
