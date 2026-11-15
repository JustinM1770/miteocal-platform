import 'dart:async';
import 'dart:math';

import 'package:latlong2/latlong.dart';

/// Camión de la basura SIMULADO para el demo y el video del hackathon.
///
/// Todavía no hay GPS en las unidades: el camión recorre la ruta en un ciclo
/// fijo que depende solo del reloj. Por eso Inicio, la pantalla de Basura y la
/// notificación dicen lo mismo en cualquier momento, sin servidor.
/// Cuando haya GPS real, [EstadoCamion] se llena con la posición de la unidad.
class SimuladorCamion {
  SimuladorCamion._();

  /// Lo que tarda el camión de la salida a la casa del vecino.
  static const ciclo = Duration(minutes: 20);
  static const _cuadrasTotales = 9;

  static const unidad = 'Unidad 04';
  static const chofer = 'Martín R.';

  static const _paradas = [
    'Salida · Patio municipal',
    'Morelos y Juárez',
    'Hidalgo y Allende',
    'Zaragoza y Reforma',
    'Mercado municipal',
    'Tu calle',
  ];

  /// Calle por la que va en cada tramo (una menos que las paradas).
  static const _calles = [
    'Morelos',
    'Hidalgo',
    'Zaragoza',
    'Reforma',
    'tu calle',
  ];

  /// Estado del camión en el instante [ahora].
  static EstadoCamion en(DateTime ahora) {
    final ms = ciclo.inMilliseconds;
    final enCiclo = ahora.millisecondsSinceEpoch % ms;
    final avance = enCiclo / ms;
    final salida = ahora.subtract(Duration(milliseconds: enCiclo));
    final restante = Duration(milliseconds: ms - enCiclo);
    final tramos = _paradas.length - 1;
    final tramo = min((avance * tramos).floor(), tramos - 1);
    return EstadoCamion(
      avance: avance,
      minutos: max(1, (restante.inSeconds / 60).ceil()),
      cuadras: max(0, ((1 - avance) * _cuadrasTotales).ceil() - 1),
      calle: _calles[tramo],
      llegada: salida.add(ciclo),
      // La caja se va llenando conforme avanza
      carga: (0.35 + 0.5 * avance).clamp(0, 0.95),
      paradas: [
        for (final (i, nombre) in _paradas.indexed)
          Parada(
            nombre: nombre,
            hora: salida.add(ciclo * (i / tramos)),
            pasada: i <= tramo && i < tramos,
            actual: i == tramo + 1,
          ),
      ],
    );
  }

  /// Se actualiza cada segundo, para que la pantalla se vea en vivo.
  static Stream<EstadoCamion> enVivo() async* {
    yield en(DateTime.now());
    yield* Stream.periodic(
      const Duration(seconds: 1),
      (_) => en(DateTime.now()),
    );
  }

  /// Recorrido de demo que termina en la casa del vecino (zig-zag por calles).
  static List<LatLng> rutaHacia(LatLng casa) => [
    LatLng(casa.latitude - 0.0062, casa.longitude - 0.0041),
    LatLng(casa.latitude - 0.0062, casa.longitude - 0.0012),
    LatLng(casa.latitude - 0.0031, casa.longitude - 0.0012),
    LatLng(casa.latitude - 0.0031, casa.longitude + 0.0021),
    LatLng(casa.latitude - 0.0004, casa.longitude + 0.0021),
    casa,
  ];
}

class EstadoCamion {
  const EstadoCamion({
    required this.avance,
    required this.minutos,
    required this.cuadras,
    required this.calle,
    required this.llegada,
    required this.carga,
    required this.paradas,
  });

  /// 0 = salió del patio, 1 = llegó a tu calle
  final double avance;
  final int minutos;
  final int cuadras;

  /// Calle por la que va ahora
  final String calle;
  final DateTime llegada;

  /// Qué tan llena va la caja (0–1)
  final double carga;
  final List<Parada> paradas;

  String get horaLlegada =>
      '${llegada.hour}:${llegada.minute.toString().padLeft(2, '0')}';
}

class Parada {
  const Parada({
    required this.nombre,
    required this.hora,
    required this.pasada,
    required this.actual,
  });

  final String nombre;
  final DateTime hora;
  final bool pasada;

  /// La siguiente a la que va el camión
  final bool actual;

  String get horaTexto =>
      '${hora.hour}:${hora.minute.toString().padLeft(2, '0')}';
}
