import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../datos/modelos/tramite.dart';
import '../../datos/repositorio.dart';
import '../../datos/sesion.dart';
import '../../nucleo/servicios/hapticos.dart';
import '../../nucleo/tema/tema.dart';
import '../../nucleo/widgets/botones.dart';
import '../../nucleo/widgets/campos.dart';
import '../../nucleo/widgets/comunes.dart';
import '../../nucleo/widgets/shimmer_placeholders.dart';

/// 17 · Trámites: el vecino ve requisitos, sube sus documentos, aparta su
/// cita y sigue el avance. Va UNA vez a la oficina, a recoger o a firmar.
class TramitesPagina extends StatefulWidget {
  const TramitesPagina({super.key, this.municipio = ''});

  final String municipio;

  @override
  State<TramitesPagina> createState() => _TramitesPaginaState();
}

class _TramitesPaginaState extends State<TramitesPagina> {
  late final Repositorio _repo = context.read<Repositorio>();
  late final Stream<List<Solicitud>> _mias = _repo.misSolicitudes();
  final _buscar = TextEditingController();
  List<Tramite>? _tramites;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() => _error = false);
    try {
      final l = await _repo.tramites();
      if (mounted) setState(() => _tramites = l);
    } catch (_) {
      if (mounted) setState(() => _error = true);
    }
  }

  @override
  void dispose() {
    _buscar.dispose();
    super.dispose();
  }

  void _abrir(Widget pagina) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => pagina));

  @override
  Widget build(BuildContext context) {
    final todos = _tramites;
    final q = _buscar.text.trim().toLowerCase();
    final visibles = (todos ?? const <Tramite>[])
        .where(
          (t) =>
              q.isEmpty ||
              t.nombre.toLowerCase().contains(q) ||
              t.dependencia.toLowerCase().contains(q),
        )
        .toList();
    final porDependencia = <String, List<Tramite>>{};
    for (final t in visibles) {
      porDependencia.putIfAbsent(t.dependencia, () => []).add(t);
    }

    return PantallaModulo(
      titulo: 'Trámites',
      subtitulo: 'Pide desde aquí y ve una sola vez a la oficina',
      hijos: [
        StreamBuilder<List<Solicitud>>(
          stream: _mias,
          builder: (context, s) {
            final mias = s.data ?? const <Solicitud>[];
            if (mias.isEmpty) return const SizedBox.shrink();
            return Lateral(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('MIS TRÁMITES', style: Tipografia.etiqueta),
                  const SizedBox(height: 11),
                  for (final m in mias) ...[
                    _FilaSolicitud(
                      solicitud: m,
                      alTocar: () => _abrir(SolicitudPagina(solicitud: m)),
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
              ),
            );
          },
        ),
        Lateral(
          child: Entrada(
            controlador: _buscar,
            pista: 'Buscar trámite o dependencia',
            icono: LucideIcons.search,
            alCambiar: (_) => setState(() {}),
          ),
        ),
        if (_error)
          Vacio.error(alReintentar: _cargar)
        else if (todos == null)
          const Lateral(child: ShimmerLista(cantidad: 4))
        else if (todos.isEmpty)
          const Vacio(
            texto: 'Tu municipio todavía no publica trámites en la app.',
            icono: LucideIcons.fileText,
          )
        else if (visibles.isEmpty)
          const Vacio(texto: 'Ningún trámite coincide con tu búsqueda.')
        else
          for (final MapEntry(key: dep, value: lista) in porDependencia.entries)
            Lateral(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(dep.toUpperCase(), style: Tipografia.etiqueta),
                  const SizedBox(height: 11),
                  for (final t in lista) ...[
                    _FilaTramite(
                      tramite: t,
                      alTocar: () => _abrir(TramitePagina(tramite: t)),
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
              ),
            ),
      ],
    );
  }
}

String precio(num costo) => costo <= 0
    ? 'Gratis'
    : '\$${costo % 1 == 0 ? costo.toInt() : costo.toStringAsFixed(2)}';

const _diasSemana = ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'];
const _meses = [
  'ene',
  'feb',
  'mar',
  'abr',
  'may',
  'jun',
  'jul',
  'ago',
  'sep',
  'oct',
  'nov',
  'dic',
];

/// «mar 6 ene · 10:20», en hora del municipio.
String fechaCita(DateTime instante) {
  final r = relojMunicipio(instante);
  return '${_diasSemana[r.weekday - 1]} ${r.day} ${_meses[r.month - 1]} · ${hora(instante)}';
}

String hora(DateTime instante) {
  final r = relojMunicipio(instante);
  return '${r.hour}:${r.minute.toString().padLeft(2, '0')}';
}

class _FilaTramite extends StatelessWidget {
  const _FilaTramite({required this.tramite, required this.alTocar});

  final Tramite tramite;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    return TarjetaBorde(
      relleno: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      alTocar: alTocar,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tramite.nombre, style: Tipografia.subtitulo),
                const SizedBox(height: 3),
                Text(
                  '${precio(tramite.costo)} · ${tramite.modalidad.nombre}'
                  '${tramite.dias > 0 ? ' · ${tramite.dias} ${tramite.dias == 1 ? 'día' : 'días'}' : ''}',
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
    );
  }
}

