import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../datos/modelos/aviso.dart';
import '../../../nucleo/animacion/movimiento.dart';
import '../../../nucleo/tema/tema.dart';
import '../../avisos/aviso_pagina.dart';

/// Alerta de Protección Civil arriba de Inicio. Rojo, una sola (la más
/// grave y reciente) y se puede cerrar; si el municipio publica otra,
/// vuelve a aparecer.
class BannerAlerta extends StatefulWidget {
  const BannerAlerta({super.key, required this.alertas});

  /// Ya filtradas: vigentes y para la colonia del vecino.
  final List<Aviso> alertas;

  @override
  State<BannerAlerta> createState() => _BannerAlertaState();
}

class _BannerAlertaState extends State<BannerAlerta> {
  static const _clave = 'alertas_cerradas';
  Set<String> _cerradas = {};

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted) {
        setState(() => _cerradas = {...p.getStringList(_clave) ?? const []});
      }
    });
  }

  Future<void> _cerrar(String id) async {
    setState(() => _cerradas = {..._cerradas, id});
    final p = await SharedPreferences.getInstance();
    await p.setStringList(_clave, _cerradas.toList());
  }

  static int _peso(Aviso a) => switch (a.nivel) {
    'Emergencia' => 0,
    'Alerta' => 1,
    _ => 2,
  };

  @override
  Widget build(BuildContext context) {
    final abiertas =
        widget.alertas.where((a) => !_cerradas.contains(a.id)).toList()..sort(
          (a, b) => _peso(a) != _peso(b)
              ? _peso(a).compareTo(_peso(b))
              : b.publicadoEn.compareTo(a.publicadoEn),
        );
    final a = abiertas.firstOrNull;
    return AnimatedSize(
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 240),
        child: a == null
            ? const SizedBox(width: double.infinity, key: ValueKey('nada'))
            : Padding(
                key: ValueKey(a.id),
                padding: const EdgeInsets.only(bottom: 10),
                child: _Tarjeta(
                  a,
                  mas: abiertas.length - 1,
                  alCerrar: () => _cerrar(a.id),
                ),
              ),
      ),
    );
  }
}

class _Tarjeta extends StatelessWidget {
  const _Tarjeta(this.a, {required this.mas, required this.alCerrar});
  final Aviso a;
  final int mas;
  final VoidCallback alCerrar;

  @override
  Widget build(BuildContext context) {
    const blanco = Colores.textoInverso;
    final cabeza = [
      'Protección Civil',
      a.nivel ?? 'Alerta',
      if (mas > 0) '+$mas',
    ].join(' · ');
    return Presionable(
      radio: 24,
      alTocar: () => Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => AvisoPagina(aviso: a))),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 16),
        decoration: BoxDecoration(
          // Aviso en naranja; Alerta y Emergencia en rojo
          color: a.nivel == 'Aviso' ? Colores.aviso : Colores.peligro,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(LucideIcons.siren, color: blanco, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    cabeza.toUpperCase(),
                    style: Tipografia.etiqueta.copyWith(
                      color: blanco.withValues(alpha: 0.85),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    a.titulo,
                    style: Tipografia.titulo.copyWith(color: blanco),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if ((a.recomendacion ?? a.mensaje).isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      a.recomendacion ?? a.mensaje,
                      style: Tipografia.leyenda.copyWith(
                        color: blanco.withValues(alpha: 0.88),
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
            IconButton(
              onPressed: alCerrar,
              tooltip: 'Ocultar',
              icon: Icon(
                LucideIcons.x,
                color: blanco.withValues(alpha: 0.8),
                size: 18,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
