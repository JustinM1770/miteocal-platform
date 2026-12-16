import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../datos/modelos/contenido.dart';
import '../../datos/repositorio.dart';
import '../../navegacion/pestanas.dart';
import '../../nucleo/animacion/movimiento.dart';
import '../../nucleo/servicios/favoritos.dart';
import '../../nucleo/tema/tema.dart';
import '../../nucleo/widgets/bento.dart';
import '../../nucleo/widgets/boton_favorito.dart';
import '../../nucleo/widgets/mensaje_centro.dart';
import '../../nucleo/widgets/shimmer_placeholders.dart';
import '../comercio_pagina.dart';
import '../modulos/escuelas_pagina.dart';
import '../modulos/evento_pagina.dart';

typedef _Contenido = (List<Comercio>, List<Escuela>, List<EventoFeria>);

/// Mis favoritos: negocios, escuelas y eventos que el vecino guardó.
class FavoritosPagina extends StatefulWidget {
  const FavoritosPagina({super.key});

  @override
  State<FavoritosPagina> createState() => _FavoritosPaginaState();
}

class _FavoritosPaginaState extends State<FavoritosPagina> {
  final _favoritos = Favoritos.instancia;
  late Future<_Contenido> _contenido = _cargar();

  Future<_Contenido> _cargar() async {
    final repo = context.read<Repositorio>();
    await _favoritos.cargar();
    bool hay(TipoFavorito t) => _favoritos.de(t).isNotEmpty;
    // Solo se pide lo que se va a mostrar
    return (
      hay(TipoFavorito.negocio)
          ? repo.comercios()
          : Future.value(const <Comercio>[]),
      hay(TipoFavorito.escuela)
          ? repo.escuelas()
          : Future.value(const <Escuela>[]),
      hay(TipoFavorito.evento)
          ? repo.eventosFeria()
          : Future.value(const <EventoFeria>[]),
    ).wait;
  }

  void _abrir(Widget pagina) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => pagina));

  void _explorar() {
    final pestanas = context.read<Pestanas>();
    Navigator.of(context).popUntil((r) => r.isFirst);
    pestanas.ir(Pestanas.comercio);
  }

  void _quitado(TipoFavorito t, String id, String nombre) =>
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Quitaste $nombre'),
            action: SnackBarAction(
              label: 'Deshacer',
              onPressed: () => _favoritos.poner(t, id, true),
            ),
          ),
        );

  Widget _fila(
    TipoFavorito t,
    String id,
    IconData icono,
    String nombre,
    String detalle,
    Widget pagina,
  ) => Padding(
    key: ValueKey('${t.name}-$id'),
    padding: const EdgeInsets.only(bottom: 10),
    child: Bento(
      relleno: const EdgeInsets.fromLTRB(16, 12, 6, 12),
      alTocar: () => _abrir(pagina),
      child: Row(
        children: [
          Burbuja(icono, tam: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(nombre, style: Tipografia.cuerpo),
                if (detalle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    detalle,
                    style: Tipografia.micro,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          BotonFavorito(t, id, alQuitar: () => _quitado(t, id, nombre)),
        ],
      ),
    ),
  );

  List<Widget> _listas(_Contenido c) {
    final (negocios, escuelas, eventos) = c;
    bool es(TipoFavorito t, String id) => _favoritos.tiene(t, id);
    final grupos = [
      (
        'Negocios',
        [
          for (final n in negocios)
            if (es(TipoFavorito.negocio, n.id))
              _fila(
                TipoFavorito.negocio,
                n.id,
                TarjetaComercio.iconoCategoria(n.categoria),
                n.nombre,
                [
                  n.abierto ? 'Abierto' : 'Cerrado',
                  n.direccion,
                ].where((x) => x.isNotEmpty).join(' · '),
                _NegocioPagina(n),
              ),
        ],
      ),
      (
        'Escuelas',
        [
          for (final e in escuelas)
            if (es(TipoFavorito.escuela, e.id))
              _fila(
                TipoFavorito.escuela,
                e.id,
                LucideIcons.graduationCap,
                e.nombre,
                e.nivel,
                const EscuelasPagina(),
              ),
        ],
      ),
      (
        'Eventos',
        [
          for (final e in eventos)
            if (es(TipoFavorito.evento, e.id))
              _fila(
                TipoFavorito.evento,
                e.id,
                estiloTipo(e.tipo).$2,
                e.titulo,
                e.lugarYHora,
                EventoPagina(evento: e),
              ),
        ],
      ),
    ];
    return [
      for (final (titulo, filas) in grupos)
        if (filas.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 8, 6, 10),
            child: Kicker(titulo),
          ),
          ...filas,
        ],
    ];
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<_Contenido>(
    future: _contenido,
    builder: (context, s) => ListenableBuilder(
      listenable: _favoritos,
      builder: (context, _) {
        final List<Widget> hijos;
        if (s.connectionState != ConnectionState.done) {
          hijos = const [ShimmerLista(cantidad: 3)];
        } else if (s.hasError) {
          hijos = [
            MensajeCentro(
              icono: LucideIcons.cloudOff,
              texto: 'No pudimos cargar tus favoritos.',
              accion: 'Intentar de nuevo',
              alTocar: () => setState(() => _contenido = _cargar()),
            ),
          ];
        } else {
          final listas = _listas(s.data!);
          hijos = listas.isNotEmpty
              ? [
                  Aparecer(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: listas,
                    ),
                  ),
                ]
              : [
                  MensajeCentro(
                    icono: LucideIcons.heart,
                    texto:
                        'Toca el corazón de un negocio, una escuela o un '
                        'evento y aquí lo tendrás a la mano.',
                    accion: 'Ver negocios',
                    alTocar: _explorar,
                  ),
                ];
        }
        return PantallaBento(titulo: 'Mis favoritos', hijos: hijos);
      },
    ),
  );
}

class _NegocioPagina extends StatelessWidget {
  const _NegocioPagina(this.negocio);
  final Comercio negocio;

  @override
  Widget build(BuildContext context) => PantallaBento(
    titulo: negocio.nombre,
    subtitulo: negocio.categoria,
    hijos: [
      TarjetaComercio(comercio: negocio),
      if (negocio.descripcion.isNotEmpty) ...[
        const SizedBox(height: 10),
        Bento(child: Text(negocio.descripcion, style: Tipografia.cuerpoNormal)),
      ],
    ],
  );
}
