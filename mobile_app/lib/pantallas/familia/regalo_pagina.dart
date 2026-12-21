import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../datos/modelos/regalo.dart';
import '../../datos/sesion.dart';
import '../../nucleo/servicios/hapticos.dart';
import '../../nucleo/tema/tema.dart';
import '../../nucleo/widgets/botones.dart';
import '../../nucleo/widgets/campos.dart';
import 'comun.dart';
import 'para_quien_pagina.dart';

/// M3 · El regalo: foto real del negocio, opciones y dedicatoria.
class RegaloPagina extends StatefulWidget {
  const RegaloPagina({super.key, required this.regalo, this.municipio = ''});

  final Regalo regalo;
  final String municipio;

  @override
  State<RegaloPagina> createState() => _RegaloPaginaState();
}

class _RegaloPaginaState extends State<RegaloPagina> {
  Regalo get r => widget.regalo;
  late final Map<String, String> _eleccion = {
    for (final e in r.opciones.entries)
      if (e.value.isNotEmpty) e.key: e.value.first,
  };
  final _dedicatoria = TextEditingController();

  @override
  void dispose() {
    _dedicatoria.dispose();
    super.dispose();
  }

  void _siguiente() {
    FocusScope.of(context).unfocus();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ParaQuienPagina(
          regalo: r,
          eleccion: Map.of(_eleccion),
          dedicatoria: _dedicatoria.text,
          municipio: widget.municipio,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final yo = context.read<Sesion>().perfil?.nombreCorto ?? '';
    return Scaffold(
      backgroundColor: Colores.fondoPantalla,
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            Medidas.margenLateral,
            MediaQuery.paddingOf(context).top + 8,
            Medidas.margenLateral,
            24,
          ),
          children: [
            Stack(
              children: [
                FotoRegalo(
                  color: r.color,
                  leyenda: '${r.nombre} · foto real del negocio',
                  alto: 236,
                  radio: Medidas.radioHero,
                ),
                const Positioned(left: 12, top: 12, child: BotonVolver()),
              ],
            ),
            const SizedBox(height: 18),
            Text(r.nombre, style: Tipografia.tituloPantalla),
            const SizedBox(height: 4),
            Text(
              [r.detalle, r.negocio].where((x) => x.isNotEmpty).join(' · '),
              style: Tipografia.leyenda,
            ),
            for (final e in r.opciones.entries) ...[
              const SizedBox(height: 20),
              Text(e.key.toUpperCase(), style: Tipografia.etiqueta),
              const SizedBox(height: 9),
              Opciones(
                opciones: e.value,
                elegida: _eleccion[e.key] ?? '',
                alElegir: (o) {
                  Hapticos.seleccion();
                  setState(() => _eleccion[e.key] = o);
                },
              ),
            ],
            if (r.dedicatoria) ...[
              const SizedBox(height: 20),
              CampoFormulario(
                etiqueta: 'Dedicatoria',
                child: Entrada(
                  controlador: _dedicatoria,
                  pista: yo.isEmpty
                      ? '¡Feliz día! Te extraño mucho.'
                      : '¡Feliz día! Te extraño mucho. — $yo',
                  capitalizacion: TextCapitalization.sentences,
                  lineas: 2,
                  sobreFondo: true,
                ),
              ),
            ],
            const SizedBox(height: 18),
            const Garantia(),
          ],
        ),
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: Colores.fondoTarjeta,
          border: Border(top: BorderSide(color: Colores.borde)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: Row(
              children: [
                PrecioRegalo(regalo: r, grande: true),
                const SizedBox(width: 16),
                Expanded(
                  child: BotonPrimario(
                    texto: 'Elegir a quién',
                    relleno: 14,
                    alPresionar: _siguiente,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
