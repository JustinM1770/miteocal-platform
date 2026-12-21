import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../datos/modelos/regalo.dart';
import '../../nucleo/servicios/envios_familia.dart';
import '../../nucleo/servicios/hapticos.dart';
import '../../nucleo/tema/tema.dart';
import '../../nucleo/widgets/bento.dart';
import '../../nucleo/widgets/botones.dart';
import '../../nucleo/widgets/campos.dart';
import '../../nucleo/widgets/pantalla_fija.dart';
import 'comun.dart';
import 'envio_pagina.dart';

/// M4 · A quién se lo llevamos, cuándo, y el pago (SIMULADO).
class ParaQuienPagina extends StatefulWidget {
  const ParaQuienPagina({
    super.key,
    required this.regalo,
    this.eleccion = const {},
    this.dedicatoria = '',
    this.municipio = '',
    this.para,
  });

  final Regalo regalo;
  final Map<String, String> eleccion;
  final String dedicatoria;
  final String municipio;

  /// Para «Mandarla otra vez»: ya se sabe a quién.
  final Destinatario? para;

  @override
  State<ParaQuienPagina> createState() => _ParaQuienPaginaState();
}

class _ParaQuienPaginaState extends State<ParaQuienPagina> {
  Destinatario? _para;
  bool _cargando = true;
  bool _pagando = false;

  final _hoy = DateUtils.dateOnly(DateTime.now());
  late final _fecha = FechaEspecial.proxima(_hoy);
  late final _manana = _hoy.add(const Duration(days: 1));

  /// La fecha especial se puede apartar desde dos meses antes.
  late final bool _ofrecerFecha =
      _fecha.diasDesde(_hoy) > 1 && _fecha.diasDesde(_hoy) <= 60;
  late DateTime _dia = _ofrecerFecha ? _fecha.fecha : _manana;
  bool _otra = false;

  Regalo get r => widget.regalo;

  @override
  void initState() {
    super.initState();
    _para = widget.para;
    EnviosFamilia.instancia.familia().then((f) {
      if (!mounted) return;
      setState(() {
        _para ??= f.firstOrNull;
        _cargando = false;
      });
    });
  }

  String get _cuando => DateUtils.isSameDay(_dia, _manana)
      ? 'Mañana, ${fechaLarga(_dia)}'
      : fechaLarga(_dia);

  Future<void> _cambiarPara() async {
    final d = await _hojaDestinatario(context, actual: _para);
    if (d != null && mounted) setState(() => _para = d);
  }

  Future<void> _otraFecha() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _dia,
      firstDate: _manana,
      lastDate: _hoy.add(const Duration(days: 120)),
      helpText: '¿Qué día se lo llevamos?',
    );
    if (d != null && mounted) {
      setState(() {
        _dia = d;
        _otra = true;
      });
    }
  }

  Future<void> _pagar() async {
    final para = _para;
    if (para == null) return _cambiarPara();
    setState(() => _pagando = true);
    final envio = await EnviosFamilia.instancia.pagar(
      regalo: r,
      para: para,
      cuando: _cuando,
      eleccion: widget.eleccion,
      dedicatoria: widget.dedicatoria,
      moneda: monedaDe(context),
    );
    Hapticos.exito();
    if (!mounted) return;
    // Pagado: regresar ya no vuelve al pago, sino a donde empezó
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) => EnvioPagina(envio: envio, municipio: widget.municipio),
      ),
      (ruta) => ruta.isFirst,
    );
  }

  @override
  Widget build(BuildContext context) {
    final moneda = monedaDe(context);
    final total = r.precioEn(moneda) + moneda.envio;
    final opciones = [
      'Mañana',
      if (_ofrecerFecha) _fecha.nombre,
      _otra ? fechaLarga(_dia) : 'Otra fecha',
    ];
    final elegida = _otra
        ? fechaLarga(_dia)
        : DateUtils.isSameDay(_dia, _manana)
        ? 'Mañana'
        : _fecha.nombre;

    return PantallaFija(
      titulo: '¿A quién se lo llevamos?',
      margen: Medidas.margenLateral,
      pie: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            BotonPrimario(
              texto: _para == null
                  ? 'Elegir a quién'
                  : 'Pagar ${moneda.texto(total)}',
              cargando: _pagando,
              alPresionar: _cargando ? null : _pagar,
            ),
            const SizedBox(height: 8),
            Text(
              'Modo demo: no se hace ningún cobro.',
              style: Tipografia.micro,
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
          if (!_cargando)
            _para == null
                ? _AgregarPara(alTocar: _cambiarPara)
                : _TarjetaPara(para: _para!, alCambiar: _cambiarPara),
          const SizedBox(height: 20),
          Text('¿CUÁNDO?', style: Tipografia.etiqueta),
          const SizedBox(height: 9),
          Opciones(
            opciones: opciones,
            elegida: elegida,
            alElegir: (o) {
              Hapticos.seleccion();
              if (o == 'Mañana') {
                setState(() {
                  _dia = _manana;
                  _otra = false;
                });
              } else if (o == _fecha.nombre && _ofrecerFecha) {
                setState(() {
                  _dia = _fecha.fecha;
                  _otra = false;
                });
              } else {
                _otraFecha();
              }
            },
          ),
          const SizedBox(height: 8),
          Text(
            'Entre 10:00 y 14:00 · ${r.negocio} confirma la hora',
            style: Tipografia.micro,
          ),
          const SizedBox(height: 18),
          _Fila(
            icono: LucideIcons.creditCard,
            titulo: 'Tarjeta de prueba •••• 4242',
            detalle: moneda == Moneda.usd
                ? 'Modo demo · se cobraría en dólares'
                : 'Modo demo · se cobraría en pesos',
          ),
          const SizedBox(height: 10),
          _Resumen(regalo: r, municipio: widget.municipio, moneda: moneda),
        ],
      ),
    );
  }
}

