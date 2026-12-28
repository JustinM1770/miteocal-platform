import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../datos/repositorio.dart';
import '../../datos/modelos/perfil.dart';
import '../../datos/sesion.dart';
import '../../nucleo/animacion/movimiento.dart';
import '../../nucleo/servicios/acceso.dart';
import '../../nucleo/servicios/hapticos.dart';
import '../../nucleo/servicios/paises.dart';
import '../../nucleo/tema/tema.dart';
import '../../nucleo/widgets/aviso_privacidad.dart';
import '../../nucleo/widgets/botones.dart';
import 'colonia_pagina.dart';
import 'entrar_pagina.dart';
import 'flujo_registro.dart';
import '../../nucleo/widgets/vidrio.dart';

/// Transición entre pantallas del registro: la nueva entra desde la derecha
/// mientras la anterior se va un poco a la izquierda, ambas con desvanecido
/// (eje compartido). Corto y sin rebote, para que se sienta continuo.
Route<T> rutaRegistro<T>(Widget pagina) => PageRouteBuilder<T>(
  transitionDuration: const Duration(milliseconds: 460),
  reverseTransitionDuration: const Duration(milliseconds: 360),
  pageBuilder: (_, _, _) => pagina,
  transitionsBuilder: (context, entrada, salida, hijo) {
    const curva = Cubic(0.2, 0.8, 0.2, 1);
    final e = CurvedAnimation(parent: entrada, curve: curva);
    final s = CurvedAnimation(parent: salida, curve: curva);
    return AnimatedBuilder(
      animation: Listenable.merge([e, s]),
      child: hijo,
      builder: (_, hijo) => Opacity(
        opacity: (e.value * (1 - s.value * 0.9)).clamp(0, 1),
        child: Transform.translate(
          offset: Offset(48 * (1 - e.value) - 32 * s.value, 0),
          child: hijo,
        ),
      ),
    );
  },
);

/// Crear cuenta (E5–E7) o «Ya tengo cuenta»: una pregunta por pantalla.
///
/// Los pasos viven en la misma pantalla para que el teclado no se cierre
/// entre uno y otro: solo cambia el contenido (eje compartido) y la barra de
/// avance se llena de corrido. El botón va siempre encima del teclado.
///
/// - Crear: nombre → celular → código → colonia (ColoniaPagina).
/// - Entrar: celular → (busca la cuenta) → código → «Hola de nuevo».
class PasosRegistro extends StatefulWidget {
  const PasosRegistro({super.key, this.entrar = false, this.telefono = ''});

  final bool entrar;

  /// Teléfono ya escrito (viene de «Ya tengo cuenta» sin cuenta).
  final String telefono;

  static const digitos = accesoPorSms ? 6 : 4;

  /// Segmentos de la barra: nombre, celular, código y colonia.
  static const totalPasos = 4;

  @override
  State<PasosRegistro> createState() => _PasosRegistroState();
}

enum _Paso { nombre, telefono, codigo }

class _PasosRegistroState extends State<PasosRegistro> {
  late _Paso _paso = widget.entrar ? _Paso.telefono : _Paso.nombre;
  bool _adelante = true;

  final _nombre = TextEditingController();
  late Pais _pais = separarTelefono(widget.telefono).$1;
  late final _telefono = TextEditingController(
    text: _pais.formatear(separarTelefono(widget.telefono).$2),
  );
  final _codigo = TextEditingController();
  final _focos = {for (final p in _Paso.values) p: FocusNode()};

  // Código
  late final _sms = AccesoSms(
    antesDeCambiarCuenta: context.read<Repositorio>().anotarTelefonoEnReportes,
  );
  Timer? _reloj;
  int _segundos = 45;
  bool _verificando = false;
  bool _correcto = false;
  String? _error;

