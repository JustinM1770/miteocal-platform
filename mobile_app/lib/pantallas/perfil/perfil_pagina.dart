import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../datos/modelos/colonia.dart';
import '../../datos/modelos/reporte.dart';
import '../../datos/repositorio.dart';
import '../../datos/sesion.dart';
import '../../navegacion/pestanas.dart';
import '../../nucleo/animacion/movimiento.dart';
import '../../nucleo/servicios/acceso.dart';
import '../../nucleo/servicios/favoritos.dart';
import '../../nucleo/servicios/notificaciones.dart';
import '../../nucleo/tema/modo_tema.dart';
import '../../nucleo/tema/tema.dart';
import '../../nucleo/widgets/bento.dart';
import '../../nucleo/widgets/hoja_confirmar.dart';
import '../elegir_colonia_pagina.dart';
import 'acerca_pagina.dart';
import 'avatar.dart';
import 'editar_datos_pagina.dart';
import 'favoritos_pagina.dart';
import 'mis_publicaciones_pagina.dart';
import 'mis_reportes_pagina.dart';
import 'preferencias_avisos_pagina.dart';

/// Mi perfil: los datos del vecino, sus reportes, cómo se ve la app y la
/// salida (cerrar sesión o eliminar la cuenta).
class PerfilPagina extends StatefulWidget {
  const PerfilPagina({super.key});

  @override
  State<PerfilPagina> createState() => _PerfilPaginaState();
}

class _PerfilPaginaState extends State<PerfilPagina> {
  late final Future<List<Colonia>> _colonias = context
      .read<Repositorio>()
      .colonias();

  late final Stream<List<Reporte>> _reportes = context
      .read<Repositorio>()
      .misReportes();

  void _abrir(Widget pagina) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => pagina));

  /// Regresa a la raíz y olvida al vecino; la app muestra la bienvenida.
  Future<void> _salir({bool olvidarCuenta = false}) async {
    final sesion = context.read<Sesion>();
    final pestanas = context.read<Pestanas>();
    Navigator.of(context).popUntil((r) => r.isFirst);
    pestanas.ir(Pestanas.inicio);
    // Primero la sesión: nada de las notificaciones debe poder frenarla
    await sesion.cerrar(olvidarCuenta: olvidarCuenta);
    Favoritos.instancia.olvidar();
    await Notificaciones.instancia.olvidar();
  }

  Future<void> _cerrarSesion() async {
    final repo = context.read<Repositorio>();
    final ok = await confirmar(
      context,
      titulo: '¿Cerrar sesión?',
      texto: accesoPorSms
          ? 'Vuelve a entrar con tu teléfono y tus reportes seguirán aquí.'
          : 'El municipio conserva tus reportes, pero ya no podrás verlos '
                'desde la app.',
      accion: 'Cerrar sesión',
      alConfirmar: () async {
        try {
          await repo.cerrarSesion();
          return null;
        } catch (_) {
          return 'No se pudo cerrar la sesión. Intenta de nuevo.';
        }
      },
    );
    if (ok && mounted) await _salir();
  }

  Future<void> _eliminar() async {
    final repo = context.read<Repositorio>();
    final ok = await confirmar(
      context,
      titulo: '¿Eliminar tu cuenta?',
      texto:
          'Borramos tu nombre, teléfono y dirección, también de los reportes '
          'que enviaste. Tus anuncios se retiran, y tus pases, favoritos y '
          'preferencias se pierden.\n\n'
          'Los reportes se quedan sin tu nombre, con su foto y descripción, '
          'para que el municipio los termine. No se puede deshacer.',
      accion: 'Eliminar mi cuenta',
      peligro: true,
      alConfirmar: () async {
        try {
          await repo.borrarMisDatos();
          return null;
        } catch (e) {
          debugPrint('No se pudo eliminar la cuenta: $e');
          return 'No pudimos borrar tus datos. Revisa tu conexión e intenta '
              'de nuevo.';
        }
      },
    );
    if (ok && mounted) await _salir(olvidarCuenta: true);
  }

  @override
  Widget build(BuildContext context) {
    final perfil = context.watch<Sesion>().perfil;
    final modo = context.watch<ModoTema>();
    final presentacion = leerPresentacion(context);
    if (perfil == null) return const SizedBox.shrink();

    return PantallaBento(
      titulo: 'Mi perfil',
      hijos: escalonar([
        Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 24),
          child: Column(
            children: [
              Avatar(perfil.iniciales, tam: 88),
              const SizedBox(height: 14),
              Text(
                perfil.nombre,
                style: Tipografia.titulo,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 2),
              Text('+52 ${perfil.telefonoBonito}', style: Tipografia.leyenda),
            ],
          ),
        ),
        _TarjetaReportes(
          _reportes,
          alTocar: () => _abrir(const MisReportesPagina()),
        ),
        const SizedBox(height: 10),
        GrupoAjustes([
          FilaAjuste(
            LucideIcons.user,
            'Mis datos',
            alTocar: () => _abrir(const EditarDatosPagina()),
          ),
          FutureBuilder<List<Colonia>>(
            future: _colonias,
            builder: (context, s) => FilaAjuste(
              LucideIcons.mapPin,
              'Mi colonia',
              valor: (s.data ?? const <Colonia>[])
                  .where((c) => c.id == perfil.coloniaId)
                  .firstOrNull
                  ?.nombre,
              alTocar: () => _abrir(const ElegirColoniaPagina()),
            ),
          ),
          FilaAjuste(
            LucideIcons.heart,
            'Mis favoritos',
            alTocar: () => _abrir(const FavoritosPagina()),
          ),
          FilaAjuste(
            LucideIcons.megaphone,
            'Mis publicaciones',
            alTocar: () => _abrir(const MisPublicacionesPagina()),
          ),
          FilaAjuste(
            LucideIcons.bell,
            'Notificaciones',
            alTocar: () => _abrir(const PreferenciasAvisosPagina()),
          ),
          Builder(
            builder: (fila) => FilaAjuste(
              Colores.oscuro ? LucideIcons.moon : LucideIcons.sun,
              'Apariencia',
              valor: modo.apariencia.etiqueta,
              alTocar: () => elegirApariencia(fila),
            ),
          ),
          FilaAjuste(
            LucideIcons.info,
            'Acerca de Nodex',
            valor: 'Privacidad y versión',
            alTocar: () => _abrir(const AcercaPagina()),
          ),
        ]),
        if (presentacion != null && presentacion.activo) ...[
          const SizedBox(height: 12),
          GrupoAjustes([
            FilaAjuste(
              LucideIcons.presentation,
              'Modo presentación',
              valor: 'Apagar',
              alTocar: () => presentacion.cambiar(false),
            ),
          ]),
        ],
        const SizedBox(height: 18),
        _Salida('Cerrar sesión', Colores.textoPrimario, _cerrarSesion),
        _Salida('Eliminar mi cuenta', Colores.peligro, _eliminar),
      ]),
    );
  }
}

