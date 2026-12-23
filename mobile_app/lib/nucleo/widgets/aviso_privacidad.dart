import 'package:flutter/material.dart';

import '../tema/tema.dart';
import 'vidrio.dart';

/// Resumen del aviso de privacidad (registro y perfil).
Future<void> mostrarAvisoPrivacidad(BuildContext context) => showDialog<void>(
  context: context,
  barrierColor: barreraVidrio,
  builder: (context) => DialogoVidrio(
    title: Text('Aviso de privacidad', style: Tipografia.titulo),
    content: Text(
      'El municipio usa tu nombre, teléfono y colonia solo para mostrarte avisos de tu zona '
      'y dar seguimiento a tus reportes. No se venden ni se comparten con terceros. '
      'Puedes borrarlos cuando quieras desde Mi perfil, en «Eliminar mi cuenta».\n\n'
      'El texto completo lo publica el ayuntamiento.',
      style: Tipografia.leyenda,
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Entendido'),
      ),
    ],
  ),
);