class _TarjetaPara extends StatelessWidget {
  const _TarjetaPara({required this.para, required this.alCambiar});

  final Destinatario para;
  final VoidCallback alCambiar;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
      decoration: BoxDecoration(
        color: Colores.fondoTarjeta,
        borderRadius: BorderRadius.circular(Medidas.radioTarjeta),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: Colores.fondoSutil,
            child: Text(para.iniciales, style: Tipografia.subtitulo),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [
                    para.parentesco,
                    para.nombre,
                  ].where((x) => x.isNotEmpty && x != 'Otro').join(' · '),
                  style: Tipografia.cuerpo,
                ),
                const SizedBox(height: 3),
                Text(para.direccion, style: Tipografia.micro),
                Text(
                  '${para.telefonoBonito} · le avisamos antes de llegar',
                  style: Tipografia.micro,
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: alCambiar,
            child: Text(
              'Cambiar',
              style: Tipografia.subtitulo.copyWith(color: primary),
            ),
          ),
        ],
      ),
    );
  }
}

class _AgregarPara extends StatelessWidget {
  const _AgregarPara({required this.alTocar});

  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Material(
      color: Colores.fondoTarjeta,
      borderRadius: BorderRadius.circular(Medidas.radioTarjeta),
      child: InkWell(
        borderRadius: BorderRadius.circular(Medidas.radioTarjeta),
        onTap: alTocar,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: primary.withValues(alpha: 0.12),
                child: Icon(LucideIcons.userPlus, size: 19, color: primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Agregar a quién', style: Tipografia.cuerpo),
                    const SizedBox(height: 2),
                    Text(
                      'Nombre, dirección y su celular. Se guarda para la próxima.',
                      style: Tipografia.micro,
                    ),
                  ],
                ),
              ),
              Icon(
                LucideIcons.chevronRight,
                size: 18,
                color: Colores.textoSecundario,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Fila extends StatelessWidget {
  const _Fila({
    required this.icono,
    required this.titulo,
    required this.detalle,
  });

  final IconData icono;
  final String titulo;
  final String detalle;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colores.fondoTarjeta,
      borderRadius: BorderRadius.circular(Medidas.radioLista),
    ),
    child: Row(
      children: [
        Icon(icono, size: 20, color: Colores.textoSecundario),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titulo, style: Tipografia.subtitulo),
              const SizedBox(height: 2),
              Text(detalle, style: Tipografia.micro),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Resumen extends StatelessWidget {
  const _Resumen({
    required this.regalo,
    required this.municipio,
    required this.moneda,
  });

  final Regalo regalo;
  final String municipio;
  final Moneda moneda;

  @override
  Widget build(BuildContext context) {
    final usd = moneda == Moneda.usd;
    final precio = regalo.precioEn(moneda);
    final total = precio + moneda.envio;
    String cifra(int n) => usd ? '\$$n.00' : pesos(n);
    Widget linea(String a, String b, {bool fuerte = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              a,
              style: fuerte
                  ? Tipografia.cuerpo
                  : Tipografia.cuerpoNormal.copyWith(
                      color: Colores.textoSecundario,
                    ),
            ),
          ),
          Text(b, style: fuerte ? Tipografia.cuerpo : Tipografia.cuerpoNormal),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: BoxDecoration(
        color: Colores.fondoTarjeta,
        borderRadius: BorderRadius.circular(Medidas.radioLista),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          linea(regalo.nombre, cifra(precio)),
          linea(
            'Entrega en ${municipio.isEmpty ? 'el pueblo' : municipio}',
            cifra(moneda.envio),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Divider(height: 1, color: Colores.borde),
          ),
          linea(
            'Total',
            usd ? '${cifra(total)} USD' : '${pesos(total)} MXN',
            fuerte: true,
          ),
          const SizedBox(height: 2),
          Text(
            usd
                ? '≈ ${pesos((total * tipoCambioDemo).round())} MXN · ${regalo.negocio} recibe su precio completo'
                : '${regalo.negocio} recibe su precio completo',
            style: Tipografia.micro,
          ),
        ],
      ),
    );
  }
}

// ─── Hoja: a quién se lo llevamos ───────────────────────────────────────

Future<Destinatario?> _hojaDestinatario(
  BuildContext context, {
  Destinatario? actual,
}) => showModalBottomSheet<Destinatario>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  elevation: 0,
  barrierColor: const Color(0x590A0D12),
  builder: (_) => _HojaDestinatario(actual: actual),
);

