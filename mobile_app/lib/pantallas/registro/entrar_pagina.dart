import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../datos/modelos/colonia.dart';
import '../../datos/modelos/perfil.dart';
import '../../datos/repositorio.dart';
import '../../nucleo/animacion/movimiento.dart';
import '../../nucleo/servicios/hapticos.dart';
import '../../nucleo/tema/tema.dart';
import '../../nucleo/widgets/botones.dart';
import 'flujo_registro.dart';
import 'permisos_pagina.dart';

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
    terminarRegistro(context, widget.perfil, nueva: false);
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
