import 'package:flutter/material.dart';

import '../tema/tema.dart';
import 'bento.dart';
import 'botones.dart';

/// Tarjeta flotante que pregunta antes de algo importante. [alConfirmar]
/// regresa null si salió bien, o el mensaje de error para mostrarlo aquí
/// mismo sin cerrar. Da true solo si se confirmó y salió bien.
Future<bool> confirmar(
  BuildContext context, {
  required String titulo,
  required String texto,
  required String accion,
  required Future<String?> Function() alConfirmar,
  bool peligro = false,
}) async =>
    await showModalBottomSheet<bool>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      barrierColor: const Color(0x590A0D12),
      builder: (_) => _HojaConfirmar(
        titulo: titulo,
        texto: texto,
        accion: accion,
        alConfirmar: alConfirmar,
        peligro: peligro,
      ),
    ) ??
    false;

class _HojaConfirmar extends StatefulWidget {
  const _HojaConfirmar({
    required this.titulo,
    required this.texto,
    required this.accion,
    required this.alConfirmar,
    required this.peligro,
  });

  final String titulo;
  final String texto;
  final String accion;
  final Future<String?> Function() alConfirmar;
  final bool peligro;

  @override
  State<_HojaConfirmar> createState() => _HojaConfirmarState();
}

class _HojaConfirmarState extends State<_HojaConfirmar> {
  bool _ocupado = false;
  String? _error;

  Future<void> _confirmar() async {
    setState(() {
      _ocupado = true;
      _error = null;
    });
    final error = await widget.alConfirmar();
    if (!mounted) return;
    setState(() {
      _ocupado = false;
      _error = error;
    });
    if (error == null) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    // A medio borrar no se cierra
    canPop: !_ocupado,
    child: SafeArea(
      minimum: const EdgeInsets.all(12),
      child: Material(
        color: Colores.fondoTarjeta,
        borderRadius: BorderRadius.circular(28),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 26, 22, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(widget.titulo, style: Tipografia.titulo),
              const SizedBox(height: 8),
              Text(widget.texto, style: Tipografia.leyenda),
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
                child: _error == null
                    ? const SizedBox(width: double.infinity)
                    : Padding(
                        padding: const EdgeInsets.only(top: 14),
                        child: Text(
                          _error!,
                          style: Tipografia.subtitulo.copyWith(
                            color: Colores.peligro,
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: 22),
              BotonPildora(
                _ocupado ? 'Un momento…' : widget.accion,
                fondo: widget.peligro ? Colores.peligro : null,
                alTocar: _ocupado ? null : _confirmar,
              ),
              BotonTexto(
                texto: 'Cancelar',
                alPresionar: _ocupado
                    ? null
                    : () => Navigator.of(context).pop(false),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
