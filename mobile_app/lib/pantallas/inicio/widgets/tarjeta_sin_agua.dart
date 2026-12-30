import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../datos/modelos/sin_agua.dart';
import '../../../datos/repositorio.dart';
import '../../../nucleo/servicios/hapticos.dart';
import '../../../nucleo/tema/tema.dart';
import '../../../nucleo/widgets/bento.dart';

/// «¿En tu casa no hay agua?» bajo la tarjeta de agua de Inicio. Un toque
/// avisa al municipio aunque nadie haya publicado; con semanas de avisos el
/// panel aprende cuándo suele faltar en cada pozo.
class TarjetaSinAgua extends StatefulWidget {
  const TarjetaSinAgua({
    super.key,
    required this.coloniaId,
    required this.coloniaNombre,
    required this.municipioYaSabe,
  });

  final String coloniaId;
  final String coloniaNombre;

  /// El municipio ya publicó «Sin servicio»: no hace falta preguntar, solo
  /// se muestra si el vecino ya había avisado (para «Ya regresó»).
  final bool municipioYaSabe;

  @override
  State<TarjetaSinAgua> createState() => _TarjetaSinAguaState();
}

class _TarjetaSinAguaState extends State<TarjetaSinAgua> {
  static const _llave = 'aviso_sin_agua';

  AvisoSinAgua? _aviso;
  bool _leido = false;
  bool _enviando = false;
  Stream<int>? _vecinos;

  @override
  void initState() {
    super.initState();
    _leer();
  }

  Future<void> _leer() async {
    final prefs = await SharedPreferences.getInstance();
    final texto = prefs.getString(_llave);
    AvisoSinAgua? a;
    try {
      a = texto == null
          ? null
          : AvisoSinAgua.desdeMapa(jsonDecode(texto) as Map<String, dynamic>);
    } catch (_) {
      a = null;
    }
    if (a != null &&
        (!a.vigenteEn(DateTime.now()) || a.coloniaId != widget.coloniaId)) {
      a = null;
      await prefs.remove(_llave);
    }
    if (!mounted) return;
    setState(() {
      _aviso = a;
      _leido = true;
      if (a != null) _vecinos = _repo.vecinosSinAgua(widget.coloniaId);
    });
  }

  Repositorio get _repo => context.read<Repositorio>();

  void _mensaje(String t) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  Future<void> _avisar() async {
    setState(() => _enviando = true);
    try {
      final a = await _repo.avisarSinAgua(widget.coloniaId);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_llave, jsonEncode(a.aMapa()));
      Hapticos.exito();
      if (mounted) {
        setState(() {
          _aviso = a;
          _vecinos = _repo.vecinosSinAgua(widget.coloniaId);
        });
      }
    } on AvisoSinAguaReciente {
      _mensaje('Ya avisaste hace poco. Gracias, el municipio ya lo tiene.');
    } catch (_) {
      _mensaje('No se pudo avisar. Revisa tu señal e inténtalo de nuevo.');
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  Future<void> _regreso() async {
    final a = _aviso;
    if (a == null) return;
    setState(() => _enviando = true);
    try {
      await _repo.yaRegresoElAgua(a);
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_llave);
      Hapticos.exito();
      if (mounted) setState(() => _aviso = null);
      _mensaje('Qué bueno. Gracias por avisar.');
    } catch (_) {
      _mensaje('No se pudo guardar. Inténtalo de nuevo.');
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_leido) return const SizedBox.shrink();
    final a = _aviso;
    if (a == null && widget.municipioYaSabe) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colores.fondoTarjeta,
          borderRadius: BorderRadius.circular(Medidas.radioTarjeta),
        ),
        child: a == null ? _pregunta() : _avisado(),
      ),
    );
  }

  Widget _pregunta() => Row(
    children: [
      Burbuja.tinte(LucideIcons.dropletOff, Colores.marcaAzul, tam: 44),
      const SizedBox(width: 14),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '¿En tu casa no hay agua?',
              style: Tipografia.cuerpo.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 2),
            Text(
              'Avísanos con un toque, aunque el municipio no lo haya publicado.',
              style: Tipografia.leyenda,
            ),
          ],
        ),
      ),
      const SizedBox(width: 10),
      Semantics(
        button: true,
        label: 'No tengo agua',
        child: Material(
          color: Colores.textoPrimario,
          borderRadius: BorderRadius.circular(99),
          child: InkWell(
            borderRadius: BorderRadius.circular(99),
            onTap: _enviando ? null : _avisar,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: _enviando
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colores.fondoTarjeta,
                      ),
                    )
                  : Text(
                      'No tengo',
                      style: Tipografia.subtitulo.copyWith(
                        color: Colores.fondoTarjeta,
                      ),
                    ),
            ),
          ),
        ),
      ),
    ],
  );

  Widget _avisado() => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Burbuja.tinte(LucideIcons.circleCheck, Colores.exito, tam: 44),
      const SizedBox(width: 14),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Gracias, ya avisaste',
              style: Tipografia.cuerpo.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 2),
            StreamBuilder<int>(
              stream: _vecinos,
              builder: (context, s) {
                final otros = (s.data ?? 1) - 1;
                return Text(
                  otros > 0
                      ? 'Tú y $otros vecino${otros == 1 ? '' : 's'} de '
                            '${widget.coloniaNombre} avisaron en la última '
                            'hora. Agua Potable ya lo ve en el panel.'
                      : 'Agua Potable ya lo ve en el panel.',
                  style: Tipografia.leyenda,
                );
              },
            ),
            const SizedBox(height: 8),
            GestureDetector(
              onTap: _enviando ? null : _regreso,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  'Ya regresó el agua',
                  style: Tipografia.subtitulo.copyWith(
                    color: Colores.marcaAzul,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}
