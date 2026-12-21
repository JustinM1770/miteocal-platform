import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../datos/modelos/contenido.dart';
import '../../datos/repositorio.dart';
import '../../nucleo/tema/tema.dart';
import '../../nucleo/widgets/comunes.dart';
import '../familia/tienda_familia_pagina.dart';

/// 06 · Paisanos (Hijos Ausentes): transmision en vivo, tramites a
/// distancia y negocios que envian a la familia.
class PaisanosPagina extends StatefulWidget {
  const PaisanosPagina({super.key, this.municipio = ''});

  final String municipio;

  @override
  State<PaisanosPagina> createState() => _PaisanosPaginaState();
}

class _PaisanosPaginaState extends State<PaisanosPagina> {
  late final Repositorio _repo = context.read<Repositorio>();

  @override
  Widget build(BuildContext context) {
    final m = widget.municipio;
    return PantallaModulo(
      titulo: 'Paisanos',
      subtitulo: 'Hijos Ausentes${m.isNotEmpty ? ' de $m' : ''}',
      hijos: [
        Cargar<Transmision?>(
          futuro: _repo.transmisionEnVivo,
          builder: (context, t) => t == null
              ? const SizedBox.shrink()
              : Lateral(
                  child: _EnVivo(transmision: t, municipio: m),
                ),
        ),
        Cargar<ComunidadPaisana?>(
          futuro: _repo.comunidadPaisana,
          builder: (context, c) => c == null
              ? const SizedBox.shrink()
              : Lateral(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 13,
                    ),
                    decoration: BoxDecoration(
                      color: Colores.soft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          LucideIcons.globe,
                          size: 20,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${_miles(c.conectados)} paisanos conectados',
                                style: Tipografia.subtitulo,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Principalmente desde ${_lista(c.estados)}',
                                style: Tipografia.micro,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        ),
        Cargar<List<TramitePaisano>>(
          futuro: _repo.tramitesPaisanos,
          builder: (context, tramites) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const TituloSeccion(titulo: 'Trámites a distancia'),
              const SizedBox(height: 14),
              if ((tramites ?? const []).isEmpty)
                const Vacio(
                  texto:
                      'El municipio todavía no publica trámites a distancia.',
                )
              else
                for (final t in tramites!) ...[
                  Lateral(child: _Tramite(t)),
                  const SizedBox(height: 10),
                ],
            ],
          ),
        ),
        Cargar<List<Comercio>>(
          futuro: _repo.comercios,
          builder: (context, todos) {
            final envian = (todos ?? const <Comercio>[])
                .where((c) => c.enviosAlExtranjero)
                .toList();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const TituloSeccion(titulo: 'Envía a tu familia'),
                const SizedBox(height: 14),
                Lateral(child: _AbrirTienda(municipio: m)),
                const SizedBox(height: 10),
                for (final c in envian) ...[
                  Lateral(child: _NegocioEnvio(comercio: c)),
                  const SizedBox(height: 10),
                ],
              ],
            );
          },
        ),
      ],
    );
  }

  static String _miles(int n) => n.toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );

  static String _lista(List<String> l) => l.length <= 1
      ? l.join()
      : '${l.sublist(0, l.length - 1).join(', ')} y ${l.last}';
}

class _Tramite extends StatelessWidget {
  const _Tramite(this.tramite);
  final TramitePaisano tramite;

  @override
  Widget build(BuildContext context) {
    final enlace = tramite.enlace;
    return TarjetaBorde(
      relleno: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      alTocar: enlace == null
          ? null
          : () => launchUrl(
              Uri.parse(enlace),
              mode: LaunchMode.externalApplication,
            ),
      child: Row(
        children: [
          CuadroIconoChico(
            icono: switch (tramite.categoria) {
              'Predial' => LucideIcons.creditCard,
              'Pasaportes y apostillas' => LucideIcons.squareUser,
              _ => LucideIcons.fileText,
            },
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tramite.titulo, style: Tipografia.subtitulo),
                if (tramite.detalle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(tramite.detalle, style: Tipografia.micro),
                ],
              ],
            ),
          ),
          if (enlace != null) ...[
            const SizedBox(width: 8),
            Icon(
              LucideIcons.arrowUpRight,
              size: 16,
              color: Colores.textoSecundario,
            ),
          ],
        ],
      ),
    );
  }
}