(Color, Color) _colores(EstadoSolicitud e) => switch (e) {
  EstadoSolicitud.faltaDocumento => (Colores.avisoSuave, Colores.aviso),
  EstadoSolicitud.lista => (Colores.exitoSuave, Colores.exito),
  EstadoSolicitud.rechazada => (Colores.peligroSuave, Colores.peligro),
  _ => (Colores.fondoSutil, Colores.textoSecundario),
};

class _FilaSolicitud extends StatelessWidget {
  const _FilaSolicitud({required this.solicitud, required this.alTocar});

  final Solicitud solicitud;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final (fondo, color) = _colores(solicitud.estado);
    return TarjetaBorde(
      relleno: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      alTocar: alTocar,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(solicitud.tramite, style: Tipografia.subtitulo),
                const SizedBox(height: 3),
                Text(
                  solicitud.cita != null && !solicitud.estado.cerrada
                      ? '${solicitud.folio} · Cita ${fechaCita(solicitud.cita!)}'
                      : solicitud.folio,
                  style: Tipografia.micro,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Pastilla(texto: solicitud.estado.nombre, fondo: fondo, color: color),
        ],
      ),
    );
  }
}

/// Toma la foto de un documento (cámara o galería), ya reducida como las
/// de los reportes: legible y ligera.
Future<Uint8List?> _fotoDocumento(BuildContext context) async {
  final fuente = await showModalBottomSheet<ImageSource>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(LucideIcons.camera),
            title: const Text('Tomar foto'),
            onTap: () => Navigator.pop(context, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(LucideIcons.image),
            title: const Text('Elegir de la galería'),
            onTap: () => Navigator.pop(context, ImageSource.gallery),
          ),
        ],
      ),
    ),
  );
  if (fuente == null) return null;
  try {
    final archivo = await ImagePicker().pickImage(
      source: fuente,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 75,
    );
    return archivo == null ? null : await archivo.readAsBytes();
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No pudimos abrir la cámara. Revisa los permisos.'),
        ),
      );
    }
    return null;
  }
}

/// Un requisito: su nombre y, si ya tomó la foto, la miniatura.
class _Requisito extends StatelessWidget {
  const _Requisito({
    required this.nombre,
    required this.foto,
    required this.alTomar,
    this.motivo,
  });

