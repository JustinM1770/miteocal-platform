import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../datos/modelos/contenido.dart';
import '../../datos/repositorio.dart';
import '../../nucleo/widgets/bento.dart';
import '../../nucleo/widgets/contacto.dart';
import '../../nucleo/widgets/hoja_confirmar.dart';
import '../../nucleo/tema/tema.dart';
import '../comercio_pagina.dart';

/// Tienda de qboard.mx del negocio. Lleva de dónde viene la visita, para medir
/// cuántos pedidos salen de la app; nada del vecino.
Uri? enlacePedido(Comercio c) {
  if (!c.enviaPedidos) return null;
  final u = Uri.tryParse(c.qboard!);
  return u?.replace(
    queryParameters: {
      ...u.queryParameters,
      'ref': 'miteocal',
      'utm_source': 'miteocal',
      'utm_campaign': municipioId,
    },
  );
}

/// Quien vende alcohol pide confirmar la mayoría de edad una vez.
Future<bool> confirmarMayorDeEdad(BuildContext context, LeySeca ley) async {
  const clave = 'mayor_de_edad';
  final prefs = await SharedPreferences.getInstance();
  if (prefs.getBool(clave) ?? false) return true;
  if (!context.mounted) return false;
  final ok = await confirmar(
    context,
    titulo: '¿Eres mayor de 18 años?',
    texto: ley.activa
        ? 'Esta tienda vende bebidas alcohólicas. Durante la ley seca no se venden; lo demás sí.'
        : 'Esta tienda vende bebidas alcohólicas. Solo se venden a mayores de edad.',
    accion: 'Sí, soy mayor de 18',
    alConfirmar: () async => null,
  );
  if (ok) await prefs.setBool(clave, true);
  return ok;
}

/// Página de un negocio.
class NegocioPagina extends StatefulWidget {
  const NegocioPagina(this.negocio, {super.key});
  final Comercio negocio;

  @override
  State<NegocioPagina> createState() => _NegocioPaginaState();
}

class _NegocioPaginaState extends State<NegocioPagina> {
  LeySeca _ley = LeySeca.ninguna;

  @override
  void initState() {
    super.initState();
    if (widget.negocio.vendeAlcohol) {
      context.read<Repositorio>().leySeca().then((l) {
        if (mounted) setState(() => _ley = l);
      }, onError: (Object _) {});
    }
  }

  Future<void> _pedir(Uri pedido) async {
    if (widget.negocio.vendeAlcohol &&
        !await confirmarMayorDeEdad(context, _ley)) {
      return;
    }
    await launchUrl(pedido, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.negocio;
    final pedido = enlacePedido(c);
    final extras = [
      if (c.aceptaUsd) 'Acepta dólares',
      if (c.enviosAlExtranjero) 'Envía a tu familia desde EE. UU.',
      if (c.vendeAlcohol) 'Venta de alcohol solo a mayores de 18',
    ];
    return PantallaBento(
      titulo: c.nombre,
      subtitulo: c.categoria,
      hijos: [
        TarjetaComercio(comercio: c, enlazada: false),
        if (c.vendeAlcohol && _ley.activa) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colores.avisoSuave,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                const Icon(LucideIcons.wineOff, size: 18, color: Colores.aviso),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${_ley.texto}. Hoy no vende bebidas alcohólicas.',
                    style: Tipografia.leyenda.copyWith(
                      color: Colores.textoPrimario,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (pedido != null) ...[
          const SizedBox(height: 10),
          Bento(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                BotonSuave(
                  'Pedir en línea',
                  icono: LucideIcons.shoppingBag,
                  fondo: Colores.fondoInverso,
                  color: Colores.textoInverso,
                  alTocar: () => _pedir(pedido),
                ),
                const SizedBox(height: 10),
                Text(
                  'Se abre su tienda en qboard.mx',
                  textAlign: TextAlign.center,
                  style: Tipografia.micro,
                ),
              ],
            ),
          ),
        ],
        if (c.descripcion.isNotEmpty || extras.isNotEmpty) ...[
          const SizedBox(height: 10),
          Bento(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (c.descripcion.isNotEmpty)
                  Text(c.descripcion, style: Tipografia.cuerpoNormal),
                for (final (i, x) in extras.indexed) ...[
                  if (i > 0 || c.descripcion.isNotEmpty)
                    const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(
                        LucideIcons.check,
                        size: 16,
                        color: Colores.textoSecundario,
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Text(x, style: Tipografia.leyenda)),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}
