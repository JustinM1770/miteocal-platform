import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../datos/modelos/reporte.dart';
import '../../nucleo/servicios/conexion.dart';
import '../../nucleo/tema/tema.dart';
import '../../nucleo/widgets/botones.dart';
import '../perfil/mis_reportes_pagina.dart';
import '../../nucleo/widgets/vidrio.dart';

/// 08 · Reporte enviado: modal con el folio de seguimiento.
Future<void> mostrarReporteEnviado(BuildContext context, Reporte reporte) {
  return showDialog<void>(
    context: context,
    barrierColor: barreraVidrio,
    builder: (context) => Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 32),
      child: SuperficieVidrio(
        radio: 22,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 62,
                height: 62,
                decoration: BoxDecoration(
                  color: Colores.exitoSuave,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  LucideIcons.check,
                  size: 30,
                  color: Colores.exito,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                Conexion.instancia.enLinea.value
                    ? 'Reporte enviado'
                    : 'Reporte guardado',
                style: Tipografia.tituloPantalla,
              ),
              const SizedBox(height: 5),
              Text(
                Conexion.instancia.enLinea.value
                    ? 'El municipio atenderá tu reporte de ${reporte.tipo.etiqueta.toLowerCase()} en ${reporte.colonia}.'
                    : 'No tienes señal. Lo mandamos solo en cuanto vuelva; no cierres sesión mientras.',
                textAlign: TextAlign.center,
                style: Tipografia.leyenda,
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 16),
                decoration: BoxDecoration(
                  color: Colores.fondoSutil,
                  borderRadius: BorderRadius.circular(Medidas.radioBoton),
                ),
                child: Column(
                  children: [
                    Text('NÚMERO DE FOLIO', style: Tipografia.etiqueta),
                    const SizedBox(height: 4),
                    SelectableText(
                      reporte.folio,
                      style: Tipografia.tituloPantalla.copyWith(
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Respuesta estimada: 24 – 72 hrs',
                      style: Tipografia.micro,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              BotonPrimario(
                texto: 'Entendido',
                relleno: 14,
                alPresionar: () => Navigator.of(context).pop(),
              ),
              BotonTexto(
                texto: 'Ver en qué va',
                alPresionar: () => Navigator.of(context).pushReplacement(
                  MaterialPageRoute<void>(
                    builder: (_) => ReportePagina(reporte: reporte),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
