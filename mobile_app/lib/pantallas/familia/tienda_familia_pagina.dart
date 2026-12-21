import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../datos/modelos/regalo.dart';
import '../../datos/repositorio.dart';
import '../../nucleo/animacion/movimiento.dart';
import '../../nucleo/servicios/hapticos.dart';
import '../../nucleo/tema/tema.dart';
import '../../nucleo/widgets/comunes.dart';
import '../../nucleo/widgets/pantalla_fija.dart';
import 'comun.dart';
import 'regalo_pagina.dart';

/// M2 · «Mándale algo»: lo que los negocios del pueblo entregan a la
/// familia, por ocasión, con precio en dólares y en pesos.
class TiendaFamiliaPagina extends StatefulWidget {
  const TiendaFamiliaPagina({super.key, this.municipio = ''});

  final String municipio;

  @override
  State<TiendaFamiliaPagina> createState() => _TiendaFamiliaPaginaState();
}

class _TiendaFamiliaPaginaState extends State<TiendaFamiliaPagina> {
  late final Future<List<Regalo>> _regalos = context
      .read<Repositorio>()
      .regalos();
  final _fecha = FechaEspecial.proxima(DateTime.now());
  late String _filtro = _fecha.nombre;

  static const _categorias = ['Flores', 'Pasteles', 'Despensa', 'Comida'];

  List<Regalo> _filtrar(List<Regalo> todos) {
    final r = switch (_filtro) {
      'Todo' => [...todos],
      final f when f == _fecha.nombre => todos.where((x) => x.festivo).toList(),
      final f => todos.where((x) => x.categoria == f).toList(),
    };
    // Lo que hoy no se puede entregar, al final
    r.sort((a, b) => (a.disponible ? 0 : 1).compareTo(b.disponible ? 0 : 1));
    return r;
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.municipio;
    return PantallaFija(
      titulo: 'Mándale algo',
      subtitulo:
          'De negocios de ${m.isEmpty ? 'tu pueblo' : m}, entregado a domicilio.',
      margen: Medidas.margenLateral,
      child: Cargar<List<Regalo>>(
        futuro: () => _regalos,
        builder: (context, todos) {
          final lista = _filtrar(todos ?? const []);
          return ListView(
            padding: const EdgeInsets.only(top: 14, bottom: 40),
            children: [
              FiltroChips(
                opciones: [_fecha.nombre, 'Todo', ..._categorias],
                elegida: _filtro,
                alElegir: (f) {
                  Hapticos.seleccion();
                  setState(() => _filtro = f);
                },
              ),
              const SizedBox(height: 16),
              if (lista.isEmpty)
                const Vacio(
                  texto: 'Todavía no hay negocios con envíos en esta sección.',
                )
              else
                Lateral(
                  child: _Cuadricula(
                    regalos: lista,
                    alAbrir: (r) => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => RegaloPagina(regalo: r, municipio: m),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 18),
              Lateral(
                child: Text(
                  'Pago simulado: en esta versión no se cobra nada.',
                  style: Tipografia.micro,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Cuadricula extends StatelessWidget {
  const _Cuadricula({required this.regalos, required this.alAbrir});

  final List<Regalo> regalos;
  final ValueChanged<Regalo> alAbrir;

  @override
  Widget build(BuildContext context) {
    final filas = <Widget>[];
    for (var i = 0; i < regalos.length; i += 2) {
      if (i > 0) filas.add(const SizedBox(height: 10));
      filas.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Aparecer(
                  indice: i,
                  child: _Tarjeta(regalo: regalos[i], alAbrir: alAbrir),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: i + 1 < regalos.length
                    ? Aparecer(
                        indice: i + 1,
                        child: _Tarjeta(
                          regalo: regalos[i + 1],
                          alAbrir: alAbrir,
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      );
    }
    return Column(children: filas);
  }
}

class _Tarjeta extends StatelessWidget {
  const _Tarjeta({required this.regalo, required this.alAbrir});

  final Regalo regalo;
  final ValueChanged<Regalo> alAbrir;

  @override
  Widget build(BuildContext context) {
    final r = regalo;
    final tarjeta = Container(
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        color: Colores.fondoTarjeta,
        borderRadius: BorderRadius.circular(Medidas.radioTarjeta),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            children: [
              FotoRegalo(color: r.color, leyenda: 'Foto del negocio'),
              if (!r.disponible)
                Positioned(
                  top: 8,
                  left: 8,
                  child: Pastilla(
                    texto: 'Agotado hoy',
                    fondo: Colores.fondoTarjeta,
                    color: Colores.textoPrimario,
                    radio: 999,
                  ),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(5, 10, 5, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  r.nombre,
                  style: Tipografia.subtitulo,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  r.negocio,
                  style: Tipografia.micro,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                PrecioRegalo(regalo: r),
              ],
            ),
          ),
        ],
      ),
    );
    if (!r.disponible) {
      // El inventario manda: si el negocio no tiene con qué, no se vende
      return Semantics(
        label: '${r.nombre}, agotado hoy',
        child: Opacity(opacity: 0.55, child: tarjeta),
      );
    }
    return Semantics(
      button: true,
      label:
          '${r.nombre}, ${r.negocio}, ${monedaDe(context).texto(r.precioEn(monedaDe(context)))}',
      excludeSemantics: true,
      child: Presionable(
        radio: Medidas.radioTarjeta,
        alTocar: () => alAbrir(r),
        child: tarjeta,
      ),
    );
  }
}
