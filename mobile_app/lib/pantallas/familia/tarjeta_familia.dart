import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../datos/modelos/regalo.dart';
import '../../datos/repositorio.dart';
import '../../nucleo/animacion/movimiento.dart';
import '../../nucleo/servicios/envios_familia.dart';
import '../../nucleo/tema/tema.dart';
import 'envio_pagina.dart';
import 'para_quien_pagina.dart';
import 'tienda_familia_pagina.dart';

/// M1 · En el Inicio del paisano: la próxima fecha para mandar algo y su
/// último envío. Si el municipio no tiene regalos, no aparece.
class TarjetaFamilia extends StatefulWidget {
  const TarjetaFamilia({super.key, this.municipio = ''});

  final String municipio;

  @override
  State<TarjetaFamilia> createState() => _TarjetaFamiliaState();
}

class _TarjetaFamiliaState extends State<TarjetaFamilia> {
  List<Regalo> _regalos = const [];
  Envio? _ultimo;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final regalos = await context.read<Repositorio>().regalos();
      final envios = await EnviosFamilia.instancia.envios(regalos);
      if (!mounted) return;
      setState(() {
        _regalos = regalos;
        _ultimo = envios.firstOrNull;
      });
    } catch (_) {
      // Sin red o sin catálogo: el inicio sigue sin esta tarjeta
    }
  }

  Future<void> _ir(Widget pagina) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => pagina));
    if (mounted) _cargar();
  }

  @override
  Widget build(BuildContext context) {
    if (_regalos.isEmpty) return const SizedBox.shrink();
    final hoy = DateTime.now();
    final f = FechaEspecial.proxima(hoy);
    final dias = f.diasDesde(hoy);
    final lejos = dias > 45;
    final cuando = switch (dias) {
      _ when lejos => 'Mándale algo a tu familia hoy',
      0 => 'Hoy es ${f.nombre}',
      1 => 'Mañana es ${f.nombre}',
      _ when f.nombre == '10 de mayo' => 'Faltan $dias días para el 10 de mayo',
      _ => 'Faltan $dias días para ${f.nombre}',
    };
    final m = widget.municipio;
    final primary = Theme.of(context).colorScheme.primary;
    final ultimo = _ultimo;
    final disponible = ultimo != null && ultimo.regalo.disponible;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Presionable(
          radio: Medidas.radioHero,
          alTocar: () => _ir(TiendaFamiliaPagina(municipio: m)),
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
            decoration: BoxDecoration(
              color: primary,
              borderRadius: BorderRadius.circular(Medidas.radioHero),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'MÁNDALE A TU FAMILIA',
                  style: Tipografia.etiqueta.copyWith(
                    color: Colors.white.withValues(alpha: 0.75),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  cuando,
                  style: Tipografia.titulo.copyWith(
                    color: Colors.white,
                    fontSize: 22,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  lejos
                      ? 'Flores, pasteles o despensa de aquí, entregados en su casa con foto.'
                      : dias > 7
                      ? '${f.paraQuien} Apártalo desde hoy.'
                      : f.paraQuien,
                  style: Tipografia.cuerpoNormal.copyWith(
                    color: Colors.white.withValues(alpha: 0.88),
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Ver regalos',
                    style: Tipografia.subtitulo.copyWith(color: primary),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (ultimo != null) ...[
          const SizedBox(height: 10),
          Presionable(
            radio: Medidas.radioTarjeta,
            alTocar: () => _ir(EnvioPagina(envio: ultimo, municipio: m)),
            child: Container(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 6),
              decoration: BoxDecoration(
                color: Colores.fondoTarjeta,
                borderRadius: BorderRadius.circular(Medidas.radioTarjeta),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('TU ÚLTIMO ENVÍO', style: Tipografia.etiqueta),
                  const SizedBox(height: 6),
                  Text(
                    '${ultimo.regalo.nombre} para ${ultimo.para.comoLeDices} · '
                    '${ultimo.pasoEn(DateTime.now()) == PasoEnvio.entregado ? 'entregado' : 'en camino'}',
                    style: Tipografia.cuerpo,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${ultimo.regalo.negocio} · con foto de entrega',
                    style: Tipografia.micro,
                  ),
                  if (disponible)
                    Center(
                      child: TextButton(
                        onPressed: () => _ir(
                          ParaQuienPagina(
                            regalo: ultimo.regalo,
                            eleccion: ultimo.eleccion,
                            dedicatoria: ultimo.dedicatoria,
                            para: ultimo.para,
                            municipio: m,
                          ),
                        ),
                        child: Text(
                          'Mandar otra vez',
                          style: Tipografia.cuerpo.copyWith(
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ),
                    )
                  else
                    const SizedBox(height: 10),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