class _HojaDestinatario extends StatefulWidget {
  const _HojaDestinatario({this.actual});

  final Destinatario? actual;

  @override
  State<_HojaDestinatario> createState() => _HojaDestinatarioState();
}

class _HojaDestinatarioState extends State<_HojaDestinatario> {
  static const _parentescos = ['Mamá', 'Papá', 'Abuela', 'Abuelo', 'Otro'];

  late final _nombre = TextEditingController(text: widget.actual?.nombre);
  late final _direccion = TextEditingController(text: widget.actual?.direccion);
  late final _telefono = TextEditingController(text: widget.actual?.telefono);
  late String _parentesco = widget.actual?.parentesco ?? 'Mamá';

  @override
  void dispose() {
    _nombre.dispose();
    _direccion.dispose();
    _telefono.dispose();
    super.dispose();
  }

  bool get _listo =>
      _nombre.text.trim().length >= 2 &&
      _direccion.text.trim().length >= 5 &&
      _telefono.text.length == 10;

  @override
  Widget build(BuildContext context) {
    void cambio(String _) => setState(() {});
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        minimum: const EdgeInsets.all(12),
        child: Material(
          color: Colores.fondoTarjeta,
          borderRadius: BorderRadius.circular(28),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('¿A quién se lo llevamos?', style: Tipografia.titulo),
                const SizedBox(height: 4),
                Text(
                  'Se guarda en tu teléfono para la próxima vez.',
                  style: Tipografia.leyenda,
                ),
                const SizedBox(height: 16),
                Opciones(
                  opciones: _parentescos,
                  elegida: _parentesco,
                  sobreTarjeta: true,
                  alElegir: (p) => setState(() => _parentesco = p),
                ),
                const SizedBox(height: 14),
                CampoFormulario(
                  etiqueta: 'Su nombre',
                  child: Entrada(
                    controlador: _nombre,
                    pista: 'María López',
                    capitalizacion: TextCapitalization.words,
                    accion: TextInputAction.next,
                    alCambiar: cambio,
                  ),
                ),
                const SizedBox(height: 12),
                CampoFormulario(
                  etiqueta: 'Dirección',
                  child: Entrada(
                    controlador: _direccion,
                    pista: 'Zaragoza 45, Centro',
                    capitalizacion: TextCapitalization.sentences,
                    accion: TextInputAction.next,
                    alCambiar: cambio,
                  ),
                ),
                const SizedBox(height: 12),
                CampoFormulario(
                  etiqueta: 'Su celular',
                  child: Entrada(
                    controlador: _telefono,
                    pista: '10 dígitos',
                    prefijo: '+52',
                    teclado: TextInputType.phone,
                    formatos: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(10),
                    ],
                    accion: TextInputAction.done,
                    alCambiar: cambio,
                  ),
                ),
                const SizedBox(height: 18),
                BotonPildora(
                  'Guardar',
                  alTocar: _listo
                      ? () => Navigator.of(context).pop(
                          Destinatario(
                            nombre: _nombre.text.trim(),
                            parentesco: _parentesco,
                            direccion: _direccion.text.trim(),
                            telefono: _telefono.text,
                          ),
                        )
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
