import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../datos/modelos/regalo.dart';
import '../../nucleo/servicios/hapticos.dart';
import '../../nucleo/tema/tema.dart';
import '../../nucleo/widgets/botones.dart';
import '../../nucleo/widgets/pantalla_fija.dart';
import 'comun.dart';
import 'tienda_familia_pagina.dart';

/// M5 · El seguimiento. La foto de entrega es la confianza a distancia.
/// En la demo los pasos avanzan solos (ver [Envio.pasoDemo]).
class EnvioPagina extends StatefulWidget {
  const EnvioPagina({super.key, required this.envio, this.municipio = ''});

  final Envio envio;
  final String municipio;

  @override
  State<EnvioPagina> createState() => _EnvioPaginaState();
}

class _EnvioPaginaState extends State<EnvioPagina> {
  Timer? _reloj;
  late PasoEnvio _paso = e.pasoEn(DateTime.now());

  Envio get e => widget.envio;

  @override
  void initState() {
    super.initState();
    if (_paso != PasoEnvio.entregado) {
      _reloj = Timer.periodic(const Duration(seconds: 1), (_) {
        final p = e.pasoEn(DateTime.now());
        if (p == _paso) return;
        setState(() => _paso = p);
        if (p == PasoEnvio.entregado) {
          Hapticos.exito();
          _reloj?.cancel();
        } else {
          Hapticos.ligero();
        }
      });
    }
  }

  @override
  void dispose() {
    _reloj?.cancel();
    super.dispose();
  }

  static String _hora(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  String get _titulo {
    final quien = conMayuscula(e.para.comoLeDices);
    final que = e.regalo.nombre.toLowerCase();
    return switch (_paso) {
      PasoEnvio.pagado => '${e.regalo.negocio} ya tiene tu pedido',
      PasoEnvio.preparado => 'Ya está listo: $que',
      PasoEnvio.enCamino => 'Va en camino a casa de ${e.para.comoLeDices}',
      PasoEnvio.entregado => '$quien ya recibió su $que',
    };
  }

  Future<void> _whatsapp() async {
    final texto = Uri.encodeComponent(
      'Hola ${e.para.nombreCorto}, ¿te llegó ${e.regalo.nombre.toLowerCase()}? Te quiero mucho.',
    );
    final ok = await launchUrl(
      Uri.parse('https://wa.me/52${e.para.telefono}?text=$texto'),
      mode: LaunchMode.externalApplication,
    );
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo abrir WhatsApp.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final entregado = _paso == PasoEnvio.entregado;
    final primary = Theme.of(context).colorScheme.primary;
    final fin = e.horaDe(PasoEnvio.entregado);

    return PantallaFija(
      titulo: 'Tu envío',
      subtitulo: '${e.regalo.nombre} · ${e.cuando}',
      margen: Medidas.margenLateral,
      pie: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (entregado)
              BotonPrimario(
                texto: 'Mándale un mensaje por WhatsApp',
                alPresionar: _whatsapp,
              ),
            BotonTexto(
              texto: 'Mandar otra cosa',
              alPresionar: () => Navigator.of(context).pushReplacement(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      TiendaFamiliaPagina(municipio: widget.municipio),
                ),
              ),
            ),
          ],
        ),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          Medidas.margenLateral,
          14,
          Medidas.margenLateral,
          24,
        ),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: Container(
                key: ValueKey(entregado),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: entregado
                      ? Colores.exitoSuave
                      : primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  entregado
                      ? 'ENTREGADO · ${_hora(fin)}'
                      : _paso.etiqueta.toUpperCase(),
                  style: Tipografia.etiqueta.copyWith(
                    color: entregado ? Colores.exito : primary,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            layoutBuilder: (actual, previos) => Stack(
              alignment: Alignment.topLeft,
              children: [...previos, ?actual],
            ),
            child: Text(
              _titulo,
              key: ValueKey(_paso),
              style: Tipografia.tituloPantalla,
            ),
          ),
          const SizedBox(height: 14),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 450),
            switchInCurve: Curves.easeOut,
            transitionBuilder: (hijo, a) => FadeTransition(
              opacity: a,
              child: ScaleTransition(
                scale: Tween(begin: 0.96, end: 1.0).animate(a),
                child: hijo,
              ),
            ),
            child: entregado
                ? const FotoRegalo(
                    key: ValueKey('foto'),
                    color: 0xFFD0C7B8,
                    leyenda: 'Foto de entrega · la toma el negocio',
                    icono: LucideIcons.camera,
                    alto: 196,
                    radio: Medidas.radioTarjeta,
                  )
                : FotoRegalo(
                    key: const ValueKey('regalo'),
                    color: e.regalo.color,
                    leyenda: 'Aquí verás la foto cuando lo entreguen',
                    icono: switch (_paso) {
                      PasoEnvio.enCamino => LucideIcons.truck,
                      _ => LucideIcons.package,
                    },
                    alto: 196,
                    radio: Medidas.radioTarjeta,
                  ),
          ),
          const SizedBox(height: 12),
          _Pasos(envio: e, actual: _paso),
          const SizedBox(height: 8),
          Text(
            'Demo: el envío avanza en segundos para que lo veas completo.',
            style: Tipografia.micro,
          ),
          if (e.dedicatoria.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colores.fondoTarjeta,
                borderRadius: BorderRadius.circular(Medidas.radioLista),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('DEDICATORIA', style: Tipografia.etiqueta),
                  const SizedBox(height: 6),
                  Text('«${e.dedicatoria}»', style: Tipografia.cuerpoNormal),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Pasos extends StatelessWidget {
  const _Pasos({required this.envio, required this.actual});

  final Envio envio;
  final PasoEnvio actual;

  @override
  Widget build(BuildContext context) {
    final e = envio;
    String texto(PasoEnvio p) => switch (p) {
      PasoEnvio.pagado => 'Pagaste ${e.moneda.texto(e.total)}',
      PasoEnvio.preparado => '${e.regalo.negocio} lo preparó',
      PasoEnvio.enCamino => 'Va en camino a ${e.para.direccion}',
      PasoEnvio.entregado => 'Entregado a ${e.para.nombreCorto}',
    };
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: Colores.fondoTarjeta,
        borderRadius: BorderRadius.circular(Medidas.radioLista),
      ),
      child: Column(
        children: [
          for (final p in PasoEnvio.values)
            Builder(
              builder: (context) {
                final hecho = p.index <= actual.index;
                return AnimatedOpacity(
                  duration: const Duration(milliseconds: 300),
                  opacity: hecho ? 1 : 0.4,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: hecho ? Colores.exito : Colores.borde,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 12),
                        SizedBox(
                          width: 44,
                          child: Text(
                            hecho ? _EnvioPaginaState._hora(e.horaDe(p)) : '—',
                            style: Tipografia.etiqueta,
                          ),
                        ),
                        Expanded(
                          child: Text(texto(p), style: Tipografia.cuerpoNormal),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
