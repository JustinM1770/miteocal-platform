import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../datos/modelos/propuesta.dart';
import '../../datos/repositorio.dart';
import '../../datos/sesion.dart';
import '../../nucleo/animacion/movimiento.dart';
import '../../nucleo/tema/tema.dart';
import '../../nucleo/widgets/bento.dart';
import '../../nucleo/widgets/campos.dart';
import '../../nucleo/widgets/comunes.dart';
import '../perfil/mis_publicaciones_pagina.dart';

enum _Clase { texto, parrafo, telefono, opciones, fecha, hora }

class _Campo {
  const _Campo(
    this.clave,
    this.etiqueta, {
    this.clase = _Clase.texto,
    this.pista = '',
    this.opciones = const [],
    this.opcional = false,
    this.max = 120,
  });

  /// Como la espera el panel (lib/modulos.ts). 'titulo' y 'mensaje' van
  /// aparte; lo demás, dentro de `datos`.
  final String clave;
  final String etiqueta;
  final _Clase clase;
  final String pista;
  final List<String> opciones;
  final bool opcional;

  /// Los mismos topes de firestore.rules.
  final int max;
}

const _formularios = <TipoPropuesta, List<_Campo>>{
  TipoPropuesta.negocio: [
    _Campo('titulo', 'Nombre del negocio', pista: 'Florería Primavera'),
    _Campo(
      'categoria',
      'Giro',
      clase: _Clase.opciones,
      opciones: ['Restaurantes', 'Tiendas', 'Salud', 'Servicios'],
    ),
    _Campo('direccion', 'Dirección', pista: 'Hidalgo 12, Centro', max: 160),
    _Campo('contacto', 'WhatsApp', clase: _Clase.telefono),
    _Campo('abre', 'Abre', clase: _Clase.hora),
    _Campo('cierra', 'Cierra', clase: _Clase.hora),
    _Campo(
      'mensaje',
      'Descripción',
      clase: _Clase.parrafo,
      pista: 'Qué vendes y qué te hace diferente',
      opcional: true,
      max: 1500,
    ),
  ],
  TipoPropuesta.vacante: [
    _Campo('titulo', 'Puesto', pista: 'Cajero/a de tienda'),
    _Campo('negocio', 'Negocio', pista: 'Abarrotes La Esperanza'),
    _Campo(
      'categoria',
      'Jornada',
      clase: _Clase.opciones,
      opciones: ['Tiempo completo', 'Medio tiempo', 'Por proyecto'],
    ),
    _Campo('salario', 'Sueldo', pista: '\$6,500 al mes', max: 60),
    _Campo('contacto', 'Teléfono de contacto', clase: _Clase.telefono),
    _Campo(
      'mensaje',
      'Requisitos',
      clase: _Clase.parrafo,
      pista: 'Experiencia, horario, documentos',
      max: 1500,
    ),
  ],
  TipoPropuesta.clasificado: [
    _Campo(
      'categoria',
      'Categoría',
      clase: _Clase.opciones,
      opciones: ['Vehículo', 'Inmueble', 'Servicio', 'Otro'],
    ),
    _Campo('titulo', 'Título', pista: 'Se renta casa, 3 recámaras'),
    _Campo(
      'precio',
      'Precio',
      pista: '\$4,500 al mes',
      opcional: true,
      max: 60,
    ),
    _Campo('contacto', 'Teléfono de contacto', clase: _Clase.telefono),
    _Campo(
      'mensaje',
      'Descripción',
      clase: _Clase.parrafo,
      pista: 'Estado, ubicación y detalles',
      max: 1500,
    ),
  ],
  TipoPropuesta.esquela: [
    _Campo('titulo', 'Nombre completo'),
    _Campo('fallecio', 'Falleció el', clase: _Clase.fecha),
    _Campo('lugar', 'Lugar de la misa', pista: 'Parroquia', max: 160),
    _Campo('fecha', 'Fecha de la misa', clase: _Clase.fecha),
    _Campo('hora', 'Hora', clase: _Clase.hora),
    _Campo(
      'mensaje',
      'Mensaje de la familia',
      clase: _Clase.parrafo,
      opcional: true,
      max: 1500,
    ),
  ],
};

String _titulo(TipoPropuesta t) => switch (t) {
  TipoPropuesta.negocio => 'Registra tu negocio',
  TipoPropuesta.vacante => 'Publicar vacante',
  TipoPropuesta.clasificado => 'Publicar clasificado',
  TipoPropuesta.esquela => 'Publicar esquela',
};

