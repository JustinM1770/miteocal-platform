import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../datos/modelos/colonia.dart';
import '../../datos/modelos/perfil.dart';
import '../../datos/repositorio.dart';
import '../../datos/sesion.dart';
import '../../nucleo/animacion/movimiento.dart';
import '../../nucleo/servicios/hapticos.dart';
import '../../nucleo/tema/tema.dart';
import '../../nucleo/widgets/botones.dart';
import '../../nucleo/widgets/campos.dart';
import 'datos_pagina.dart';
import 'flujo_registro.dart';
import 'permisos_pagina.dart';
import 'verificacion_pagina.dart';

/// «Ya tengo cuenta»: teléfono → código → bienvenida.
///
/// Por ahora las cuentas viven en el teléfono (ver Sesion.buscarCuenta):
/// sirve para volver a entrar después de cerrar sesión. Con ACCESO=sms y el
/// plan Blaze el código llega de verdad y el perfil se puede traer de
/// Firestore con el mismo flujo.
class EntrarPagina extends StatefulWidget {
  const EntrarPagina({super.key});

  @override
  State<EntrarPagina> createState() => _EntrarPaginaState();
}

class _EntrarPaginaState extends State<EntrarPagina> {
  final _telefono = TextEditingController();
  bool _buscando = false;
  bool _sinCuenta = false;

  @override
  void dispose() {
    _telefono.dispose();
    super.dispose();
  }

  String get _digitos => _telefono.text.replaceAll(RegExp(r'\D'), '');

  Future<void> _continuar() async {
    FocusScope.of(context).unfocus();
    setState(() => _buscando = true);
    final perfil = await context.read<Sesion>().buscarCuenta(_digitos);
    if (!mounted) return;
    setState(() {
      _buscando = false;
      _sinCuenta = perfil == null;
    });
    if (perfil == null) return;
    final borrador = BorradorRegistro()..telefono = _digitos;
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => VerificacionPagina(
            borrador: borrador,
            alVerificar: (ctx) => Navigator.of(ctx).push(
              MaterialPageRoute<void>(
                builder: (_) => RegresoPagina(perfil: perfil),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _crear() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) =>
            DatosPagina(borrador: BorradorRegistro()..telefono = _digitos),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PantallaRegistro(
      contenido: [
        const Row(children: [BotonVolver()]),
        const SizedBox(height: 28),
        Text('Qué gusto verte', style: Tipografia.tituloPantalla),
        const SizedBox(height: 8),
        Text(
          'Escribe el teléfono con el que te registraste y te mandamos un '
          'código.',
          style: Tipografia.leyenda,
        ),
        const SizedBox(height: 28),
        CampoFormulario(
          etiqueta: 'Teléfono',
          child: Entrada(
            controlador: _telefono,
            pista: '346 123 4567',
            prefijo: '+52',
            enfocar: true,
            teclado: TextInputType.phone,
            formatos: [
              FilteringTextInputFormatter.allow(RegExp(r'[\d ]')),
              LengthLimitingTextInputFormatter(12),
            ],
            autocompletar: const [AutofillHints.telephoneNumberNational],
            alCambiar: (_) => setState(() => _sinCuenta = false),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 320),
          curve: curvaResorte,
          alignment: Alignment.topCenter,
          child: !_sinCuenta
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colores.fondoSutil,
                      borderRadius: BorderRadius.circular(Medidas.radioTarjeta),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          LucideIcons.userSearch,
                          size: 20,
                          color: Colores.textoSecundario,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'No encontramos una cuenta con ese número',
                                style: Tipografia.subtitulo,
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Revisa que esté bien escrito o crea una '
                                'nueva; toma menos de un minuto.',
                                style: Tipografia.micro,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        ),
      ],
      acciones: [
        if (_sinCuenta) ...[
          BotonPrimario(texto: 'Crear mi cuenta', alPresionar: _crear),
          const SizedBox(height: 8),
          BotonTexto(
            texto: 'Probar otro número',
            alPresionar: () {
              _telefono.clear();
              setState(() => _sinCuenta = false);
            },
          ),
        ] else
          BotonPrimario(
            texto: 'Continuar',
            cargando: _buscando,
            alPresionar: _digitos.length == 10 ? _continuar : null,
          ),
      ],
    );
  }
}

/// «Hola de nuevo»: confirma de quién es la cuenta antes de entrar.
class RegresoPagina extends StatefulWidget {
  const RegresoPagina({super.key, required this.perfil});

  final Perfil perfil;

  @override
  State<RegresoPagina> createState() => _RegresoPaginaState();
}

class _RegresoPaginaState extends State<RegresoPagina> {
  late final Future<List<Colonia>> _colonias = context
      .read<Repositorio>()
      .colonias()
      .catchError((_) => <Colonia>[]);
  Timer? _reloj;

  @override
  void initState() {
    super.initState();
    Hapticos.exito();
    // Entra solo; el botón queda por si alguien no quiere esperar
    _reloj = Timer(const Duration(milliseconds: 2200), _entrar);
  }

  @override
  void dispose() {
    _reloj?.cancel();
    super.dispose();
  }

  void _entrar() {
    _reloj?.cancel();
    if (!mounted) return;
    terminarRegistro(context, widget.perfil);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.perfil;
    final nombre = p.nombre.split(' ').first;
    return PantallaRegistro(
      contenido: [
        const SizedBox(height: 96),
        Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 700),
            curve: curvaResorte,
            builder: (_, t, hijo) => Opacity(
              opacity: t.clamp(0, 1),
              child: Transform.scale(scale: 0.6 + 0.4 * t, child: hijo),
            ),
            child: Container(
              width: 96,
              height: 96,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colores.fondoSutil,
                shape: BoxShape.circle,
              ),
              child: Text(
                p.iniciales,
                textScaler: TextScaler.noScaling,
                style: Tipografia.titulo.copyWith(fontSize: 32),
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        Aparecer(
          indice: 3,
          child: Text(
            'Hola de nuevo, $nombre',
            textAlign: TextAlign.center,
            style: Tipografia.tituloPantalla,
          ),
        ),
        const SizedBox(height: 8),
        Aparecer(
          indice: 4,
          child: FutureBuilder<List<Colonia>>(
            future: _colonias,
            builder: (context, s) {
              final colonia = s.data
                  ?.where((c) => c.id == p.coloniaId)
                  .firstOrNull
                  ?.nombre;
              return Text(
                colonia == null
                    ? 'Recuperamos tu cuenta.'
                    : 'Recuperamos tu cuenta y tus avisos de $colonia.',
                textAlign: TextAlign.center,
                style: Tipografia.leyenda,
              );
            },
          ),
        ),
      ],
      acciones: [BotonPrimario(texto: 'Entrar', alPresionar: _entrar)],
    );
  }
}
