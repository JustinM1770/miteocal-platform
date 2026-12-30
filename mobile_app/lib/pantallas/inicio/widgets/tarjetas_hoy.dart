import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../datos/simulador_camion.dart';
import '../../../nucleo/tema/tema.dart';
import '../../../nucleo/widgets/bento.dart';

/// El camión pasa hoy: cuánto le falta y por dónde va, en vivo (simulado).
class TarjetaCamion extends StatelessWidget {
  const TarjetaCamion({super.key, required this.estado, required this.alTocar});

  final Stream<EstadoCamion> estado;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) => Bento(
    alTocar: alTocar,
    child: StreamBuilder<EstadoCamion>(
      stream: estado,
      builder: (context, s) {
        final e = s.data ?? SimuladorCamion.en(DateTime.now());
        return Column(
          children: [
            _Cabeza(
              icono: LucideIcons.truck,
              tinte: Colores.marcaVerde,
              kicker: 'Basura · en vivo',
              titulo: e.cuadras <= 0
                  ? 'En tu calle'
                  : e.cuadras == 1
                  ? 'A 1 cuadra'
                  : 'A ${e.cuadras} cuadras',
              dato: '~${e.horaLlegada}',
            ),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, c) => Container(
                height: 5,
                alignment: Alignment.centerLeft,
                decoration: BoxDecoration(
                  color: Colores.fondoSutil,
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Container(
                  width: c.maxWidth * e.avance.clamp(0.02, 1.0),
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colores.marcaVerde,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

/// Hay un corte de agua programado.
class TarjetaCorte extends StatelessWidget {
  const TarjetaCorte({
    super.key,
    required this.dia,
    required this.horario,
    required this.motivo,
    required this.alTocar,
  });

  final String dia;
  final String horario;
  final String motivo;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) => Bento(
    alTocar: alTocar,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Cabeza(
          icono: LucideIcons.calendar,
          tinte: Colores.marcaAzul,
          kicker: 'Corte de agua',
          titulo: dia,
        ),
        const SizedBox(height: 12),
        Text(
          [horario, motivo].where((x) => x.isNotEmpty).join(' · '),
          style: Tipografia.leyenda,
        ),
      ],
    ),
  );
}

class _Cabeza extends StatelessWidget {
  const _Cabeza({
    required this.icono,
    required this.tinte,
    required this.kicker,
    required this.titulo,
    this.dato,
  });

  final IconData icono;
  final Color tinte;
  final String kicker;
  final String titulo;
  final String? dato;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Burbuja.tinte(icono, tinte, tam: 44),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Kicker(kicker),
            const SizedBox(height: 2),
            Text(
              titulo,
              style: Tipografia.titulo.copyWith(
                fontSize: 22,
                letterSpacing: -0.6,
              ),
            ),
          ],
        ),
      ),
      if (dato != null) ...[
        const SizedBox(width: 10),
        Text(dato!, style: Tipografia.cuerpo),
      ],
    ],
  );
}

/// Un servicio sin nada que avisar: una tarjeta chica, sin robar atención.
class Tranquilo {
  const Tranquilo(
    this.icono,
    this.nombre,
    this.estado,
    this.alTocar, {
    this.color,
  });
  final IconData icono;
  final String nombre;
  final String estado;
  final VoidCallback alTocar;

  /// Color del módulo (el mismo de «Tu municipio»).
  final Color? color;
}

/// Mosaico de dos columnas con el mismo lenguaje que las tarjetas de
/// módulo: ícono con su color, nombre y estado.
class SinNovedad extends StatelessWidget {
  const SinNovedad(this.servicios, {super.key});
  final List<Tranquilo> servicios;

  static const _separacion = 10.0;

  @override
  Widget build(BuildContext context) {
    final filas = <Widget>[];
    for (var i = 0; i < servicios.length; i += 2) {
      if (i > 0) filas.add(const SizedBox(height: _separacion));
      filas.add(
        SizedBox(
          height: 104,
          child: Row(
            children: [
              Expanded(child: _TarjetaTranquila(servicios[i])),
              const SizedBox(width: _separacion),
              Expanded(
                child: i + 1 < servicios.length
                    ? _TarjetaTranquila(servicios[i + 1])
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      );
    }
    return Column(children: filas);
  }
}

class _TarjetaTranquila extends StatelessWidget {
  const _TarjetaTranquila(this.s);
  final Tranquilo s;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${s.nombre}: ${s.estado}',
      child: Material(
        color: Colores.fondoTarjeta,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Medidas.radioTarjeta),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(Medidas.radioTarjeta),
          onTap: s.alTocar,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                s.color == null
                    ? Burbuja(s.icono, tam: 34, color: Colores.textoSecundario)
                    : Burbuja.tinte(s.icono, s.color!, tam: 34),
                const Spacer(),
                Text(
                  s.nombre,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Tipografia.cuerpo.copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  s.estado,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Tipografia.micro,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