String _dura(TipoPropuesta t) => switch (t) {
  TipoPropuesta.negocio => 'Se queda mientras tú quieras',
  TipoPropuesta.vacante => 'Gratis · dura 30 días',
  TipoPropuesta.clasificado => 'Gratis · dura 15 días',
  TipoPropuesta.esquela => 'Gratis · dura 3 días',
};

/// Formulario para proponer un negocio, una vacante, un clasificado o una
/// esquela. El municipio lo revisa antes de que salga.
class PublicarPagina extends StatefulWidget {
  const PublicarPagina(this.tipo, {super.key, this.destacado = false});

  final TipoPropuesta tipo;

  /// Solo negocios: llega con el plan de pago ya elegido.
  final bool destacado;

  @override
  State<PublicarPagina> createState() => _PublicarPaginaState();
}

class _PublicarPaginaState extends State<PublicarPagina> {
  late final List<_Campo> _campos = _formularios[widget.tipo]!;
  late final Map<String, TextEditingController> _textos = {
    for (final c in _campos)
      if (_seEscribe(c)) c.clave: TextEditingController(),
  };
  final Map<String, String> _elegidos = {};
  late bool _destacado = widget.destacado;
  bool _qboard = true;
  bool _permiso = false;
  bool _enviando = false;
  bool _enviada = false;
  String? _error;

  static bool _seEscribe(_Campo c) =>
      const {_Clase.texto, _Clase.parrafo, _Clase.telefono}.contains(c.clase);

  @override
  void initState() {
    super.initState();
    final tel = context.read<Sesion>().perfil?.telefono ?? '';
    _textos['contacto']?.text = tel;
  }

  @override
  void dispose() {
    for (final t in _textos.values) {
      t.dispose();
    }
    super.dispose();
  }

  String _valor(_Campo c) =>
      (_seEscribe(c) ? _textos[c.clave]!.text : _elegidos[c.clave] ?? '')
          .trim();

  String? _falta() {
    for (final c in _campos) {
      final v = _valor(c);
      if (v.isEmpty) {
        if (!c.opcional) return 'Falta: ${c.etiqueta.toLowerCase()}.';
      } else if (c.clave == 'titulo' && v.length < 3) {
        return '${c.etiqueta}: escribe al menos 3 letras.';
      } else if (c.clase == _Clase.telefono && v.length != 10) {
        return 'El teléfono lleva 10 dígitos.';
      }
    }
    if (widget.tipo == TipoPropuesta.esquela && !_permiso) {
      return 'Confirma que tienes el permiso de la familia.';
    }
    return null;
  }

