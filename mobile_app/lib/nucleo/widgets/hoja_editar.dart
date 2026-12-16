import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tema/tema.dart';
import 'bento.dart';
import 'campos.dart';

/// Tarjeta flotante para cambiar un solo dato, con el teclado ya abierto.
/// Regresa el texto nuevo, o null si se cerró sin guardar.
Future<String?> editarDato(
  BuildContext context, {
  required String titulo,
  required String valor,
  required bool Function(String) valido,
  String? nota,
  String? pista,
  String? prefijo,
  TextInputType? teclado,
  List<TextInputFormatter>? formatos,
  TextCapitalization capitalizacion = TextCapitalization.none,
  Iterable<String>? autocompletar,
}) => showModalBottomSheet<String>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  elevation: 0,
  barrierColor: const Color(0x590A0D12),
  builder: (_) => _HojaEditar(
    titulo: titulo,
    valor: valor,
    valido: valido,
    nota: nota,
    campo: (c, alCambiar) => Entrada(
      controlador: c,
      pista: pista,
      prefijo: prefijo,
      teclado: teclado,
      formatos: formatos,
      capitalizacion: capitalizacion,
      autocompletar: autocompletar,
      accion: TextInputAction.done,
      enfocar: true,
      alCambiar: alCambiar,
    ),
  ),
);

class _HojaEditar extends StatefulWidget {
  const _HojaEditar({
    required this.titulo,
    required this.valor,
    required this.valido,
    required this.campo,
    this.nota,
  });

  final String titulo;
  final String valor;
  final String? nota;
  final bool Function(String) valido;
  final Widget Function(TextEditingController, ValueChanged<String>) campo;

  @override
  State<_HojaEditar> createState() => _HojaEditarState();
}

class _HojaEditarState extends State<_HojaEditar> {
  late final _texto = TextEditingController(text: widget.valor);

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nuevo = _texto.text.trim();
    final listo = nuevo != widget.valor && widget.valido(nuevo);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        minimum: const EdgeInsets.all(12),
        child: Material(
          color: Colores.fondoTarjeta,
          borderRadius: BorderRadius.circular(28),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(widget.titulo, style: Tipografia.titulo),
                if (widget.nota != null) ...[
                  const SizedBox(height: 4),
                  Text(widget.nota!, style: Tipografia.leyenda),
                ],
                const SizedBox(height: 16),
                widget.campo(_texto, (_) => setState(() {})),
                const SizedBox(height: 16),
                BotonPildora(
                  'Guardar',
                  alTocar: listo
                      ? () => Navigator.of(context).pop(nuevo)
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
