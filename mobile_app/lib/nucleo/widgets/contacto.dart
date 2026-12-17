import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../animacion/movimiento.dart';
import '../tema/tema.dart';
import 'comunes.dart';

/// Llamar o escribir a quien publicó el anuncio. [numero]: 10 dígitos.
class BotonesContacto extends StatelessWidget {
  const BotonesContacto({super.key, required this.numero, this.mensaje = ''});

  final String? numero;
  final String mensaje;

  @override
  Widget build(BuildContext context) {
    final n = numero;
    if (n == null) {
      return const Vacio(texto: 'Este anuncio no dejó un teléfono.');
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BotonWhatsApp(numero: n, mensaje: mensaje),
        const SizedBox(height: 10),
        BotonSuave(
          'Llamar',
          icono: LucideIcons.phone,
          alTocar: () => llamar(n),
        ),
      ],
    );
  }
}

/// Abre el marcador con un número de México (toma los últimos 10 dígitos).
Future<void> llamar(String numero) {
  final d = numero.replaceAll(RegExp(r'\D'), '');
  final diez = d.length > 10 ? d.substring(d.length - 10) : d;
  return launchUrl(Uri.parse('tel:+52$diez'));
}

/// Botón secundario, del alto del de WhatsApp.
class BotonSuave extends StatelessWidget {
  const BotonSuave(
    this.texto, {
    super.key,
    required this.icono,
    required this.alTocar,
    this.fondo,
    this.color,
  });

  final String texto;
  final IconData icono;
  final VoidCallback alTocar;
  final Color? fondo;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Colores.textoPrimario;
    return Semantics(
      button: true,
      child: Presionable(
        alTocar: alTocar,
        radio: 12,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: fondo ?? Colores.fondoSutil,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icono, size: 17, color: c),
              const SizedBox(width: 8),
              Text(texto, style: Tipografia.subtitulo.copyWith(color: c)),
            ],
          ),
        ),
      ),
    );
  }
}
