import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../datos/modelos/agua.dart';
import '../../../datos/modelos/colonia.dart';
import '../../../nucleo/animacion/movimiento.dart';
import '../../../nucleo/tema/tema.dart';
import '../../../nucleo/widgets/bento.dart';

/// Tarjeta principal de Inicio (Figma «01 · Inicio — Bento»): negra, con el
/// estado del agua de la zona del vecino. Tiene que verse bien también sin dato.
class HeroAgua extends StatelessWidget {
  const HeroAgua({
    super.key,
    required this.estado,
    required this.color,
    this.colonia,
    this.alDetalle,
  });

  /// null = el municipio todavía no publicó el estado de hoy.
  final EstadoAgua? estado;
  final Color color;
  final Colonia? colonia;
  final VoidCallback? alDetalle;

  @override
  Widget build(BuildContext context) {
    final e = estado;
    final c = colonia;
    final zona = c?.nombre ?? 'Tu colonia';

    // Fondo con la paleta de la administración: rojo sin servicio, azul con
    // servicio, gris si no hay dato del pozo
    final (fondo, estadoTxt) = e == null || e.sinDato
        ? (const Color(0xFF585856), 'Sin dato')
        : e.activo
        ? (Colores.marcaAzul, 'Servicio activo')
        : (Colores.marcaRojo, 'Sin servicio');

    final horario = c != null && c.horarioAgua.isNotEmpty
        ? c.horarioAgua
        : e?.horario ?? '';
    final titulo = e == null
        ? 'Sin publicar hoy'
        : e.sinDato
        ? 'Sin información del pozo'
        : e.activo
        ? (horario.isEmpty ? 'Hay agua' : horario)
        : e.horaEstimada != null
        ? 'Vuelve hoy\n~${e.horaEstimada}'
        : 'Sin servicio';
    final detalle = e == null
        ? 'El municipio todavía no publica el estado de hoy.'
        : e.mensaje.isNotEmpty && !e.activo
        ? e.mensaje
        : c != null && c.pozo.isNotEmpty
        ? 'Pozo ${c.pozo} · abastece ${c.nombre}'
        : '';

    return Presionable(
      alTocar: alDetalle,
      radio: 28,
      escala: 0.98,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
        decoration: BoxDecoration(
          color: fondo,
          borderRadius: BorderRadius.circular(28),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Kicker(
                    'Agua · $zona',
                    color: Colores.textoInverso.withValues(alpha: 0.8),
                  ),
                ),
                const Punto(Colores.textoInverso),
                const SizedBox(width: 6),
                Text(
                  estadoTxt,
                  style: Tipografia.subtitulo.copyWith(
                    color: Colores.textoInverso,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              titulo,
              style: Tipografia.display.copyWith(
                color: Colores.textoInverso,
                fontSize: 40,
                height: 1.0,
                letterSpacing: -1.6,
              ),
            ),
            if (detalle.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                detalle,
                style: Tipografia.cuerpoNormal.copyWith(
                  color: Colores.textoInverso.withValues(alpha: 0.85),
                  fontSize: 14,
                ),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    e?.actualizadoEn != null
                        ? 'Actualizado ${haceTiempo(e!.actualizadoEn!)}'
                        : horario.isNotEmpty
                        ? 'Horario $horario'
                        : '',
                    style: Tipografia.leyenda.copyWith(
                      color: Colores.textoInverso.withValues(alpha: 0.7),
                      fontSize: 12,
                    ),
                  ),
                ),
                if (alDetalle != null)
                  Material(
                    color: Colores.textoInverso,
                    borderRadius: BorderRadius.circular(99),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(99),
                      onTap: alDetalle,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 9,
                        ),
                        child: Row(
                          children: [
                            Text(
                              'Ver detalle',
                              style: Tipografia.subtitulo.copyWith(
                                color: fondo,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Icon(
                              LucideIcons.arrowUpRight,
                              size: 14,
                              color: fondo,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
