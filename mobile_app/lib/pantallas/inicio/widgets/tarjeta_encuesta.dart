import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../datos/modelos/encuesta.dart';
import '../../../datos/repositorio.dart';
import '../../../nucleo/animacion/movimiento.dart';
import '../../../nucleo/tema/tema.dart';
import '../../../nucleo/widgets/bento.dart';

/// La encuesta abierta del municipio, para votar con un toque. Después del
/// voto queda marcada la opción elegida; el resultado lo publica el
/// municipio.
class TarjetaEncuesta extends StatefulWidget {
  const TarjetaEncuesta({super.key, required this.encuesta, this.colonia});
  final Encuesta encuesta;
  final String? colonia;

  @override
  State<TarjetaEncuesta> createState() => _TarjetaEncuestaState();
}

class _TarjetaEncuestaState extends State<TarjetaEncuesta> {
  late final Repositorio _repo = context.read<Repositorio>();
  int? _voto;
  int? _enviando;
  bool _cargado = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _repo
        .miVotoEncuesta(widget.encuesta.id)
        .then((v) {
          if (mounted) {
            setState(() {
              _voto = v;
              _cargado = true;
            });
          }
        })
        .catchError((Object _) {
          if (mounted) setState(() => _cargado = true);
        });
  }

  Future<void> _votar(int i) async {
    if (_voto != null || _enviando != null) return;
    setState(() {
      _enviando = i;
      _error = null;
    });
    try {
      await _repo.votarEncuesta(widget.encuesta.id, i, colonia: widget.colonia);
      if (mounted) setState(() => _voto = i);
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'No se pudo enviar tu voto. Intenta de nuevo.');
      }
    } finally {
      if (mounted) setState(() => _enviando = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.encuesta;
    final primary = Theme.of(context).colorScheme.primary;
    final c = e.cierraEn;
    return Bento(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(child: Kicker('Encuesta del municipio')),
              if (c != null)
                Text('Cierra ${c.day}/${c.month}', style: Tipografia.leyenda),
            ],
          ),
          const SizedBox(height: 8),
          Text(e.pregunta, style: Tipografia.titulo),
          const SizedBox(height: 12),
          for (final (i, o) in e.opciones.indexed) ...[
            _Opcion(
              texto: o,
              elegida: _voto == i,
              apagada: _voto != null && _voto != i,
              cargando: _enviando == i,
              color: primary,
              alTocar: _cargado && _voto == null ? () => _votar(i) : null,
            ),
            const SizedBox(height: 8),
          ],
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: Text(
              _error ??
                  (_voto != null
                      ? 'Gracias. Tu voto es anónimo y cuenta una sola vez.'
                      : 'Un voto por teléfono.'),
              key: ValueKey('${_voto}_$_error'),
              style: Tipografia.leyenda.copyWith(
                color: _error != null ? Colores.peligro : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Opcion extends StatelessWidget {
  const _Opcion({
    required this.texto,
    required this.elegida,
    required this.apagada,
    required this.cargando,
    required this.color,
    required this.alTocar,
  });
  final String texto;
  final bool elegida, apagada, cargando;
  final Color color;
  final VoidCallback? alTocar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: alTocar != null,
      selected: elegida,
      child: Presionable(
        radio: 16,
        alTocar: alTocar,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            color: elegida ? color : Colores.fondoSutil,
            borderRadius: BorderRadius.circular(16),
          ),
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 260),
            opacity: apagada ? 0.45 : 1,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    texto,
                    style: Tipografia.cuerpo.copyWith(
                      fontWeight: FontWeight.w600,
                      color: elegida ? Colores.textoInverso : null,
                    ),
                  ),
                ),
                if (cargando)
                  SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colores.textoSecundario,
                    ),
                  )
                else if (elegida)
                  const Icon(
                    LucideIcons.check,
                    size: 18,
                    color: Colores.textoInverso,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
