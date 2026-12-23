import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../datos/qboard.dart';
import '../../nucleo/servicios/hapticos.dart';
import '../../nucleo/tema/tema.dart';
import '../../nucleo/widgets/pantalla_fija.dart';

/// Pago con tarjeta de un pedido real. El formulario es el de Mercado Pago
/// (Checkout Bricks): la tarjeta se escribe y se convierte en un token DENTRO
/// del formulario de Mercado Pago; la app solo recibe ese token de un uso y se
/// lo pasa a qboard, que cobra a la cuenta del negocio.
///
/// Regresa true si el pago quedó aprobado o en revisión.
class PagoTarjetaPagina extends StatefulWidget {
  const PagoTarjetaPagina({
    super.key,
    required this.token,
    required this.total,
    required this.llavePublica,
    required this.negocio,
  });

  /// Token de seguimiento del pedido en qboard.
  final String token;
  final double total;

  /// Llave PÚBLICA de Mercado Pago del negocio.
  final String llavePublica;
  final String negocio;

  @override
  State<PagoTarjetaPagina> createState() => _PagoTarjetaPaginaState();
}

class _PagoTarjetaPaginaState extends State<PagoTarjetaPagina> {
  late final WebViewController _web;
  bool _cargando = true;
  String? _mensaje;
  bool _aprobado = false;

  @override
  void initState() {
    super.initState();
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colores.fondoPantalla)
      ..addJavaScriptChannel('Nodex', onMessageReceived: _alMensaje)
      ..setNavigationDelegate(
        NavigationDelegate(
          // Los campos de tarjeta y la verificación del banco (3-D Secure)
          // de Mercado Pago van en marcos internos: esos pasan. La página
          // principal no se va a ningún otro sitio.
          onNavigationRequest: (r) =>
              !r.isMainFrame ||
                  r.url.startsWith('https://qboard.mx') ||
                  r.url.startsWith('about:')
              ? NavigationDecision.navigate
              : NavigationDecision.prevent,
        ),
      )
      ..loadHtmlString(
        _html(
          llave: widget.llavePublica,
          total: widget.total,
          oscuro: Colores.oscuro,
        ),
        baseUrl: 'https://qboard.mx/',
      );
  }

  Future<void> _alMensaje(JavaScriptMessage m) async {
    final Map<String, dynamic> d;
    try {
      d = (jsonDecode(m.message) as Map).cast<String, dynamic>();
    } catch (_) {
      return;
    }
    switch (d['tipo']) {
      case 'listo':
        if (mounted) setState(() => _cargando = false);
      case 'error':
        if (mounted) {
          setState(() {
            _cargando = false;
            _mensaje = 'No se pudo cargar el formulario de tarjeta.';
          });
        }
      case 'pagar':
        await _pagar((d['datos'] as Map).cast<String, dynamic>());
    }
  }

  Future<void> _pagar(Map<String, dynamic> datos) async {
    setState(() => _mensaje = null);
    final r = await pagarConTarjeta(
      token: widget.token,
      tokenTarjeta: '${datos['token'] ?? ''}',
      metodo: '${datos['payment_method_id'] ?? ''}',
      meses: (datos['installments'] as num?)?.toInt() ?? 1,
      correo: (datos['payer'] as Map?)?['email'] as String?,
    );
    if (!mounted) return;
    if (r.aprobado || r.enRevision) {
      Hapticos.exito();
      setState(() {
        _aprobado = true;
        _mensaje = r.mensaje.isNotEmpty
            ? r.mensaje
            : '¡Pago aprobado! Tu pedido está confirmado.';
      });
      await _web.runJavaScript('nodexTermino(true)');
      await Future<void>.delayed(const Duration(milliseconds: 1400));
      if (mounted) Navigator.of(context).pop(true);
    } else {
      Hapticos.ligero();
      setState(
        () => _mensaje = r.mensaje.isNotEmpty
            ? r.mensaje
            : 'El pago no se aprobó. Revisa los datos o usa otra tarjeta.',
      );
      await _web.runJavaScript('nodexTermino(false)');
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = _mensaje;
    return PantallaFija(
      titulo: 'Pagar con tarjeta',
      subtitulo: '${widget.negocio} · \$${widget.total.toStringAsFixed(2)}',
      margen: Medidas.margenLateral,
      child: Column(
        children: [
          if (m != null)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(
                Medidas.margenLateral,
                8,
                Medidas.margenLateral,
                0,
              ),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _aprobado ? Colores.exitoSuave : Colores.peligroSuave,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(m, style: Tipografia.subtitulo),
            ),
          Expanded(
            child: Stack(
              children: [
                WebViewWidget(controller: _web),
                if (_cargando)
                  const Center(child: CircularProgressIndicator.adaptive()),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 6, 24, 14),
            child: Text(
              'Tu tarjeta la recibe Mercado Pago, no Nodex. '
              'El cobro va directo a ${widget.negocio}.',
              style: Tipografia.micro,
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}

/// La página con el formulario de Mercado Pago. Al enviar, en vez de cobrar
/// desde la página, le pasa a la app el token de tarjeta (de un solo uso).
String _html({
  required String llave,
  required double total,
  required bool oscuro,
}) {
  final fondo = oscuro ? '#0B0C0E' : '#F5F5F6';
  final tarjeta = oscuro ? '#1A1C20' : '#FFFFFF';
  final texto = oscuro ? '#F2F3F5' : '#0E1116';
  final suave = oscuro ? '#9AA0A8' : '#7D828B';
  final campo = oscuro ? '#23262B' : '#F2F2EF';
  return '''<!doctype html>
<html lang="es"><head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1">
<style>
  html,body{margin:0;background:$fondo;font-family:-apple-system,system-ui,sans-serif}
  #brick{padding:8px 14px 24px}
</style>
<script src="https://sdk.mercadopago.com/js/v2"></script>
</head><body>
<div id="brick"></div>
<script>
  let terminar = null;
  function avisar(o){ Nodex.postMessage(JSON.stringify(o)); }
  window.nodexTermino = function(ok){ if (terminar) { terminar(); terminar = null; } };
  (async function(){
    try {
      const mp = new MercadoPago(${jsonEncode(llave)}, { locale: 'es-MX' });
      await mp.bricks().create('cardPayment', 'brick', {
        initialization: { amount: ${total.toStringAsFixed(2)} },
        customization: {
          paymentMethods: { maxInstallments: 1 },
          visual: { style: { theme: 'default', customVariables: {
            baseColor: '#1C99D7', formBackgroundColor: '$tarjeta',
            textPrimaryColor: '$texto', textSecondaryColor: '$suave',
            inputBackgroundColor: '$campo', borderRadiusMedium: '14px',
            borderRadiusLarge: '20px', buttonTextColor: '#FFFFFF'
          } } }
        },
        callbacks: {
          onReady: () => avisar({ tipo: 'listo' }),
          onError: () => avisar({ tipo: 'error' }),
          onSubmit: (datos) => new Promise((resolver) => {
            terminar = resolver;
            avisar({ tipo: 'pagar', datos: datos });
          })
        }
      });
    } catch (e) { avisar({ tipo: 'error' }); }
  })();
</script>
</body></html>''';
}
