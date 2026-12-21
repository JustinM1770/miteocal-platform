import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../datos/modelos/regalo.dart';
import '../../datos/sesion.dart';
import '../../nucleo/tema/tema.dart';

/// La foto del regalo. Mientras el negocio no sube la suya, un bloque de
/// su color con la leyenda.
class FotoRegalo extends StatelessWidget {
  const FotoRegalo({
    super.key,
    required this.color,
    required this.leyenda,
    this.alto = 104,
    this.radio = 16,
    this.icono,
  });

  final int color;
  final String leyenda;
  final double alto;
  final double radio;
  final IconData? icono;

  @override
  Widget build(BuildContext context) {
    final fondo = Color(color);
    final claro = fondo.computeLuminance() > 0.45;
    final tinta = claro ? const Color(0xB30E1116) : const Color(0xE6FFFFFF);
    return Container(
      height: alto,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radio),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(fondo, Colors.white, 0.08)!,
            Color.lerp(fondo, Colors.black, 0.08)!,
          ],
        ),
      ),
      padding: const EdgeInsets.fromLTRB(11, 10, 11, 9),
      child: Stack(
        children: [
          if (icono != null)
            Center(
              child: Icon(icono, size: 30, color: tinta.withValues(alpha: 0.6)),
            ),
          Align(
            alignment: Alignment.bottomLeft,
            child: Text(
              leyenda.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Tipografia.etiqueta.copyWith(color: tinta, fontSize: 10),
            ),
          ),
        ],
      ),
    );
  }
}

/// Pesos si el celular es de México; dólares si es de otro país.
Moneda monedaDe(BuildContext context) =>
    Moneda.de(context.read<Sesion>().perfil?.telefono ?? '');

/// «$525», o desde fuera de México «$29 USD ≈ $525»
class PrecioRegalo extends StatelessWidget {
  const PrecioRegalo({super.key, required this.regalo, this.grande = false});

  final Regalo regalo;
  final bool grande;

  @override
  Widget build(BuildContext context) {
    if (monedaDe(context) == Moneda.mxn) {
      return Text(
        pesos(regalo.mxn),
        style: grande ? Tipografia.titulo : Tipografia.cuerpo,
      );
    }
    if (grande) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('\$${regalo.usd} USD', style: Tipografia.titulo),
          Text('≈ ${pesos(regalo.mxn)} MXN', style: Tipografia.micro),
        ],
      );
    }
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: '\$${regalo.usd} USD', style: Tipografia.cuerpo),
          TextSpan(text: '  ≈ ${pesos(regalo.mxn)}', style: Tipografia.micro),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

/// Fila de opciones para elegir una («Fresa · Durazno · Chocolate»).
class Opciones extends StatelessWidget {
  const Opciones({
    super.key,
    required this.opciones,
    required this.elegida,
    required this.alElegir,
    this.sobreTarjeta = false,
  });

  final List<String> opciones;
  final String elegida;
  final ValueChanged<String> alElegir;

  /// Sobre fondo blanco los chips sin elegir van grises.
  final bool sobreTarjeta;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final o in opciones)
          Semantics(
            button: true,
            selected: o == elegida,
            child: GestureDetector(
              onTap: () => alElegir(o),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(
                  horizontal: 15,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: o == elegida
                      ? Colores.fondoInverso
                      : sobreTarjeta
                      ? Colores.fondoSutil
                      : Colores.fondoTarjeta,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  o,
                  style: Tipografia.subtitulo.copyWith(
                    color: o == elegida
                        ? Colores.textoInverso
                        : Colores.textoPrimario,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Franja verde: la promesa que da confianza a distancia.
class Garantia extends StatelessWidget {
  const Garantia({super.key});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: Colores.exitoSuave,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        const Icon(LucideIcons.camera, size: 17, color: Colores.exito),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            'Entrega con foto · Si no llega, te regresamos tu dinero',
            style: Tipografia.subtitulo.copyWith(color: Colores.exito),
          ),
        ),
      ],
    ),
  );
}

/// «tu mamá» → «Tu mamá»
String conMayuscula(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