  final String nombre;
  final Uint8List? foto;
  final VoidCallback alTomar;
  final String? motivo;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return TarjetaBorde(
      relleno: const EdgeInsets.all(12),
      alTocar: alTomar,
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 48,
              height: 48,
              child: foto != null
                  ? Image.memory(foto!, fit: BoxFit.cover)
                  : ColoredBox(
                      color: Colores.fondoSutil,
                      child: Icon(LucideIcons.camera, size: 20, color: primary),
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(nombre, style: Tipografia.cuerpo),
                const SizedBox(height: 2),
                Text(
                  motivo ??
                      (foto != null
                          ? 'Foto lista · tocar para cambiar'
                          : 'Tocar para subir foto (opcional)'),
                  style: Tipografia.micro.copyWith(
                    color: motivo != null ? Colores.aviso : null,
                  ),
                ),
              ],
            ),
          ),
          if (foto != null)
            Icon(LucideIcons.check, size: 18, color: Colores.exito),
        ],
      ),
    );
  }
}

/// Detalle de un trámite y la solicitud: documentos, cita y entrega.
class TramitePagina extends StatefulWidget {
  const TramitePagina({super.key, required this.tramite});

  final Tramite tramite;

  @override
  State<TramitePagina> createState() => _TramitePaginaState();
}

class _TramitePaginaState extends State<TramitePagina> {
  late final Repositorio _repo = context.read<Repositorio>();
  Tramite get _t => widget.tramite;
  late final List<Uint8List?> _fotos = List.filled(_t.requisitos.length, null);
  Entrega _entrega = Entrega.oficina;
  bool _enviando = false;

  // Cita
  Agenda? _agenda;
  late final List<DateTime> _dias = _proximosDias();
  DateTime? _dia;
  Set<DateTime> _ocupados = const {};
  bool _cargandoTurnos = false;
  bool _errorTurnos = false;
  DateTime? _turno;

  @override
  void initState() {
    super.initState();
    if (_t.conCita) _cargarAgenda();
  }

  /// Los próximos 21 días del municipio a partir de mañana (sin mismo día:
  /// la oficina necesita ver la solicitud antes).
  static List<DateTime> _proximosDias() {
    final hoy = fechaMunicipio();
    return [
      for (var i = 1; i <= 21; i++)
        DateTime.utc(hoy.year, hoy.month, hoy.day + i),
    ];
  }

  Future<void> _cargarAgenda() async {
    final a = await _repo.agendaDe(_t.dependencia);
    if (!mounted) return;
    final conTurnos = _dias.where((d) => a.turnos(d).isNotEmpty).toList();
    setState(() => _agenda = a);
    if (conTurnos.isNotEmpty) _elegirDia(conTurnos.first);
  }

  Future<void> _elegirDia(DateTime d) async {
    final a = _agenda;
    if (a == null) return;
    setState(() {
      _dia = d;
      _turno = null;
      _cargandoTurnos = true;
      _errorTurnos = false;
    });
    try {
      final o = await _repo.turnosOcupados(a, d);
      if (!mounted || _dia != d) return;
      setState(() {
        _ocupados = o;
        _cargandoTurnos = false;
      });
    } catch (_) {
      if (!mounted || _dia != d) return;
      setState(() {
        _cargandoTurnos = false;
        _errorTurnos = true;
      });
    }
  }

  Future<void> _tomar(int i) async {
    final f = await _fotoDocumento(context);
    if (f != null && mounted) setState(() => _fotos[i] = f);
  }

