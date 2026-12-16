import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../datos/sesion.dart';
import '../../nucleo/animacion/movimiento.dart';
import '../../nucleo/servicios/acceso.dart';
import '../../nucleo/servicios/hapticos.dart';
import '../../nucleo/tema/tema.dart';
import '../../nucleo/widgets/bento.dart';
import '../../nucleo/widgets/campos.dart';

/// Nombre, teléfono y dirección. Aplican a los reportes que se envíen de
/// aquí en adelante.
class EditarDatosPagina extends StatefulWidget {
  const EditarDatosPagina({super.key});

  @override
  State<EditarDatosPagina> createState() => _EditarDatosPaginaState();
}

class _EditarDatosPaginaState extends State<EditarDatosPagina> {
  late final _perfil = context.read<Sesion>().perfil!;
  late final _nombre = TextEditingController(text: _perfil.nombre);
  late final _telefono = TextEditingController(text: _perfil.telefonoBonito);
  late final _direccion = TextEditingController(text: _perfil.direccion);
  bool _guardando = false;

  @override
  void dispose() {
    _nombre.dispose();
    _telefono.dispose();
    _direccion.dispose();
    super.dispose();
  }

  String get _digitos => _telefono.text.replaceAll(RegExp(r'\D'), '');

  bool get _cambio =>
      _nombre.text.trim() != _perfil.nombre ||
      _digitos != _perfil.telefono ||
      _direccion.text.trim() != _perfil.direccion;

  bool get _valido => _nombre.text.trim().length >= 3 && _digitos.length == 10;

  Future<void> _guardar() async {
    setState(() => _guardando = true);
    final sesion = context.read<Sesion>();
    await sesion.guardar(
      // El de la sesión, no el de al abrir: pudo cambiar la colonia
      (sesion.perfil ?? _perfil).copiarCon(
        nombre: _nombre.text.trim(),
        telefono: _digitos,
        direccion: _direccion.text.trim(),
      ),
    );
    Hapticos.exito();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    void refrescar(String _) => setState(() {});
    return PantallaBento(
      titulo: 'Mis datos',
      hijos: escalonar([
        Bento(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CampoFormulario(
                etiqueta: 'Nombre completo',
                child: Entrada(
                  controlador: _nombre,
                  pista: 'Tu nombre',
                  capitalizacion: TextCapitalization.words,
                  accion: TextInputAction.next,
                  autocompletar: const [AutofillHints.name],
                  alCambiar: refrescar,
                ),
              ),
              const SizedBox(height: 18),
              if (accesoPorSms) ...[
                Text('TELÉFONO', style: Tipografia.etiqueta),
                const SizedBox(height: 7),
                Text('+52 ${_perfil.telefonoBonito}', style: Tipografia.cuerpo),
                const SizedBox(height: 2),
                Text(
                  'Es el que verificaste. Para cambiarlo, entra con el nuevo.',
                  style: Tipografia.micro,
                ),
              ] else
                CampoFormulario(
                  etiqueta: 'Teléfono',
                  child: Entrada(
                    controlador: _telefono,
                    pista: '346 123 4567',
                    prefijo: '+52',
                    teclado: TextInputType.phone,
                    formatos: [
                      FilteringTextInputFormatter.allow(RegExp(r'[\d ]')),
                      LengthLimitingTextInputFormatter(12),
                    ],
                    autocompletar: const [
                      AutofillHints.telephoneNumberNational,
                    ],
                    alCambiar: refrescar,
                  ),
                ),
              const SizedBox(height: 18),
              CampoFormulario(
                etiqueta: 'Dirección (opcional)',
                child: Entrada(
                  controlador: _direccion,
                  pista: 'Calle y número',
                  icono: LucideIcons.mapPin,
                  capitalizacion: TextCapitalization.sentences,
                  accion: TextInputAction.done,
                  autocompletar: const [AutofillHints.streetAddressLine1],
                  alCambiar: refrescar,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // El botón aparece cuando hay algo que guardar
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: _cambio
              ? BotonPildora(
                  'Guardar cambios',
                  alTocar: _valido && !_guardando ? _guardar : null,
                )
              : const SizedBox(width: double.infinity),
        ),
      ]),
    );
  }
}
