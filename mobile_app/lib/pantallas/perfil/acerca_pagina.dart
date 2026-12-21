import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../datos/modelos/municipio.dart';
import '../../datos/repositorio.dart';
import '../../nucleo/animacion/movimiento.dart';
import '../../nucleo/servicios/modo_presentacion.dart';
import '../../nucleo/tema/tema.dart';
import '../../nucleo/widgets/aviso_privacidad.dart';
import '../../nucleo/widgets/bento.dart';
import '../../nucleo/widgets/contacto.dart';
import 'perfil_pagina.dart';

/// Versión que se muestra en «Acerca de». Debe coincidir con `version:` de
/// pubspec.yaml (lo revisa test/arranque_test.dart).
const versionApp = '1.0.0';
const compilacionApp = 1;

/// ModoPresentacion si la app lo tiene (en pruebas puede no estar).
ModoPresentacion? leerPresentacion(BuildContext context, {bool oir = true}) {
  try {
    return Provider.of<ModoPresentacion>(context, listen: oir);
  } on ProviderNotFoundException {
    return null;
  }
}

/// Acerca de: versión, de quién son los datos, aviso de privacidad,
/// contacto del ayuntamiento y licencias.
class AcercaPagina extends StatefulWidget {
  const AcercaPagina({super.key});

  @override
  State<AcercaPagina> createState() => _AcercaPaginaState();
}

class _AcercaPaginaState extends State<AcercaPagina> {
  int _toques = 0;
  DateTime _ultimo = DateTime(0);

  /// Siete toques seguidos a la versión prenden o apagan el modo
  /// presentación (como las opciones de desarrollador de Android).
  void _tocarVersion() {
    final p = leerPresentacion(context, oir: false);
    if (p == null) return;
    final ahora = DateTime.now();
    _toques = ahora.difference(_ultimo).inMilliseconds < 700 ? _toques + 1 : 1;
    _ultimo = ahora;
    if (_toques < 7) {
      if (_toques >= 4) HapticFeedback.selectionClick();
      return;
    }
    _toques = 0;
    HapticFeedback.mediumImpact();
    // Al cambiar, la app se vuelve a armar con los otros datos
    p.cambiar(!p.activo);
  }

  @override
  Widget build(BuildContext context) {
    final presentacion = leerPresentacion(context);
    return StreamBuilder<Municipio?>(
      stream: context.read<Repositorio>().municipio(),
      builder: (context, s) {
        final m = s.data;
        final nombre = m?.nombre ?? '';
        return PantallaBento(
          titulo: 'Acerca de',
          hijos: escalonar([
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 26),
              child: Column(
                children: [
                  Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Image.asset('assets/imagenes/nodex-icono.png'),
                  ),
                  const SizedBox(height: 14),
                  Text('Nodex', style: Tipografia.titulo),
                  const SizedBox(height: 2),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _tocarVersion,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      child: Text(
                        'Versión $versionApp ($compilacionApp)'
                        '${presentacion?.activo ?? false ? ' · presentación' : ''}',
                        style: Tipografia.leyenda,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            GrupoAjustes([
              if (nombre.isNotEmpty)
                FilaAjuste(
                  LucideIcons.landmark,
                  'Municipio',
                  valor: [
                    nombre,
                    m?.estado ?? '',
                  ].where((t) => t.isNotEmpty).join(', '),
                  alTocar: m?.portal == null
                      ? () {}
                      : () => launchUrl(
                          Uri.parse(m!.portal!),
                          mode: LaunchMode.externalApplication,
                        ),
                ),
              if (m?.telefonoAtencion != null)
                FilaAjuste(
                  LucideIcons.phone,
                  'Atención ciudadana',
                  valor: m!.telefonoAtencion,
                  alTocar: () => llamar(m.telefonoAtencion!),
                ),
              FilaAjuste(
                LucideIcons.shieldCheck,
                'Aviso de privacidad',
                alTocar: () => mostrarAvisoPrivacidad(context),
              ),
              FilaAjuste(
                LucideIcons.scrollText,
                'Licencias de software',
                alTocar: () => showLicensePage(
                  context: context,
                  applicationName: 'Nodex',
                  applicationVersion: versionApp,
                ),
              ),
            ]),
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                nombre.isEmpty
                    ? 'Nodex es una plataforma para municipios.'
                    : 'Nodex es una plataforma para municipios. La información '
                          'de esta app la publica el Ayuntamiento de $nombre, '
                          'y los datos que compartes son suyos: no se venden '
                          'ni se usan para otro fin.',
                textAlign: TextAlign.center,
                style: Tipografia.micro,
              ),
            ),
          ]),
        );
      },
    );
  }
}