/// Lo que más importa del perfil: en qué van sus reportes.
class _TarjetaReportes extends StatelessWidget {
  const _TarjetaReportes(this.reportes, {required this.alTocar});
  final Stream<List<Reporte>> reportes;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) => Bento(
    alTocar: alTocar,
    child: StreamBuilder<List<Reporte>>(
      stream: reportes,
      builder: (context, s) {
        final lista = s.data;
        final abiertos = (lista ?? const <Reporte>[])
            .where((r) => r.avance != EstadoReporte.resuelto)
            .toList();
        final ultimo = abiertos.firstOrNull;
        final titulo = s.hasError
            ? 'Ver mis reportes'
            : lista == null
            ? ' '
            : lista.isEmpty
            ? 'Aún no tienes'
            : abiertos.isEmpty
            ? 'Todo resuelto'
            : '${abiertos.length} en curso';
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(child: Kicker('Mis reportes')),
                Icon(
                  LucideIcons.chevronRight,
                  size: 17,
                  color: Colores.textoSecundario,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              titulo,
              style: Tipografia.titulo.copyWith(
                fontSize: 22,
                letterSpacing: -0.6,
              ),
            ),
            if (ultimo != null) ...[
              const SizedBox(height: 4),
              Text(
                [
                  ultimo.tipo.etiqueta,
                  ultimo.respuesta ?? ultimo.avance.etiqueta,
                ].join(' · '),
                style: Tipografia.leyenda,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 14),
              BarraAvance(ultimo.avance),
            ],
          ],
        );
      },
    ),
  );
}

/// Salidas de la cuenta: a la vista, pero sin competir con lo demás.
class _Salida extends StatelessWidget {
  const _Salida(this.texto, this.color, this.alTocar);
  final String texto;
  final Color color;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Presionable(
      alTocar: alTocar,
      child: Container(
        color: Colors.transparent,
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Text(
          texto,
          textAlign: TextAlign.center,
          style: Tipografia.subtitulo.copyWith(color: color),
        ),
      ),
    ),
  );
}

class GrupoAjustes extends StatelessWidget {
  const GrupoAjustes(this.filas, {super.key});
  final List<Widget> filas;

  @override
  Widget build(BuildContext context) => Bento(
    relleno: const EdgeInsets.symmetric(vertical: 6),
    child: Column(children: filas),
  );
}

class FilaAjuste extends StatelessWidget {
  const FilaAjuste(
    this.icono,
    this.titulo, {
    super.key,
    required this.alTocar,
    this.valor,
  });

  final IconData icono;
  final String titulo;
  final String? valor;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final texto = Text(titulo, style: Tipografia.cuerpo);
    return Semantics(
      button: true,
      child: Presionable(
        alTocar: alTocar,
        radio: 20,
        child: Container(
          // Sin color el toque solo contaría sobre el texto
          color: Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              Burbuja(icono),
              const SizedBox(width: 12),
              if (valor == null)
                Expanded(child: texto)
              else ...[
                texto,
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    valor!,
                    style: Tipografia.leyenda,
                    textAlign: TextAlign.end,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
              const SizedBox(width: 6),
              Icon(
                LucideIcons.chevronRight,
                size: 17,
                color: Colores.textoSecundario,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
