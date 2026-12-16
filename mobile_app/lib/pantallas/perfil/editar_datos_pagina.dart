import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../datos/modelos/perfil.dart';
import '../../datos/sesion.dart';
import '../../nucleo/animacion/movimiento.dart';
import '../../nucleo/servicios/acceso.dart';
import '../../nucleo/servicios/hapticos.dart';
import '../../nucleo/tema/tema.dart';
import '../../nucleo/widgets/bento.dart';
import '../../nucleo/widgets/hoja_editar.dart';

/// Nombre, teléfono y dirección: se leen como texto y cada uno se cambia
/// por separado. Aplican a los reportes que se envíen de aquí en adelante.
class EditarDatosPagina extends StatelessWidget {
  const EditarDatosPagina({super.key});

  static String _digitos(String t) => t.replaceAll(RegExp(r'\D'), '');

  Future<void> _guardar(
    BuildContext context,
    Future<String?> edicion,
    Perfil Function(Perfil, String) aplicar,
  ) async {
    final sesion = context.read<Sesion>();
    final nuevo = await edicion;
    final perfil = sesion.perfil;
    if (nuevo == null || perfil == null) return;
    await sesion.guardar(aplicar(perfil, nuevo));
    Hapticos.exito();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<Sesion>().perfil;
    if (p == null) return const SizedBox.shrink();
    return PantallaBento(
      titulo: 'Mis datos',
      hijos: escalonar([
        Bento(
          relleno: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: [
              _Dato(
                'Nombre',
                p.nombre,
                alTocar: () => _guardar(
                  context,
                  editarDato(
                    context,
                    titulo: 'Tu nombre',
                    valor: p.nombre,
                    valido: (t) => t.length >= 3,
                    capitalizacion: TextCapitalization.words,
                    autocompletar: const [AutofillHints.name],
                  ),
                  (p, v) => p.copiarCon(nombre: v),
                ),
              ),
              _Dato(
                'Teléfono',
                '+52 ${p.telefonoBonito}',
                // El verificado por SMS solo cambia entrando con otro
                alTocar: accesoPorSms
                    ? null
                    : () => _guardar(
                        context,
                        editarDato(
                          context,
                          titulo: 'Tu teléfono',
                          valor: p.telefonoBonito,
                          valido: (t) => _digitos(t).length == 10,
                          prefijo: '+52',
                          teclado: TextInputType.phone,
                          formatos: [
                            FilteringTextInputFormatter.allow(RegExp(r'[\d ]')),
                            LengthLimitingTextInputFormatter(12),
                          ],
                          autocompletar: const [
                            AutofillHints.telephoneNumberNational,
                          ],
                        ),
                        (p, v) => p.copiarCon(telefono: _digitos(v)),
                      ),
              ),
              _Dato(
                'Dirección',
                p.direccion.isEmpty ? 'Agregar' : p.direccion,
                vacio: p.direccion.isEmpty,
                alTocar: () => _guardar(
                  context,
                  editarDato(
                    context,
                    titulo: 'Tu dirección',
                    nota: 'Es opcional. Puedes dejarla vacía.',
                    valor: p.direccion,
                    valido: (_) => true,
                    pista: 'Calle y número',
                    capitalizacion: TextCapitalization.sentences,
                    autocompletar: const [AutofillHints.streetAddressLine1],
                  ),
                  (p, v) => p.copiarCon(direccion: v),
                ),
              ),
            ],
          ),
        ),
      ]),
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato(
    this.etiqueta,
    this.valor, {
    required this.alTocar,
    this.vacio = false,
  });

  final String etiqueta;
  final String valor;
  final bool vacio;
  final VoidCallback? alTocar;

  @override
  Widget build(BuildContext context) => Semantics(
    button: alTocar != null,
    child: Presionable(
      alTocar: alTocar,
      radio: 20,
      child: Container(
        color: Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(etiqueta, style: Tipografia.micro),
                  const SizedBox(height: 2),
                  Text(
                    valor,
                    style: Tipografia.cuerpo.copyWith(
                      color: vacio
                          ? Theme.of(context).colorScheme.primary
                          : null,
                    ),
                  ),
                ],
              ),
            ),
            if (alTocar != null)
              Icon(
                LucideIcons.pencil,
                size: 16,
                color: Colores.textoSecundario,
              ),
          ],
        ),
      ),
    ),
  );
}