class CuadroIconoChico extends StatelessWidget {
  const CuadroIconoChico({super.key, required this.icono});
  final IconData icono;

  @override
  Widget build(BuildContext context) => Container(
    width: 38,
    height: 38,
    decoration: BoxDecoration(
      color: Colores.soft,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Icon(icono, size: 20, color: Theme.of(context).colorScheme.primary),
  );
}

class _EnVivo extends StatelessWidget {
  const _EnVivo({required this.transmision, required this.municipio});

  final Transmision transmision;
  final String municipio;

  @override
  Widget build(BuildContext context) {
    final t = transmision;
    return TarjetaBorde(
      relleno: EdgeInsets.zero,
      radio: Medidas.radioModulo,
      alTocar: () async {
        final url = t.url;
        if (url == null ||
            !await launchUrl(
              Uri.parse(url),
              mode: LaunchMode.externalApplication,
            )) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('El enlace de la transmisión aún no está listo.'),
              ),
            );
          }
        }
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 176,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment(-0.5, -1),
                end: Alignment(0.5, 1),
                colors: [Color(0xFF1B212B), Color(0xFF0B0E14)],
              ),
            ),
            child: Stack(
              children: [
                if (t.enVivo)
                  Positioned(
                    left: 14,
                    top: 14,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(9, 5, 11, 5),
                      decoration: BoxDecoration(
                        color: Colores.peligro,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'EN VIVO',
                            style: Tipografia.micro.copyWith(
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                Center(
                  child: Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.95),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      LucideIcons.play,
                      size: 22,
                      color: Colores.textoPrimario,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.titulo, style: Tipografia.cuerpo),
                const SizedBox(height: 4),
                Text(
                  t.enVivo
                      ? '${t.espectadores} personas viendo · ${t.lugar}'
                      : t.lugar,
                  style: Tipografia.micro,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NegocioEnvio extends StatelessWidget {
  const _NegocioEnvio({required this.comercio});

  final Comercio comercio;

  @override
  Widget build(BuildContext context) {
    final c = comercio;
    return TarjetaBorde(
      relleno: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(c.nombre, style: Tipografia.cuerpo)),
              if (c.aceptaUsd)
                Pastilla(
                  texto: 'Acepta USD',
                  fondo: Colores.exitoSuave,
                  color: Colores.exito,
                  radio: 7,
                ),
            ],
          ),
          if (c.descripcion.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(c.descripcion, style: Tipografia.micro),
          ],
          const SizedBox(height: 12),
          BotonWhatsApp(
            numero: c.whatsapp,
            mensaje:
                'Hola, quiero enviar un pedido a mi familia en Teocaltiche.',
          ),
          if (c.qboard != null) ...[
            const SizedBox(height: 8),
            Material(
              color: Colores.fondoInverso,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => launchUrl(
                  Uri.parse(c.qboard!),
                  mode: LaunchMode.externalApplication,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  child: Center(
                    child: Text(
                      'Qb Panel en línea',
                      style: Tipografia.subtitulo.copyWith(color: Colors.white),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Entrada a «Mándale algo»: regalos con pago y foto de entrega.
class _AbrirTienda extends StatelessWidget {
  const _AbrirTienda({required this.municipio});

  final String municipio;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return TarjetaBorde(
      relleno: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      alTocar: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => TiendaFamiliaPagina(municipio: municipio),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: primary,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(LucideIcons.gift, size: 20, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Mándale algo', style: Tipografia.cuerpo),
                const SizedBox(height: 2),
                Text(
                  'Flores, pasteles y despensa, con foto de entrega.',
                  style: Tipografia.micro,
                ),
              ],
            ),
          ),
          Icon(
            LucideIcons.chevronRight,
            size: 18,
            color: Colores.textoSecundario,
          ),
        ],
      ),
    );
  }
}