  void _aviso(String texto) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(texto)));

  Future<void> _enviar() async {
    final perfil = context.read<Sesion>().perfil;
    if (perfil == null) return;
    if (_t.conCita && _turno == null) {
      _aviso('Elige el día y la hora de tu cita.');
      return;
    }
    setState(() => _enviando = true);
    try {
      final s = await _repo.enviarSolicitud(
        NuevaSolicitud(
          tramite: _t,
          fotos: _fotos,
          cita: _turno,
          entrega: _entrega,
        ),
        perfil,
      );
      Hapticos.exito();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Folio ${s.folio}', style: Tipografia.titulo),
          content: Text(
            [
              'Recibimos tu solicitud de ${s.tramite}.',
              if (s.cita != null) 'Tu cita: ${fechaCita(s.cita!)}.',
              if (s.documentos.any((d) => d.url == null))
                'Lleva en papel los documentos que no subiste.',
              if ((s.costo ?? 0) > 0)
                'Pagas ${precio(s.costo!)} en ventanilla.',
              'Te avisamos aquí cuando cambie.',
            ].join('\n\n'),
            style: Tipografia.leyenda,
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Listo'),
            ),
          ],
        ),
      );
      if (mounted) Navigator.of(context).pop();
    } on CitaOcupada {
      _aviso('Alguien tomó ese horario hace un momento. Elige otro.');
      if (_dia != null) unawaited(_elegirDia(_dia!));
    } on EsperaParaReportar catch (e) {
      _aviso(
        'Acabas de enviar un trámite. Espera ${e.falta.inSeconds.clamp(1, 60)} segundos.',
      );
    } on SinSenalParaTramite {
      _aviso('Necesitas señal para enviar el trámite y apartar tu cita.');
    } catch (_) {
      _aviso('No se pudo enviar. Revisa tu conexión e intenta de nuevo.');
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final entregas = [
      Entrega.oficina,
      if (_t.paraPaisanos) ...[Entrega.familiar, Entrega.paqueteria],
    ];

    return PantallaModulo(
      titulo: _t.nombre,
      subtitulo: _t.dependencia,
      hijos: [
        Lateral(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_t.descripcion.isNotEmpty) ...[
                Text(_t.descripcion, style: Tipografia.cuerpoNormal),
                const SizedBox(height: 12),
              ],
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  Pastilla(
                    texto: precio(_t.costo),
                    fondo: Colores.fondoSutil,
                    color: Colores.textoPrimario,
                  ),
                  Pastilla(
                    texto: _t.modalidad.nombre,
                    fondo: Colores.fondoSutil,
                    color: Colores.textoPrimario,
                  ),
                  if (_t.dias > 0)
                    Pastilla(
                      texto:
                          'Listo en ${_t.dias} ${_t.dias == 1 ? 'día hábil' : 'días hábiles'}',
                      fondo: Colores.fondoSutil,
                      color: Colores.textoPrimario,
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(_t.modalidad.ayuda, style: Tipografia.micro),
            ],
          ),
        ),
        if (_t.requisitos.isNotEmpty)
          Lateral(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('DOCUMENTOS', style: Tipografia.etiqueta),
                const SizedBox(height: 4),
                Text(
                  'Súbelos con foto para que los revisen antes. Lo que no subas, llévalo en papel.',
                  style: Tipografia.micro,
                ),
                const SizedBox(height: 11),
                for (final (i, r) in _t.requisitos.indexed) ...[
                  _Requisito(
                    nombre: r,
                    foto: _fotos[i],
                    alTomar: () => _tomar(i),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ),
          ),
        if (_t.conCita) Lateral(child: _selectorCita(primary)),
        if (entregas.length > 1)
          Lateral(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('¿CÓMO LO RECIBES?', style: Tipografia.etiqueta),
                const SizedBox(height: 11),
                SegmentedButton<Entrega>(
                  segments: [
                    for (final e in entregas)
                      ButtonSegment(
                        value: e,
                        label: Text(switch (e) {
                          Entrega.oficina => 'Yo',
                          Entrega.familiar => 'Familiar',
                          Entrega.paqueteria => 'Paquetería',
                        }),
                      ),
                  ],
                  selected: {_entrega},
                  showSelectedIcon: false,
                  onSelectionChanged: (s) => setState(() => _entrega = s.first),
                ),
                const SizedBox(height: 6),
                Text(_entrega.nombre, style: Tipografia.micro),
              ],
            ),
          ),
        Lateral(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BotonPrimario(
                texto: 'Enviar solicitud',
                icono: LucideIcons.send,
                cargando: _enviando,
                alPresionar: _enviando ? null : _enviar,
              ),
              if (_t.costo > 0) ...[
                const SizedBox(height: 8),
                Text(
                  'El pago (${precio(_t.costo)}) se hace en ventanilla. Pronto también en la app.',
                  style: Tipografia.micro,
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _selectorCita(Color primary) {
    final a = _agenda;
    final diasConTurno = a == null
        ? const <DateTime>[]
        : _dias.where((d) => a.turnos(d).isNotEmpty).toList();
    final turnos = a == null || _dia == null
        ? const <DateTime>[]
        : a.turnos(_dia!);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('TU CITA', style: Tipografia.etiqueta),
        const SizedBox(height: 11),
        if (a == null)
          const ShimmerLista(cantidad: 1)
        else if (diasConTurno.isEmpty)
          Text(
            'No hay horarios de cita en las próximas semanas. Llama a la oficina.',
            style: Tipografia.leyenda,
          )
        else ...[
          SizedBox(
            height: 62,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: diasConTurno.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final d = diasConTurno[i];
                final elegido = d == _dia;
                return GestureDetector(
                  onTap: () {
                    Hapticos.seleccion();
                    _elegirDia(d);
                  },
                  child: Container(
                    width: 54,
                    decoration: BoxDecoration(
                      color: elegido ? primary : Colores.fondoTarjeta,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: elegido ? primary : Colores.borde,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          _diasSemana[d.weekday - 1],
                          style: Tipografia.micro.copyWith(
                            color: elegido ? Colores.textoInverso : null,
                          ),
                        ),
                        Text(
                          '${d.day}',
                          style: Tipografia.subtitulo.copyWith(
                            color: elegido ? Colores.textoInverso : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          if (_cargandoTurnos)
            const ShimmerLista(cantidad: 1)
          else if (_errorTurnos)
            Vacio.error(alReintentar: () => _elegirDia(_dia!))
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final t in turnos)
                  ChoiceChip(
                    label: Text(hora(t)),
                    selected: t == _turno,
                    onSelected: _ocupados.contains(t)
                        ? null
                        : (_) {
                            Hapticos.seleccion();
                            setState(() => _turno = t);
                          },
                  ),
              ],
            ),
          if (!_cargandoTurnos &&
              !_errorTurnos &&
              turnos.isNotEmpty &&
              turnos.every(_ocupados.contains)) ...[
            const SizedBox(height: 6),
            Text(
              'Ese día ya está lleno. Prueba otro.',
              style: Tipografia.micro,
            ),
          ],
        ],
      ],
    );
  }
}

/// Seguimiento de una solicitud. Si el municipio pide corregir un
/// documento, desde aquí se sube de nuevo.
class SolicitudPagina extends StatefulWidget {
  const SolicitudPagina({super.key, required this.solicitud});

  final Solicitud solicitud;

  @override
  State<SolicitudPagina> createState() => _SolicitudPaginaState();
}

class _SolicitudPaginaState extends State<SolicitudPagina> {
  late final Repositorio _repo = context.read<Repositorio>();
  late final Stream<List<Solicitud>> _mias = _repo.misSolicitudes();
  final _nuevas = <int, Uint8List>{};
  bool _enviando = false;

  static const _pasos = [
    EstadoSolicitud.recibida,
    EstadoSolicitud.enRevision,
    EstadoSolicitud.lista,
    EstadoSolicitud.entregada,
  ];

  Future<void> _corregir(Solicitud s) async {
    setState(() => _enviando = true);
    try {
      await _repo.corregirDocumentos(s, _nuevas);
      Hapticos.exito();
      _nuevas.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Listo, la revisan de nuevo.')),
        );
      }
    } on DocumentoSinSubir {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No se pudo subir la foto. Inténtalo con mejor señal o lleva '
              'el documento en papel a la oficina.',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo enviar. Revisa tu conexión.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Solicitud>>(
      stream: _mias,
      builder: (context, snap) {
        // La versión más reciente (el panel la va cambiando)
        final s =
            snap.data?.where((x) => x.id == widget.solicitud.id).firstOrNull ??
            widget.solicitud;
        final (fondo, color) = _colores(s.estado);
        final corregir = s.estado == EstadoSolicitud.faltaDocumento;
        final paso = _pasos.indexOf(
          corregir ? EstadoSolicitud.enRevision : s.estado,
        );

        return PantallaModulo(
          titulo: s.tramite,
          subtitulo: 'Folio ${s.folio} · ${s.dependencia}',
          hijos: [
            Lateral(
              child: TarjetaBorde(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Pastilla(
                      texto: s.estado.nombre,
                      fondo: fondo,
                      color: color,
                    ),
                    const SizedBox(height: 10),
                    Text(s.estado.aviso, style: Tipografia.cuerpo),
                    if (!s.estado.cerrada ||
                        s.estado == EstadoSolicitud.entregada) ...[
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          for (final (i, _) in _pasos.indexed) ...[
                            Expanded(
                              child: Container(
                                height: 4,
                                decoration: BoxDecoration(
                                  color: i <= paso
                                      ? Theme.of(context).colorScheme.primary
                                      : Colores.borde,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ),
                            if (i < _pasos.length - 1) const SizedBox(width: 4),
                          ],
                        ],
                      ),
                    ],
                    if (s.cita != null && !s.estado.cerrada) ...[
                      const SizedBox(height: 12),
                      Text(
                        'Cita: ${fechaCita(s.cita!)}',
                        style: Tipografia.subtitulo,
                      ),
                    ],
                    if ((s.costo ?? 0) > 0) ...[
                      const SizedBox(height: 6),
                      Text(
                        s.pagado
                            ? 'Pagado · ${precio(s.costo!)}'
                            : 'Pago pendiente en ventanilla · ${precio(s.costo!)}',
                        style: Tipografia.micro,
                      ),
                    ],
                    const SizedBox(height: 6),
                    Text(s.entrega.nombre, style: Tipografia.micro),
                  ],
                ),
              ),
            ),
            if (s.notas.isNotEmpty)
              Lateral(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('MENSAJES DE LA OFICINA', style: Tipografia.etiqueta),
                    const SizedBox(height: 11),
                    for (final n in s.notas) ...[
                      TarjetaBorde(
                        child: Text(n, style: Tipografia.cuerpoNormal),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ],
                ),
              ),
            if (s.documentos.isNotEmpty)
              Lateral(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('DOCUMENTOS', style: Tipografia.etiqueta),
                    const SizedBox(height: 11),
                    for (final (i, d) in s.documentos.indexed) ...[
                      if (corregir && d.rechazado)
                        _Requisito(
                          nombre: d.nombre,
                          foto: _nuevas[i],
                          motivo: _nuevas[i] == null
                              ? (d.motivo ?? 'Rechazado: súbelo de nuevo')
                              : null,
                          alTomar: () async {
                            final f = await _fotoDocumento(context);
                            if (f != null && mounted) {
                              setState(() => _nuevas[i] = f);
                            }
                          },
                        )
                      else
                        TarjetaBorde(
                          relleno: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(d.nombre, style: Tipografia.cuerpo),
                              ),
                              Text(switch (d.estado) {
                                'aceptado' => 'Aceptado',
                                'rechazado' => 'Rechazado',
                                _ =>
                                  d.url == null
                                      ? 'Llévalo en papel'
                                      : 'Enviado',
                              }, style: Tipografia.micro),
                            ],
                          ),
                        ),
                      const SizedBox(height: 8),
                    ],
                    if (corregir) ...[
                      const SizedBox(height: 4),
                      BotonPrimario(
                        texto: 'Enviar corrección',
                        icono: LucideIcons.upload,
                        cargando: _enviando,
                        alPresionar: _nuevas.isEmpty || _enviando
                            ? null
                            : () => _corregir(s),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
