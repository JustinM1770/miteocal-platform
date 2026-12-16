import 'package:flutter/material.dart';

import '../tema/tema.dart';
import 'bento.dart';

/// Pantalla sin contenido: qué va aquí y qué hacer.
class MensajeCentro extends StatelessWidget {
  const MensajeCentro({
    super.key,
    required this.icono,
    required this.texto,
    required this.accion,
    required this.alTocar,
  });

  final IconData icono;
  final String texto;
  final String accion;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 90, 24, 0),
    child: Column(
      children: [
        Burbuja(icono, tam: 64, fondo: Colores.fondoTarjeta),
        const SizedBox(height: 18),
        Text(
          texto,
          textAlign: TextAlign.center,
          style: Tipografia.cuerpoNormal,
        ),
        const SizedBox(height: 22),
        BotonPildora(accion, alTocar: alTocar),
      ],
    ),
  );
}
