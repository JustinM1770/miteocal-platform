import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../datos/modelos/aviso.dart';
import '../../nucleo/animacion/movimiento.dart';
import '../../nucleo/servicios/notificaciones.dart';
import '../../nucleo/tema/tema.dart';
import '../../nucleo/widgets/bento.dart';

/// Qué notificaciones quiere el vecino. Los avisos se siguen viendo en la
/// app: aquí solo se apaga la notificación.
class PreferenciasAvisosPagina extends StatefulWidget {
  const PreferenciasAvisosPagina({super.key});

  @override
  State<PreferenciasAvisosPagina> createState() =>
      _PreferenciasAvisosPaginaState();
}

class _PreferenciasAvisosPaginaState extends State<PreferenciasAvisosPagina> {
  final _n = Notificaciones.instancia;

  @override
  void initState() {
    super.initState();
    _n.cargarPreferencias().then((_) {
      if (mounted) setState(() {});
    });
  }

  Widget _fila(String clave, IconData icono, String titulo) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Burbuja(icono),
          const SizedBox(width: 12),
          Expanded(child: Text(titulo, style: Tipografia.cuerpo)),
          Switch.adaptive(
            value: _n.quiere(clave),
            activeTrackColor: Theme.of(context).colorScheme.primary,
            onChanged: (v) => setState(() {
              _n.preferir(clave, v);
            }),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => PantallaBento(
    titulo: 'Notificaciones',
    subtitulo: 'Los avisos siempre se ven en la app.',
    hijos: escalonar([
      Bento(
        relleno: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          children: [
            for (final s in Servicio.values)
              if (s != Servicio.proteccionCivil)
                _fila(s.name, s.icono, s.nombre),
          ],
        ),
      ),
      const SizedBox(height: 10),
      Bento(
        relleno: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          children: [
            _fila(
              Notificaciones.claveCamion,
              LucideIcons.clock,
              'El camión está por llegar',
            ),
            _fila(
              Notificaciones.claveReportes,
              LucideIcons.messageSquareText,
              'Avances de mis reportes',
            ),
          ],
        ),
      ),
    ]),
  );
}
