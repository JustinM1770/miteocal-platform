import 'package:flutter/material.dart';

import '../../datos/modelos/pedido.dart';
import '../familia/comun.dart' show FotoRegalo;

/// Foto real (portada del negocio o de un producto) y, si no hay o no carga,
/// el bloque de color de siempre.
class FotoNegocio extends StatelessWidget {
  const FotoNegocio({
    super.key,
    required this.url,
    required this.color,
    required this.leyenda,
    this.alto = 104,
    this.ancho,
    this.radio = 16,
  });

  final String? url;
  final int color;
  final String leyenda;
  final double alto;
  final double? ancho;
  final double radio;

  @override
  Widget build(BuildContext context) {
    final respaldo = FotoRegalo(
      color: color,
      leyenda: leyenda,
      alto: alto,
      radio: radio,
    );
    final u = url;
    if (u == null) return respaldo;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radio),
      child: SizedBox(
        height: alto,
        width: ancho ?? double.infinity,
        child: Image.network(
          u,
          fit: BoxFit.cover,
          frameBuilder: (context, hijo, cuadro, sincrono) =>
              sincrono || cuadro != null
              ? hijo
              : ColoredBox(color: Color(color).withValues(alpha: 0.25)),
          errorBuilder: (_, _, _) => respaldo,
        ),
      ),
    );
  }
}

/// La foto que representa al negocio: su portada o, si no subió, la del
/// primer producto que tenga.
String? fotoDe(Tienda t) =>
    t.portada ?? t.menu.map((p) => p.imagen).whereType<String>().firstOrNull;
