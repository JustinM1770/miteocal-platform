import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../nucleo/servicios/acceso.dart';
import '../../nucleo/tema/tema.dart';
import '../../nucleo/widgets/botones.dart';
import '../../nucleo/widgets/campos.dart';
import 'colonia_pagina.dart';
import 'flujo_registro.dart';

/// 11 · Verificación SMS
///
/// En demo acepta cualquier código de 4 dígitos. Con ACCESO=sms manda uno
/// real de 6 (ver nucleo/servicios/acceso.dart).
class VerificacionPagina extends StatefulWidget {
  const VerificacionPagina({
    super.key,
    required this.borrador,
    this.alVerificar,
  });

  final BorradorRegistro borrador;

  /// Qué hacer con el teléfono ya verificado. Sin esto sigue el registro
  /// (elegir colonia); «Ya tengo cuenta» lo usa para recuperar el perfil.
  final void Function(BuildContext context)? alVerificar;

  static const digitos = accesoPorSms ? 6 : 4;

  @override
  State<VerificacionPagina> createState() => _VerificacionPaginaState();
}

class _VerificacionPaginaState extends State<VerificacionPagina> {
  final _codigo = TextEditingController();
  final _foco = FocusNode();
  Timer? _reloj;
  int _segundos = 45;
  final _sms = AccesoSms();
  bool _ocupado = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _pedirCodigo();
    WidgetsBinding.instance.addPostFrameCallback((_) => _foco.requestFocus());
  }

  Future<void> _pedirCodigo() async {
    _iniciarReloj();
    if (!accesoPorSms) return;
    setState(() => _error = null);
    try {
      if (await _sms.enviar(widget.borrador.telefono) && mounted) _seguir();
    } on ErrorAcceso catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    }
  }

  void _iniciarReloj() {
    _reloj?.cancel();
    setState(() => _segundos = 45);
    _reloj = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_segundos <= 1) t.cancel();
      if (mounted) setState(() => _segundos--);
    });
  }

  @override
  void dispose() {
    _reloj?.cancel();
    _codigo.dispose();
    _foco.dispose();
    super.dispose();
  }

  String get _telefonoBonito {
    final t = widget.borrador.telefono;
    if (t.length != 10) return '+52 $t';
    return '+52 ${t.substring(0, 3)} ${t.substring(3, 6)} ${t.substring(6)}';
  }

  Future<void> _verificar() async {
    if (_ocupado) return;
    _foco.unfocus();
    if (accesoPorSms) {
      setState(() {
        _ocupado = true;
        _error = null;
      });
      try {
        await _sms.verificar(_codigo.text);
      } on ErrorAcceso catch (e) {
        if (!mounted) return;
        setState(() {
          _error = e.mensaje;
          _ocupado = false;
          _codigo.clear();
        });
        _foco.requestFocus();
        return;
      }
      if (!mounted) return;
      setState(() => _ocupado = false);
    }
    _seguir();
  }

  void _seguir() {
    final propio = widget.alVerificar;
    if (propio != null) return propio(context);
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ColoniaPagina(borrador: widget.borrador),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final codigo = _codigo.text;
    const n = VerificacionPagina.digitos;

    return PantallaRegistro(
      contenido: [
        Row(
          children: [
            const BotonVolver(),
            if (widget.alVerificar == null) ...[
              const SizedBox(width: 12),
              const Progreso(paso: 2),
            ],
          ],
        ),
        const SizedBox(height: 28),
        Text('Verifica tu teléfono', style: Tipografia.tituloPantalla),
        const SizedBox(height: 8),
        Text(
          'Enviamos un código de $n dígitos al $_telefonoBonito',
          style: Tipografia.leyenda,
        ),
        const SizedBox(height: 28),
        // Un solo campo invisible recibe el teclado; las cajas solo dibujan.
        GestureDetector(
          onTap: () => _foco.requestFocus(),
          child: Stack(
            children: [
              Row(
                children: [
                  for (var i = 0; i < n; i++) ...[
                    if (i > 0) const SizedBox(width: 12),
                    Expanded(
                      child: Container(
                        height: 64,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: i == codigo.length
                              ? Colores.fondoTarjeta
                              : Colores.fondoSutil,
                          borderRadius: BorderRadius.circular(
                            Medidas.radioBoton,
                          ),
                          border: i == codigo.length
                              ? Border.all(color: primary, width: 1.8)
                              : null,
                        ),
                        child: i < codigo.length
                            ? Text(codigo[i], style: Tipografia.tituloPantalla)
                            : i == codigo.length
                            ? Container(width: 2, height: 24, color: primary)
                            : null,
                      ),
                    ),
                  ],
                ],
              ),
              Positioned.fill(
                child: Opacity(
                  opacity: 0,
                  child: TextField(
                    controller: _codigo,
                    focusNode: _foco,
                    keyboardType: TextInputType.number,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(n),
                    ],
                    onChanged: (v) {
                      setState(() {});
                      if (v.length == n) _verificar();
                    },
                    showCursor: false,
                    enableInteractiveSelection: false,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        Center(
          child: _segundos > 0
              ? Text(
                  'Reenviar código en 0:${_segundos.toString().padLeft(2, '0')}',
                  style: Tipografia.micro,
                )
              : GestureDetector(
                  onTap: _pedirCodigo,
                  child: Text(
                    'Reenviar código',
                    style: Tipografia.micro.copyWith(color: primary),
                  ),
                ),
        ),
        const SizedBox(height: 12),
        Center(
          child: Text(
            _error ??
                (accesoPorSms ? '' : 'Modo demo: escribe cualquier código'),
            textAlign: TextAlign.center,
            style: Tipografia.micro.copyWith(
              color: _error == null ? null : Colores.peligro,
            ),
          ),
        ),
      ],
      acciones: [
        BotonPrimario(
          texto: 'Verificar',
          cargando: _ocupado,
          alPresionar: codigo.length == n ? _verificar : null,
        ),
      ],
    );
  }
}