  Future<void> _enviar() async {
    FocusScope.of(context).unfocus();
    final falta = _falta();
    if (falta != null) {
      HapticFeedback.lightImpact();
      setState(() => _error = falta);
      return;
    }
    final perfil = context.read<Sesion>().perfil;
    if (perfil == null) return;
    setState(() {
      _enviando = true;
      _error = null;
    });
    final valores = {for (final c in _campos) c.clave: _valor(c)}
      ..removeWhere((_, v) => v.isEmpty);
    final titulo = valores.remove('titulo')!;
    final mensaje = valores.remove('mensaje') ?? '';
    try {
      await context.read<Repositorio>().enviarPropuesta(
        NuevaPropuesta(
          tipo: widget.tipo,
          titulo: titulo,
          mensaje: mensaje,
          datos: {
            ...valores,
            if (widget.tipo == TipoPropuesta.negocio) ...{
              'plan': _destacado ? 'destacado' : 'gratis',
              if (_destacado) 'qboard': _qboard ? 'si' : 'no',
            },
            if (widget.tipo == TipoPropuesta.esquela) 'permiso': 'si',
          },
        ),
        perfil,
      );
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() => _enviada = true);
    } catch (e) {
      debugPrint('No se pudo enviar la propuesta: $e');
      if (!mounted) return;
      setState(() {
        _enviando = false;
        _error = 'No pudimos enviarlo. Revisa tu conexión e intenta de nuevo.';
      });
    }
  }

  Future<void> _elegirFecha(_Campo c) async {
    final hoy = DateUtils.dateOnly(DateTime.now());
    final pasada = c.clave == 'fallecio';
    final f = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(_elegidos[c.clave] ?? '') ?? hoy,
      firstDate: pasada ? hoy.subtract(const Duration(days: 365)) : hoy,
      lastDate: pasada ? hoy : hoy.add(const Duration(days: 60)),
    );
    if (f == null || !mounted) return;
    setState(() => _elegidos[c.clave] = f.toIso8601String().substring(0, 10));
  }

  Future<void> _elegirHora(_Campo c) async {
    final actual =
        (_elegidos[c.clave] ?? (c.clave == 'cierra' ? '20:00' : '09:00')).split(
          ':',
        );
    final h = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: int.parse(actual[0]),
        minute: int.parse(actual[1]),
      ),
    );
    if (h == null || !mounted) return;
    String dos(int n) => n.toString().padLeft(2, '0');
    setState(() => _elegidos[c.clave] = '${dos(h.hour)}:${dos(h.minute)}');
  }

  Widget _control(_Campo c) {
    switch (c.clase) {
      case _Clase.opciones:
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final o in c.opciones)
              _Opcion(
                o,
                elegida: _elegidos[c.clave] == o,
                alTocar: () => setState(() => _elegidos[c.clave] = o),
              ),
          ],
        );
      case _Clase.fecha || _Clase.hora:
        final esFecha = c.clase == _Clase.fecha;
        final v = _elegidos[c.clave];
        final f = esFecha && v != null ? DateTime.parse(v) : null;
        return _Selector(
          f != null
              ? '${f.day} ${CajaFecha.meses[f.month - 1].toLowerCase()} ${f.year}'
              : v,
          icono: esFecha ? LucideIcons.calendar : LucideIcons.clock,
          alTocar: () => esFecha ? _elegirFecha(c) : _elegirHora(c),
        );
      case _Clase.telefono:
        return Entrada(
          controlador: _textos[c.clave]!,
          prefijo: '+52',
          pista: '10 dígitos',
          teclado: TextInputType.phone,
          formatos: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(10),
          ],
        );
      case _Clase.texto || _Clase.parrafo:
        return Entrada(
          controlador: _textos[c.clave]!,
          pista: c.pista,
          lineas: c.clase == _Clase.parrafo ? 4 : 1,
          capitalizacion: TextCapitalization.sentences,
          formatos: [LengthLimitingTextInputFormatter(c.max)],
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_enviada) return _Recibida(widget.tipo, destacado: _destacado);
    final negocio = widget.tipo == TipoPropuesta.negocio;
    final filas = <Widget>[];
    for (var i = 0; i < _campos.length; i++) {
      final c = _campos[i];
      Widget celda(_Campo x) => CampoFormulario(
        etiqueta: x.opcional ? '${x.etiqueta} (opcional)' : x.etiqueta,
        child: _control(x),
      );
      if (filas.isNotEmpty) filas.add(const SizedBox(height: 18));
      // Abre y cierra caben juntos
      if (c.clave == 'abre') {
        filas.add(
          Row(
            children: [
              Expanded(child: celda(c)),
              const SizedBox(width: 10),
              Expanded(child: celda(_campos[++i])),
            ],
          ),
        );
      } else {
        filas.add(celda(c));
      }
    }

    return PantallaBento(
      titulo: _titulo(widget.tipo),
      subtitulo: _dura(widget.tipo),
      hijos: [
        Bento(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: filas,
          ),
        ),
        if (negocio) ...[
          const TituloBento('Cómo quieres aparecer'),
          _Plan(
            titulo: 'En el directorio',
            precio: 'Gratis',
            puntos: const ['Tu ficha con horario y WhatsApp'],
            elegido: !_destacado,
            alTocar: () => setState(() => _destacado = false),
          ),
          const SizedBox(height: 10),
          _Plan(
            titulo: 'Destacado',
            precio: '\$$precioDestacado al mes',
            puntos: const [
              'Página de Destacados y primeros lugares',
              'Publicidad en el inicio de la app',
              'Tu tienda en línea con qboard.mx',
            ],
            elegido: _destacado,
            alTocar: () => setState(() => _destacado = true),
            extra: _destacado
                ? _Casilla(
                    'Quiero mi tienda en qboard. Acepto que reciba el nombre '
                    'y WhatsApp de mi negocio para abrirla.',
                    marcada: _qboard,
                    alCambiar: (v) => setState(() => _qboard = v),
                  )
                : null,
          ),
        ],
        if (widget.tipo == TipoPropuesta.esquela) ...[
          const SizedBox(height: 10),
          Bento(
            child: _Casilla(
              'Soy familiar o tengo el permiso de la familia para publicarla.',
              marcada: _permiso,
              alCambiar: (v) => setState(() => _permiso = v),
            ),
          ),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 16, 6, 16),
          child: Text(
            [
              if (_textos.containsKey('contacto'))
                'El teléfono que escribas se verá en el anuncio.',
              if (negocio && _destacado)
                'Aquí no se cobra nada: te contactamos para activar el plan.',
              'El municipio lo revisa antes de publicarlo.',
            ].join(' '),
            style: Tipografia.micro,
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          child: _error == null
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.fromLTRB(6, 0, 6, 14),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      _error!,
                      style: Tipografia.subtitulo.copyWith(
                        color: Colores.peligro,
                      ),
                    ),
                  ),
                ),
        ),
        BotonPildora(
          _enviando ? 'Enviando…' : 'Enviar a revisión',
          alTocar: _enviando ? null : _enviar,
        ),
      ],
    );
  }
}

