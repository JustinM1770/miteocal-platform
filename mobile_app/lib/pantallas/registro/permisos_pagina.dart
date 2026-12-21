import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../datos/modelos/perfil.dart';
import '../../datos/sesion.dart';
import '../../nucleo/animacion/movimiento.dart';
import '../../nucleo/servicios/notificaciones.dart';
import '../../nucleo/servicios/ubicacion.dart';
import '../../nucleo/tema/tema.dart';
import '../../nucleo/widgets/botones.dart';
import '../../nucleo/widgets/campos.dart';
import 'flujo_registro.dart';
import 'listo_pagina.dart';
import 'registro_pasos.dart';

const _clave = 'permisos_vistos';

/// Último paso del registro (y de «Ya tengo cuenta»): si en este teléfono
/// todavía no se explicaron los permisos, pasa por [PermisosPagina]. Una
/// cuenta nueva termina en «Listo» ([ListoPagina]); al volver a entrar ya
/// hubo «Hola de nuevo», así que entra directo.
Future<void> terminarRegistro(
  BuildContext context,
  Perfil perfil, {
  bool nueva = true,
}) async {
  final sesion = context.read<Sesion>();
  final navegador = Navigator.of(context);
  final prefs = await SharedPreferences.getInstance();
  if (prefs.getBool(_clave) == true) {
    if (nueva) {
      await navegador.push(rutaRegistro<void>(ListoPagina(perfil: perfil)));
    } else {
      await sesion.guardar(perfil);
    }
    return;
  }
  await navegador.push(
    rutaRegistro<void>(PermisosPagina(perfil: perfil, nueva: nueva)),
  );
}

/// Explica para qué sirve cada permiso antes de que el sistema pregunte.
/// Así el «Permitir» del sistema llega cuando el vecino ya sabe por qué.
class PermisosPagina extends StatefulWidget {
  const PermisosPagina({super.key, required this.perfil, this.nueva = true});

  final Perfil perfil;
  final bool nueva;

  @override
  State<PermisosPagina> createState() => _PermisosPaginaState();
}

class _PermisosPaginaState extends State<PermisosPagina> {
  bool? _avisos;
  bool? _ubicacion;
  // Lo pidió y el sistema dijo que no (o ya estaba negado desde antes)
  bool _avisosNegados = false;
  bool _ubicacionNegada = false;
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    _revisar();
  }

  Future<void> _revisar() async {
    final n = Notificaciones.instancia;
    await n.iniciar();
    final avisos = kIsWeb ? false : await n.permitidas();
    final ubicacion = await Ubicacion.permitida();
    if (!mounted) return;
    setState(() {
      _avisos = avisos;
      _ubicacion = ubicacion;
    });
  }

  Future<void> _pedirAvisos() async {
    final ok = kIsWeb ? true : await Notificaciones.instancia.pedirPermiso();
    if (mounted) {
      setState(() {
        _avisos = ok;
        _avisosNegados = !ok;
      });
    }
  }

  Future<void> _pedirUbicacion() async {
    final ok = await Ubicacion.pedirPermiso();
    if (mounted) {
      setState(() {
        _ubicacion = ok;
        _ubicacionNegada = !ok;
      });
    }
  }

  Future<void> _entrar() async {
    if (_guardando) return;
    setState(() => _guardando = true);
    final sesion = context.read<Sesion>();
    final navegador = Navigator.of(context);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_clave, true);
    if (widget.nueva) {
      await navegador.push(
        rutaRegistro<void>(ListoPagina(perfil: widget.perfil)),
      );
      if (mounted) setState(() => _guardando = false);
    } else {
      await sesion.guardar(widget.perfil);
    }
  }

  @override
  Widget build(BuildContext context) {
    final listos = _avisos == true && _ubicacion == true;
    return PantallaRegistro(
      contenido: [
        const Row(children: [BotonVolver()]),
        const SizedBox(height: 28),
        Aparecer(child: Text('Dos permisos', style: Tipografia.tituloPantalla)),
        const SizedBox(height: 8),
        Aparecer(
          indice: 1,
          child: Text(
            'Para avisarte a tiempo y ubicar tus reportes. Puedes cambiarlos '
            'cuando quieras en los ajustes del teléfono.',
            style: Tipografia.leyenda,
          ),
        ),
        const SizedBox(height: 28),
        Aparecer(
          indice: 2,
          child: Container(
            decoration: BoxDecoration(
              color: Colores.fondoSutil,
              borderRadius: BorderRadius.circular(Medidas.radioTarjeta),
            ),
            child: Column(
              children: [
                _Permiso(
                  icono: LucideIcons.bellRing,
                  titulo: 'Notificaciones',
                  detalle:
                      'Cortes de agua, el camión de basura y alertas de '
                      'Protección Civil de tu colonia.',
                  concedido: _avisos,
                  negado: _avisosNegados,
                  alPedir: _pedirAvisos,
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 69),
                  child: Divider(height: 1, color: Colores.borde),
                ),
                _Permiso(
                  icono: LucideIcons.mapPin,
                  titulo: 'Ubicación',
                  detalle:
                      'Solo mientras usas la app, para marcar dónde está el '
                      'bache o la fuga que reportas.',
                  concedido: _ubicacion,
                  negado: _ubicacionNegada,
                  alPedir: _pedirUbicacion,
                ),
              ],
            ),
          ),
        ),
      ],
      acciones: [
        BotonPrimario(
          texto: listos ? 'Entrar' : 'Continuar',
          cargando: _guardando,
          alPresionar: _entrar,
        ),
        if (!listos) ...[
          const SizedBox(height: 8),
          BotonTexto(texto: 'Ahora no', alPresionar: _entrar),
        ],
      ],
    );
  }
}

/// Una fila con interruptor. Prenderlo muestra el aviso del sistema; si el
/// vecino dice que no, se apaga solo y explica dónde activarlo. Un permiso
/// ya dado no se puede quitar desde aquí (eso vive en Ajustes).
class _Permiso extends StatelessWidget {
  const _Permiso({
    required this.icono,
    required this.titulo,
    required this.detalle,
    required this.concedido,
    required this.negado,
    required this.alPedir,
  });

  final IconData icono;
  final String titulo;
  final String detalle;

  /// null mientras se revisa.
  final bool? concedido;
  final bool negado;
  final VoidCallback alPedir;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final listo = concedido == true;
    return InkWell(
      onTap: concedido == false && !negado ? alPedir : null,
      borderRadius: BorderRadius.circular(Medidas.radioTarjeta),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CuadroIcono(
              icono: icono,
              fondo: listo ? primary : Colores.fondoTarjeta,
              color: listo ? Colores.textoInverso : null,
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(titulo, style: Tipografia.subtitulo),
                  const SizedBox(height: 3),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: Text(
                      negado
                          ? 'Desactivado. Puedes activarlo en Ajustes del '
                                'teléfono.'
                          : detalle,
                      key: ValueKey(negado),
                      style: Tipografia.micro.copyWith(
                        color: negado ? Colores.textoPrimario : null,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Semantics(
              label: titulo,
              child: Switch.adaptive(
                value: listo,
                activeTrackColor: primary,
                // Ya dado se queda prendido (y con color): quitarlo es en Ajustes
                onChanged: concedido == null || negado
                    ? null
                    : (_) => listo ? null : alPedir(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
