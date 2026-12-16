import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../datos/modelos/reporte.dart';
import '../../datos/repositorio.dart';
import '../../navegacion/pestanas.dart';
import '../../nucleo/animacion/movimiento.dart';
import '../../nucleo/tema/tema.dart';
import '../../nucleo/widgets/bento.dart';
import '../../nucleo/widgets/comunes.dart';
import '../../nucleo/widgets/shimmer_placeholders.dart';

IconData _icono(TipoReporte t) => switch (t) {
  TipoReporte.bache => LucideIcons.construction,
  TipoReporte.fuga => LucideIcons.droplets,
  TipoReporte.luminaria => LucideIcons.lightbulb,
  TipoReporte.basura => LucideIcons.trash2,
  TipoReporte.drenaje => LucideIcons.waves,
  TipoReporte.otro => LucideIcons.messageSquareText,
};

Color _color(EstadoReporte e) => switch (e) {
  EstadoReporte.recibido => Colores.textoSecundario,
  EstadoReporte.enProceso => Colores.aviso,
  EstadoReporte.resuelto => Colores.exito,
};

/// "12 dic, 14:05"
String _fecha(DateTime f) =>
    '${f.day} ${CajaFecha.meses[f.month - 1].toLowerCase()}, '
    '${f.hour}:${f.minute.toString().padLeft(2, '0')}';

/// Mis reportes: lo que el vecino envió y en qué va. Se actualiza solo
/// cuando el municipio responde desde el panel.
class MisReportesPagina extends StatefulWidget {
  const MisReportesPagina({super.key});

  @override
  State<MisReportesPagina> createState() => _MisReportesPaginaState();
}

class _MisReportesPaginaState extends State<MisReportesPagina> {
  late Stream<List<Reporte>> _reportes = context
      .read<Repositorio>()
      .misReportes();

  void _reportar() {
    final pestanas = context.read<Pestanas>();
    Navigator.of(context).popUntil((r) => r.isFirst);
    pestanas.ir(Pestanas.servicios);
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<Reporte>>(
    stream: _reportes,
    builder: (context, s) {
      final lista = s.data;
      final List<Widget> hijos;
      if (s.hasError && lista == null) {
        hijos = [
          _Mensaje(
            icono: LucideIcons.cloudOff,
            texto: 'No pudimos cargar tus reportes.',
            accion: 'Intentar de nuevo',
            alTocar: () => setState(
              () => _reportes = context.read<Repositorio>().misReportes(),
            ),
          ),
        ];
      } else if (lista == null) {
        hijos = const [ShimmerLista(cantidad: 3)];
      } else if (lista.isEmpty) {
        hijos = [
          _Mensaje(
            icono: LucideIcons.messageSquareText,
            texto: 'Cuando reportes algo, aquí verás en qué va.',
            accion: 'Hacer un reporte',
            alTocar: _reportar,
          ),
        ];
      } else {
        final abiertos = lista
            .where((r) => r.avance != EstadoReporte.resuelto)
            .toList();
        final resueltos = lista
            .where((r) => r.avance == EstadoReporte.resuelto)
            .toList();
        hijos = escalonar([
          for (final (titulo, grupo) in [
            ('En curso', abiertos),
            ('Resueltos', resueltos),
          ])
            if (grupo.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 8, 6, 10),
                child: Kicker(titulo),
              ),
              for (final r in grupo)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _Tarjeta(r),
                ),
            ],
        ]);
      }
      return PantallaBento(titulo: 'Mis reportes', hijos: hijos);
    },
  );
}

/// Las tres etapas, llenas hasta donde va.
class BarraAvance extends StatelessWidget {
  const BarraAvance(this.avance, {super.key});
  final EstadoReporte avance;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final e in EstadoReporte.values) ...[
        if (e.index > 0) const SizedBox(width: 5),
        Expanded(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 450),
            curve: Curves.easeOut,
            height: 5,
            decoration: BoxDecoration(
              color: e.index <= avance.index
                  ? _color(avance)
                  : Colores.fondoSutil,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ),
      ],
    ],
  );
}

class _Tarjeta extends StatelessWidget {
  const _Tarjeta(this.r);
  final Reporte r;