class _Recibida extends StatelessWidget {
  const _Recibida(this.tipo, {required this.destacado});
  final TipoPropuesta tipo;
  final bool destacado;

  @override
  Widget build(BuildContext context) => PantallaBento(
    titulo: '',
    hijos: escalonar([
      const SizedBox(height: 70),
      Center(
        child: Burbuja(
          LucideIcons.check,
          tam: 72,
          fondo: Colores.exitoSuave,
          color: Colores.exito,
        ),
      ),
      const SizedBox(height: 20),
      Text(
        'Lo recibimos',
        textAlign: TextAlign.center,
        style: Tipografia.tituloPantalla,
      ),
      const SizedBox(height: 8),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Text(
          destacado && tipo == TipoPropuesta.negocio
              ? 'El municipio revisa tu negocio y te contactamos para activar '
                    'el plan Destacado.'
              : 'El municipio lo revisa y se publica. En tu perfil ves en qué '
                    'va.',
          textAlign: TextAlign.center,
          style: Tipografia.cuerpoNormal,
        ),
      ),
      const SizedBox(height: 28),
      BotonPildora(
        'Ver mis publicaciones',
        alTocar: () => Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => const MisPublicacionesPagina(),
          ),
        ),
      ),
    ]),
  );
}

class _Opcion extends StatelessWidget {
  const _Opcion(this.texto, {required this.elegida, required this.alTocar});
  final String texto;
  final bool elegida;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: elegida,
    child: GestureDetector(
      onTap: alTocar,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: elegida ? Colores.fondoInverso : Colores.fondoSutil,
          borderRadius: BorderRadius.circular(99),
        ),
        child: Text(
          texto,
          style: Tipografia.subtitulo.copyWith(
            color: elegida ? Colores.textoInverso : Colores.textoPrimario,
          ),
        ),
      ),
    ),
  );
}

/// Como [Entrada], pero abre un calendario o un reloj.
class _Selector extends StatelessWidget {
  const _Selector(this.valor, {required this.icono, required this.alTocar});
  final String? valor;
  final IconData icono;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: GestureDetector(
      onTap: alTocar,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colores.fondoSutil,
          borderRadius: BorderRadius.circular(Medidas.radioBoton),
        ),
        child: Row(
          children: [
            Icon(icono, size: 18, color: Colores.textoSecundario),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                valor ?? 'Elegir',
                style: Tipografia.cuerpoNormal.copyWith(
                  color: valor == null ? Colores.textoSecundario : null,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Casilla extends StatelessWidget {
  const _Casilla(this.texto, {required this.marcada, required this.alCambiar});
  final String texto;
  final bool marcada;
  final ValueChanged<bool> alCambiar;

  @override
  Widget build(BuildContext context) => Semantics(
    checked: marcada,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => alCambiar(!marcada),
      child: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: marcada ? Colores.fondoInverso : Colores.fondoSutil,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: marcada ? Colores.fondoInverso : Colores.borde,
              ),
            ),
            child: marcada
                ? const Icon(
                    LucideIcons.check,
                    size: 15,
                    color: Colores.textoInverso,
                  )
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(texto, style: Tipografia.leyenda)),
        ],
      ),
    ),
  );
}

class _Plan extends StatelessWidget {
  const _Plan({
    required this.titulo,
    required this.precio,
    required this.puntos,
    required this.elegido,
    required this.alTocar,
    this.extra,
  });

  final String titulo;
  final String precio;
  final List<String> puntos;
  final bool elegido;
  final VoidCallback alTocar;
  final Widget? extra;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: elegido,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          width: 2,
          color: elegido ? Colores.textoPrimario : Colors.transparent,
        ),
      ),
      child: Bento(
        alTocar: alTocar,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(titulo, style: Tipografia.titulo)),
                Text(precio, style: Tipografia.cuerpo),
              ],
            ),
            for (final p in puntos) ...[
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(
                      LucideIcons.check,
                      size: 15,
                      color: Colores.textoSecundario,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(p, style: Tipografia.leyenda)),
                ],
              ),
            ],
            if (extra != null) ...[const SizedBox(height: 16), extra!],
          ],
        ),
      ),
    ),
  );
}