  // Entrar
  bool _buscando = false;
  bool _sinCuenta = false;
  Perfil? _cuenta;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _focos[_paso]!.requestFocus(),
    );
  }

  @override
  void dispose() {
    _reloj?.cancel();
    _nombre.dispose();
    _telefono.dispose();
    _codigo.dispose();
    for (final f in _focos.values) {
      f.dispose();
    }
    super.dispose();
  }

  String get _digitos => _telefono.text.replaceAll(RegExp(r'\D'), '');

  /// Como se guarda: 10 dígitos en México, «+lada…» en otro país.
  String get _guardado => _pais.guardar(_digitos);

  String get _telefonoBonito => '+${_pais.lada} ${_pais.formatear(_digitos)}';

  Future<void> _elegirPais() async {
    final elegido = await mostrarHojaVidrio<Pais>(
      context,
      builder: (_) => _HojaPaises(actual: _pais),
    );
    if (!mounted) return;
    if (elegido != null && elegido != _pais) {
      final digitos = _digitos;
      setState(() {
        _pais = elegido;
        _sinCuenta = false;
        final d = digitos.length > elegido.maximo
            ? digitos.substring(0, elegido.maximo)
            : digitos;
        _telefono.text = elegido.formatear(d);
      });
    }
    _focos[_Paso.telefono]!.requestFocus();
  }

  /// Lugar en la barra de avance (0 a 4); se anima de corrido.
  double get _avance => switch (_paso) {
    _Paso.nombre => 1,
    _Paso.telefono => 2,
    _Paso.codigo => 3,
  };

  void _ir(_Paso paso) {
    setState(() {
      _adelante = paso.index > _paso.index;
      _paso = paso;
    });
    // El foco pasa directo al campo nuevo: el teclado no se cierra
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _focos[paso]!.requestFocus(),
    );
    if (paso == _Paso.codigo) _pedirCodigo();
  }

  void _atras() {
    if (_verificando) return;
    final primero = widget.entrar ? _Paso.telefono : _Paso.nombre;
    if (_paso == primero) {
      Navigator.of(context).maybePop();
      return;
    }
    _reloj?.cancel();
    _codigo.clear();
    _error = null;
    _correcto = false;
    _ir(_Paso.values[_paso.index - 1]);
  }

  bool get _puedeSeguir => switch (_paso) {
    _Paso.nombre => _nombre.text.trim().length >= 2,
    _Paso.telefono => _pais.valido(_digitos) && !_buscando,
    _Paso.codigo => false,
  };

  Future<void> _seguir() async {
    if (!_puedeSeguir) return;
    switch (_paso) {
      case _Paso.nombre:
        _ir(_Paso.telefono);
      case _Paso.telefono:
        if (!widget.entrar) return _ir(_Paso.codigo);
        setState(() => _buscando = true);
        final perfil = await context.read<Sesion>().buscarCuenta(_guardado);
        if (!mounted) return;
        setState(() {
          _buscando = false;
          _sinCuenta = perfil == null;
          _cuenta = perfil;
        });
        if (perfil != null) _ir(_Paso.codigo);
      case _Paso.codigo:
        break;
    }
  }

  // ── Código ────────────────────────────────────────────────

  Future<void> _pedirCodigo() async {
    _iniciarReloj();
    if (!accesoPorSms) return;
    setState(() => _error = null);
    try {
      if (await _sms.enviar(_guardado) && mounted) _verificado();
    } on ErrorAcceso catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    }
  }

  void _iniciarReloj() {
    _reloj?.cancel();
    setState(() => _segundos = 45);
    _reloj = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_segundos <= 1) t.cancel();
      if (mounted) setState(() => _segundos--);
    });
  }

  Future<void> _verificar() async {
    if (_verificando) return;
    if (accesoPorSms) {
      setState(() {
        _verificando = true;
        _error = null;
      });
      try {
        await _sms.verificar(_codigo.text);
      } on ErrorAcceso catch (e) {
        if (!mounted) return;
        HapticFeedback.heavyImpact();
        setState(() {
          _error = e.mensaje;
          _verificando = false;
          _codigo.clear();
        });
        return;
      }
      if (!mounted) return;
    }
    _verificado();
  }

  /// Las cajas se ponen verdes un momento y sigue solo.
  Future<void> _verificado() async {
    _reloj?.cancel();
    setState(() {
      _verificando = true;
      _correcto = true;
    });
    Hapticos.exito();
    await Future<void>.delayed(const Duration(milliseconds: 520));
    if (!mounted) return;
    _focos[_Paso.codigo]!.unfocus();
    final navegador = Navigator.of(context);
    final cuenta = _cuenta;
    if (widget.entrar && cuenta != null) {
      await navegador.push(rutaRegistro<void>(RegresoPagina(perfil: cuenta)));
    } else {
      final b = BorradorRegistro()
        ..nombre = _nombre.text.trim()
        ..telefono = _guardado
        ..vivoFuera = !_pais.esMexico
        ..aceptoAvisoEn = DateTime.now();
      await navegador.push(rutaRegistro<void>(ColoniaPagina(borrador: b)));
    }
    // Si regresa, vuelve a pedir el teléfono
    if (!mounted) return;
    _codigo.clear();
    _correcto = false;
    _verificando = false;
    _ir(_Paso.telefono);
  }

  void _crearEnVez() => Navigator.of(
    context,
  ).pushReplacement(rutaRegistro<void>(PasosRegistro(telefono: _guardado)));

  // ── Vista ─────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _paso == (widget.entrar ? _Paso.telefono : _Paso.nombre),
      onPopInvokedWithResult: (hecho, _) {
        if (!hecho) _atras();
      },
      child: Scaffold(
        backgroundColor: Colores.fondoTarjeta,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 24, 0),
                child: Row(
                  children: [
                    BotonVolver(alPresionar: _atras),
                    const SizedBox(width: 14),
                    if (!widget.entrar)
                      Expanded(
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(end: _avance),
                          duration: const Duration(milliseconds: 620),
                          curve: const Cubic(0.2, 0.8, 0.2, 1),
                          builder: (_, v, _) => BarraAvance(
                            valor: v,
                            total: PasosRegistro.totalPasos,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 0),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 420),
                    switchInCurve: const Cubic(0.2, 0.8, 0.2, 1),
                    switchOutCurve: Curves.easeIn,
                    layoutBuilder: (actual, previos) => Stack(
                      alignment: Alignment.topLeft,
                      children: [...previos, ?actual],
                    ),
                    transitionBuilder: (hijo, anim) {
                      final entra = hijo.key == ValueKey(_paso);
                      // Adelante: entra de la derecha y sale a la izquierda
                      final lado = (entra == _adelante) ? 1.0 : -1.0;
                      return AnimatedBuilder(
                        animation: anim,
                        child: hijo,
                        builder: (_, hijo) => Opacity(
                          opacity: anim.value.clamp(0, 1),
                          child: Transform.translate(
                            offset: Offset(lado * 40 * (1 - anim.value), 0),
                            child: hijo,
                          ),
                        ),
                      );
                    },
                    child: KeyedSubtree(
                      key: ValueKey(_paso),
                      child: switch (_paso) {
                        _Paso.nombre => _pasoNombre(),
                        _Paso.telefono => _pasoTelefono(),
                        _Paso.codigo => _pasoCodigo(),
                      },
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                child: _acciones(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _encabezado(String titulo, String detalle) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(titulo, style: Tipografia.tituloPantalla),
      const SizedBox(height: 8),
      Text(detalle, style: Tipografia.leyenda),
    ],
  );

  Widget _pasoNombre() => SingleChildScrollView(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _encabezado(
          '¿Cómo te llamas?',
          'Así te saludamos y así aparece en tus reportes.',
        ),
        const SizedBox(height: 32),
        CampoGrande(
          controlador: _nombre,
          foco: _focos[_Paso.nombre]!,
          pista: 'Nombre y apellido',
          capitalizacion: TextCapitalization.words,
          autocompletar: const [AutofillHints.name],
          alCambiar: (_) => setState(() {}),
          alEnviar: _seguir,
        ),
      ],
    ),
  );

  Widget _pasoTelefono() {
    final primary = Theme.of(context).colorScheme.primary;
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          widget.entrar
              ? _encabezado(
                  'Qué gusto verte',
                  'Escribe el celular con el que te registraste y te '
                      'mandamos un código.',
                )
              : _encabezado(
                  'Tu número de celular',
                  'Te mandamos un código para confirmar que es tuyo.',
                ),
          const SizedBox(height: 32),
          CampoGrande(
            controlador: _telefono,
            foco: _focos[_Paso.telefono]!,
            pista: _pais.pista,
            prefijo: '${_pais.bandera} +${_pais.lada}',
            alTocarPrefijo: _elegirPais,
            teclado: TextInputType.phone,
            formatos: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(_pais.maximo),
              _FormatoTelefono(_pais),
            ],
            autocompletar: const [AutofillHints.telephoneNumberNational],
            alCambiar: (_) => setState(() => _sinCuenta = false),
            alEnviar: _seguir,
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 320),
            curve: curvaResorte,
            alignment: Alignment.topCenter,
            child: !_sinCuenta
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: 20),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colores.fondoSutil,
                        borderRadius: BorderRadius.circular(
                          Medidas.radioTarjeta,
                        ),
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
          AnimatedSize(
            duration: const Duration(milliseconds: 320),
            curve: curvaResorte,
            alignment: Alignment.topCenter,
            child: _pais.esMexico || widget.entrar
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: 20),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(LucideIcons.plane, size: 17, color: primary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Desde ${_pais.nombre} también se puede: sigues '
                            'la colonia de tu familia y te llegan sus avisos.',
                            style: Tipografia.micro.copyWith(
                              color: Colores.textoPrimario,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
          if (!widget.entrar) ...[
            const SizedBox(height: 20),
            Text.rich(
              TextSpan(
                style: Tipografia.micro,
                children: [
                  const TextSpan(text: 'Al continuar aceptas el '),
                  WidgetSpan(
                    alignment: PlaceholderAlignment.baseline,
                    baseline: TextBaseline.alphabetic,
                    child: GestureDetector(
                      onTap: () => mostrarAvisoPrivacidad(context),
                      child: Text(
                        'aviso de privacidad',
                        style: Tipografia.micro.copyWith(
                          color: primary,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                  ),
                  const TextSpan(
                    text: ' del municipio. Nunca compartimos tu número.',
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _pasoCodigo() {
    final primary = Theme.of(context).colorScheme.primary;
    const n = PasosRegistro.digitos;
    final codigo = _codigo.text;
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _encabezado(
            'Escribe el código',
            'Lo enviamos por SMS al $_telefonoBonito',
          ),
          const SizedBox(height: 32),
          // Un solo campo invisible recibe el teclado; las cajas solo dibujan
          GestureDetector(
            onTap: () => _focos[_Paso.codigo]!.requestFocus(),
            child: Stack(
              children: [
                Row(
                  children: [
                    for (var i = 0; i < n; i++) ...[
                      if (i > 0) const SizedBox(width: 10),
                      Expanded(
                        child: _Caja(
                          digito: i < codigo.length ? codigo[i] : null,
                          activa: !_correcto && i == codigo.length,
                          correcta: _correcto,
                          error: _error != null && codigo.isEmpty,
                          retraso: i,
                          color: primary,
                        ),
                      ),
                    ],
                  ],
                ),
                Positioned.fill(
                  child: Opacity(
                    opacity: 0,
                    child: TextField(
                      controller: _codigo,
                      focusNode: _focos[_Paso.codigo],
                      readOnly: _verificando,
                      keyboardType: TextInputType.number,
                      autofillHints: const [AutofillHints.oneTimeCode],
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(n),
                      ],
                      onChanged: (v) {
                        setState(() => _error = null);
                        if (v.length == n) _verificar();
                      },
                      showCursor: false,
                      enableInteractiveSelection: false,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: Text(
              key: ValueKey('${_error}_$_correcto'),
              _correcto
                  ? 'Listo, número confirmado'
                  : _error ??
                        (accesoPorSms
                            ? ''
                            : 'Modo demo: escribe cualquier código'),
              style: Tipografia.micro.copyWith(
                color: _correcto
                    ? Colores.exito
                    : _error != null
                    ? Colores.peligro
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _acciones() {
    final primary = Theme.of(context).colorScheme.primary;
    if (_paso == _Paso.codigo) {
      // Sin botón: se verifica solo al escribir el último dígito
      return SizedBox(
        height: 52,
        child: Center(
          child: _verificando && !_correcto
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: primary,
                  ),
                )
              : _segundos > 0
              ? Text(
                  'Reenviar código en 0:${_segundos.toString().padLeft(2, '0')}',
                  style: Tipografia.micro,
                )
              : BotonTexto(texto: 'Reenviar código', alPresionar: _pedirCodigo),
        ),
      );
    }
    if (_sinCuenta && _paso == _Paso.telefono) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          BotonPrimario(texto: 'Crear mi cuenta', alPresionar: _crearEnVez),
          const SizedBox(height: 8),
          BotonTexto(
            texto: 'Probar otro número',
            alPresionar: () {
              _telefono.clear();
              setState(() => _sinCuenta = false);
              _focos[_Paso.telefono]!.requestFocus();
            },
          ),
        ],
      );
    }
    return BotonPrimario(
      texto: 'Continuar',
      cargando: _buscando,
      alPresionar: _puedeSeguir ? _seguir : null,
    );
  }
}

/// Una caja del código. Al confirmar se pone verde, una tras otra.
class _Caja extends StatelessWidget {
  const _Caja({
    required this.digito,
    required this.activa,
    required this.correcta,
    required this.error,
    required this.retraso,
    required this.color,
  });

  final String? digito;
  final bool activa;
  final bool correcta;
  final bool error;
  final int retraso;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final borde = correcta
        ? Colores.exito
        : error
        ? Colores.peligro
        : activa
        ? color
        : null;
    return AnimatedContainer(
      duration: Duration(milliseconds: 220 + (correcta ? 60 * retraso : 0)),
      curve: Curves.easeOut,
      height: 64,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: correcta
            ? Colores.exitoSuave
            : activa
            ? Colores.fondoTarjeta
            : Colores.fondoSutil,
        borderRadius: BorderRadius.circular(18),
        border: borde != null ? Border.all(color: borde, width: 1.8) : null,
      ),
      child: digito != null
          ? TweenAnimationBuilder<double>(
              key: ValueKey(digito),
              tween: Tween(begin: 0.6, end: 1),
              duration: const Duration(milliseconds: 260),
              curve: curvaResorte,
              builder: (_, t, hijo) => Transform.scale(scale: t, child: hijo),
              child: Text(
                digito!,
                style: Tipografia.tituloPantalla.copyWith(
                  color: correcta ? Colores.exito : null,
                ),
              ),
            )
          : activa
          ? const _Cursor()
          : null,
    );
  }
}

class _Cursor extends StatefulWidget {
  const _Cursor();

  @override
  State<_Cursor> createState() => _CursorState();
}

class _CursorState extends State<_Cursor> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final quieto = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (!quieto && !_c.isAnimating) _c.repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _c.drive(CurveTween(curve: const Interval(0.3, 1))),
    child: Container(
      width: 2,
      height: 26,
      color: Theme.of(context).colorScheme.primary,
    ),
  );
}

/// Campo de una sola pregunta: texto grande, sin caja, con una línea debajo
/// que toma el color de la app al escribir.
class CampoGrande extends StatelessWidget {
  const CampoGrande({
    super.key,
    required this.controlador,
    required this.foco,
    this.pista,
    this.prefijo,
    this.alTocarPrefijo,
    this.teclado,
    this.formatos,
    this.capitalizacion = TextCapitalization.none,
    this.autocompletar,
    this.alCambiar,
    this.alEnviar,
  });

  final TextEditingController controlador;
  final FocusNode foco;
  final String? pista;
  final String? prefijo;

  /// Con esto el prefijo se puede tocar (para cambiar de país).
  final VoidCallback? alTocarPrefijo;
  final TextInputType? teclado;
  final List<TextInputFormatter>? formatos;
  final TextCapitalization capitalizacion;
  final Iterable<String>? autocompletar;
  final ValueChanged<String>? alCambiar;
  final VoidCallback? alEnviar;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final estilo = Tipografia.tituloPantalla;
    return ListenableBuilder(
      listenable: controlador,
      builder: (context, _) {
        final lleno = controlador.text.isNotEmpty;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                if (prefijo != null) ...[
                  _Prefijo(
                    texto: prefijo!,
                    estilo: estilo,
                    alTocar: alTocarPrefijo,
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: TextField(
                    controller: controlador,
                    focusNode: foco,
                    style: estilo,
                    cursorColor: primary,
                    cursorWidth: 2.5,
                    cursorHeight: 32,
                    keyboardType: teclado,
                    inputFormatters: formatos,
                    textCapitalization: capitalizacion,
                    autofillHints: autocompletar,
                    textInputAction: TextInputAction.next,
                    onChanged: alCambiar,
                    onSubmitted: (_) => alEnviar?.call(),
                    decoration: InputDecoration(
                      isCollapsed: true,
                      border: InputBorder.none,
                      hintText: pista,
                      hintStyle: estilo.copyWith(color: Colores.borde),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(1),
              child: Stack(
                children: [
                  Container(height: 2, color: Colores.borde),
                  AnimatedFractionallySizedBox(
                    duration: const Duration(milliseconds: 420),
                    curve: const Cubic(0.2, 0.8, 0.2, 1),
                    widthFactor: lleno ? 1 : 0,
                    child: Container(height: 2, color: primary),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// «🇲🇽 +52 ⌄»: se toca para elegir otro país.
class _Prefijo extends StatelessWidget {
  const _Prefijo({required this.texto, required this.estilo, this.alTocar});

  final String texto;
  final TextStyle estilo;
  final VoidCallback? alTocar;

  @override
  Widget build(BuildContext context) {
    final etiqueta = Text(
      texto,
      style: estilo.copyWith(color: Colores.textoSecundario),
    );
    if (alTocar == null) return etiqueta;
    return Semantics(
      button: true,
      label: 'Cambiar país, ahora $texto',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: alTocar,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            etiqueta,
            const SizedBox(width: 2),
            Icon(
              LucideIcons.chevronDown,
              size: 18,
              color: Colores.textoSecundario,
            ),
          ],
        ),
      ),
    );
  }
}

/// Lista de países; México y Estados Unidos primero.
class _HojaPaises extends StatelessWidget {
  const _HojaPaises({required this.actual});

  final Pais actual;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 4),
              child: Text(
                '¿De qué país es tu celular?',
                style: Tipografia.titulo,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
              child: Text(
                'Si vives fuera, igual puedes seguir lo que pasa en tu '
                'colonia.',
                style: Tipografia.leyenda,
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final p in paises)
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 24,
                      ),
                      leading: Text(
                        p.bandera,
                        style: const TextStyle(fontSize: 24),
                      ),
                      title: Text(p.nombre, style: Tipografia.cuerpo),
                      trailing: p == actual
                          ? Icon(LucideIcons.check, size: 20, color: primary)
                          : Text('+${p.lada}', style: Tipografia.leyenda),
                      onTap: () => Navigator.of(context).pop(p),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// «3461234567» → «346 123 4567» mientras se escribe.
class _FormatoTelefono extends TextInputFormatter {
  _FormatoTelefono(this.pais);
  final Pais pais;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue anterior,
    TextEditingValue nuevo,
  ) {
    final texto = pais.formatear(nuevo.text);
    return TextEditingValue(
      text: texto,
      selection: TextSelection.collapsed(offset: texto.length),
    );
  }
}

/// Barra de avance en segmentos que se llena de corrido ([valor] de 0 a
/// [total], con decimales mientras se anima).
class BarraAvance extends StatelessWidget {
  const BarraAvance({super.key, required this.valor, required this.total});

  final double valor;
  final int total;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Row(
      children: [
        for (var i = 0; i < total; i++) ...[
          if (i > 0) const SizedBox(width: 5),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: SizedBox(
                height: 4,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(color: Colores.borde),
                    FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: (valor - i).clamp(0.0, 1.0),
                      child: ColoredBox(color: primary),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