  @override
  Widget build(BuildContext context) => Bento(
    alTocar: () => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => ReportePagina(reporte: r))),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Viajero('icono-${r.id}', child: Burbuja(_icono(r.tipo), tam: 40)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Viajero(
                    'titulo-${r.id}',
                    child: Text(r.tipo.etiqueta, style: Tipografia.cuerpo),
                  ),
                  const SizedBox(height: 2),
                  Text(haceTiempo(r.creadoEn), style: Tipografia.micro),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Punto(_color(r.avance)),
            const SizedBox(width: 6),
            Text(r.avance.etiqueta, style: Tipografia.subtitulo),
          ],
        ),
        if (r.respuesta != null) ...[
          const SizedBox(height: 12),
          Text(
            r.respuesta!,
            style: Tipografia.leyenda,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
        // Lo resuelto ya no necesita mostrar avance
        if (r.avance != EstadoReporte.resuelto) ...[
          const SizedBox(height: 14),
          BarraAvance(r.avance),
        ],
      ],
    ),
  );
}

/// Un reporte: en qué va, qué respondió el municipio y lo que se envió.
class ReportePagina extends StatefulWidget {
  const ReportePagina({super.key, required this.reporte});
  final Reporte reporte;

  @override
  State<ReportePagina> createState() => _ReportePaginaState();
}

class _ReportePaginaState extends State<ReportePagina> {
  late final Stream<Reporte> _reporte = context
      .read<Repositorio>()
      .misReportes()
      .map(
        (l) =>
            l.where((r) => r.id == widget.reporte.id).firstOrNull ??
            widget.reporte,
      );

  void _copiar(String folio) {
    Clipboard.setData(ClipboardData(text: folio));
    HapticFeedback.selectionClick();
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Folio copiado')));
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<Reporte>(
    stream: _reporte,
    initialData: widget.reporte,
    builder: (context, s) {
      final r = s.data ?? widget.reporte;
      final pasos = [
        PasoReporte(estado: EstadoReporte.recibido, fecha: r.creadoEn),
        ...r.historial,
      ];
      // La respuesta ya va en el seguimiento; solo se muestra aparte si el
      // panel la escribió sin agregarla al historial
      final suelta =
          r.respuesta != null &&
          !r.historial.any((h) => h.mensaje == r.respuesta);
      return PantallaBento(
        titulo: r.tipo.etiqueta,
        viajeTitulo: 'titulo-${r.id}',
        subtitulo: r.colonia,
        hijos: escalonar([
          Bento(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Viajero(
                      'icono-${r.id}',
                      child: Burbuja(_icono(r.tipo), tam: 48),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        r.avance.etiqueta,
                        style: Tipografia.tituloPantalla,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                BarraAvance(r.avance),
                if (suelta) ...[
                  const SizedBox(height: 16),
                  Text(r.respuesta!, style: Tipografia.cuerpoNormal),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          Bento(
            child: Column(
              children: [
                for (final (i, p) in pasos.reversed.indexed)
                  _Paso(p, actual: i == 0, ultimo: i == pasos.length - 1),
              ],
            ),
          ),
          if (r.foto != null || r.descripcion.isNotEmpty) ...[
            const SizedBox(height: 10),
            Bento(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Kicker('Lo que enviaste'),
                  if (r.descripcion.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(r.descripcion, style: Tipografia.cuerpoNormal),
                  ],
                  if (r.foto != null) ...[
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Image.memory(
                        r.foto!,
                        height: 220,
                        fit: BoxFit.cover,
                        gaplessPlayback: true,
                        semanticLabel: 'Foto del reporte',
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          Bento(
            alTocar: () => _copiar(r.folio),
            child: Row(
              children: [
                Expanded(child: Text('Folio', style: Tipografia.leyenda)),
                Text(r.folio, style: Tipografia.cuerpo),
                const SizedBox(width: 10),
                Icon(
                  LucideIcons.copy,
                  size: 16,
                  color: Colores.textoSecundario,
                ),
              ],
            ),
          ),
        ]),
      );
    },
  );
}

class _Paso extends StatelessWidget {
  const _Paso(this.p, {required this.actual, required this.ultimo});
  final PasoReporte p;

  /// El más reciente: se lee primero, los demás quedan en gris.
  final bool actual;
  final bool ultimo;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Column(
          children: [
            const SizedBox(height: 6),
            Punto(_color(p.estado), tam: 9),
            if (!ultimo)
              Expanded(
                child: Container(
                  width: 1.5,
                  margin: const EdgeInsets.only(top: 6),
                  color: Colores.borde,
                ),
              ),
          ],
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: ultimo ? 0 : 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(p.estado.etiqueta, style: Tipografia.cuerpo),
                    ),
                    Text(_fecha(p.fecha), style: Tipografia.micro),
                  ],
                ),
                if (p.mensaje.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    p.mensaje,
                    style: actual
                        ? Tipografia.cuerpoNormal
                        : Tipografia.leyenda,
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class _Mensaje extends StatelessWidget {
  const _Mensaje({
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
