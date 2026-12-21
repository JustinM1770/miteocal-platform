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

const _clave = 'permisos_vistos';

/// Último paso del registro (y de «Ya tengo cuenta»): si en este teléfono
/// todavía no se explicaron los permisos, pasa por [PermisosPagina]; si no,
/// entra directo.
Future<void> terminarRegistro(BuildContext context, Perfil perfil) async {
  final sesion = context.read<Sesion>();
  final navegador = Navigator.of(context);
  final prefs = await SharedPreferences.getInstance();
  if (prefs.getBool(_clave) == true) {
    await sesion.guardar(perfil);
    return;
  }
  await navegador.push(
    MaterialPageRoute<void>(builder: (_) => PermisosPagina(perfil: perfil)),
  );
}

/// Explica para qué sirve cada permiso antes de que el sistema pregunte.
/// Así el «Permitir» del sistema llega cuando el vecino ya sabe por qué.
class PermisosPagina extends StatefulWidget {
  const PermisosPagina({super.key, required this.perfil});

  final Perfil perfil;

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
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_clave, true);
    await sesion.guardar(widget.perfil);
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
          child: _Permiso(
            icono: LucideIcons.bellRing,
            titulo: 'Notificaciones',
            detalle:
                'Cortes de agua, el camión de basura y alertas de '
                'Protección Civil de tu colonia.',
            concedido: _avisos,
            negado: _avisosNegados,
            alPedir: _pedirAvisos,
          ),
        ),
        const SizedBox(height: 12),
        Aparecer(
          indice: 3,
          child: _Permiso(
            icono: LucideIcons.mapPin,
            titulo: 'Ubicación',
            detalle:
                'Solo mientras usas la app, para marcar dónde está el bache '
                'o la fuga que reportas.',
            concedido: _ubicacion,
            negado: _ubicacionNegada,
            alPedir: _pedirUbicacion,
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
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colores.fondoSutil,
        borderRadius: BorderRadius.circular(Medidas.radioTarjeta),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CuadroIcono(icono: icono, fondo: Colores.fondoTarjeta),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo, style: Tipografia.subtitulo),
                const SizedBox(height: 3),
                Text(detalle, style: Tipografia.micro),
                const SizedBox(height: 12),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  switchInCurve: curvaResorte,
                  transitionBuilder: (hijo, a) => FadeTransition(
                    opacity: a,
                    child: ScaleTransition(scale: a, child: hijo),
                  ),
                  child: concedido == null
                      ? const SizedBox(height: 32, key: ValueKey('espera'))
                      : negado
                      ? Text(
                          'Desactivado. Puedes activarlo en Ajustes.',
                          key: const ValueKey('negado'),
                          style: Tipografia.micro.copyWith(
                            color: Colores.textoPrimario,
                          ),
                        )
                      : listo
                      ? Row(
                          key: const ValueKey('listo'),
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              LucideIcons.circleCheck,
                              size: 17,
                              color: Colores.exito,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Permitido',
                              style: Tipografia.subtitulo.copyWith(
                                color: Colores.exito,
                              ),
                            ),
                          ],
                        )
                      : Material(
                          key: const ValueKey('pedir'),
                          color: primary,
                          borderRadius: BorderRadius.circular(99),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(99),
                            onTap: alPedir,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 7,
                              ),
                              child: Text(
                                'Permitir',
                                style: Tipografia.subtitulo.copyWith(
                                  color: Colores.textoInverso,
                                ),
                              ),
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
