import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

import '../../datos/modelos/agua.dart';
import '../../datos/modelos/aviso.dart';
import '../../datos/modelos/colonia.dart';
import '../../datos/repositorio.dart';

/// Widgets de la pantalla de inicio del teléfono: «Hoy en mi colonia»,
/// «Basura» y «Protección Civil».
///
/// - Android: la app les pasa un resumen (JSON) y los redibuja.
/// - iPhone: el widget consulta Firebase por su cuenta (la cuenta gratuita
///   de Apple no permite compartir datos entre la app y el widget); aquí
///   solo se le pide que se actualice cuando la app ve algo nuevo.
class WidgetsInicio {
  WidgetsInicio._();
  static final instancia = WidgetsInicio._();

  static const clave = 'resumen';
  static const _android = [
    'mx.miteocal.app.widgets.HoyWidget',
    'mx.miteocal.app.widgets.BasuraWidget',
    'mx.miteocal.app.widgets.AlertaWidget',
  ];
  static const _ios = ['NodexHoy', 'NodexBasura', 'NodexAlerta'];

  StreamSubscription<List<Aviso>>? _sub;
  String? _ultimo;

  bool get _disponible => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  /// Escucha los avisos de la colonia y mantiene los widgets al día. El agua
  /// y la basura se vuelven a consultar como máximo cada 15 minutos.
  Future<void> escuchar(
    Repositorio repo,
    Stream<List<Aviso>> avisos,
    Colonia? colonia,
  ) async {
    await _sub?.cancel();
    if (!_disponible) return;
    var nombre = '';
    EstadoAgua? agua;
    List<int> dias = diasDeTexto(colonia?.basura ?? '');
    DateTime? consultado;

    Future<void> refrescarServicios() async {
      if (consultado != null &&
          DateTime.now().difference(consultado!) <
              const Duration(minutes: 15)) {
        return;
      }
      consultado = DateTime.now();
      try {
        nombre = (await repo.municipio().first.timeout(_espera))?.nombre ?? '';
        agua = await repo.aguaDeHoy(colonia: colonia).first.timeout(_espera);
        if (colonia != null) {
          final ruta = await repo.rutaBasura(colonia.id).timeout(_espera);
          if (ruta != null && ruta.dias.isNotEmpty) dias = ruta.dias;
        }
      } catch (e) {
        debugPrint('Widgets: $e');
      }
    }

    _sub = avisos.listen((lista) async {
      await refrescarServicios();
      final ahora = DateTime.now();
      final alertas = [
        for (final a in lista)
          if (a.esAlerta &&
              a.vigenteEn(ahora) &&
              a.esPara(colonia?.nombre, pozoVecino: colonia?.pozo))
            a,
      ]..sort((a, b) => _peso(a).compareTo(_peso(b)));
      await publicar(
        resumen(
          municipio: nombre,
          colonia: colonia,
          agua: agua,
          dias: dias,
          alerta: alertas.firstOrNull,
          ahora: ahora,
        ),
      );
    }, onError: (Object e) => debugPrint('Widgets: $e'));
  }

  Future<void> detener() async => _sub?.cancel();

  static const _espera = Duration(seconds: 12);

  static int _peso(Aviso a) => switch (a.nivel) {
    'Emergencia' => 0,
    'Alerta' => 1,
    _ => 2,
  };

  /// Lo que dibujan los widgets de Android. El de iPhone arma lo mismo.
  static Map<String, dynamic> resumen({
    required String municipio,
    required Colonia? colonia,
    required EstadoAgua? agua,
    required List<int> dias,
    required Aviso? alerta,
    required DateTime ahora,
  }) => {
    'municipio': municipio,
    'colonia': colonia?.nombre ?? '',
    'actualizado': ahora.toIso8601String(),
    'alerta': alerta == null
        ? null
        : {
            'nivel': alerta.nivel ?? 'Alerta',
            'riesgo': alerta.riesgo ?? '',
            'titulo': alerta.titulo,
            'texto': alerta.recomendacion ?? alerta.mensaje,
            'hasta': alerta.caducaEn?.toIso8601String(),
          },
    'agua': {
      'estado': agua == null
          ? ''
          : agua.sinDato
          ? 'sin-dato'
          : agua.activo
          ? 'activo'
          : 'sin-servicio',
      'horario': (agua?.horario.isNotEmpty ?? false)
          ? agua!.horario
          : colonia?.horarioAgua ?? '',
      'vuelve': agua?.horaEstimada,
    },
    'basura': {'dias': dias, 'hora': horaDeTexto(colonia?.basura ?? '')},
  };

  Future<void> publicar(Map<String, dynamic> datos) async {
    final json = jsonEncode(datos);
    // El campo «actualizado» cambia siempre: se compara sin él
    final firma = jsonEncode({...datos, 'actualizado': null});
    if (firma == _ultimo) return;
    _ultimo = firma;
    try {
      if (Platform.isAndroid) {
        await HomeWidget.saveWidgetData<String>(clave, json);
        for (final n in _android) {
          await HomeWidget.updateWidget(qualifiedAndroidName: n);
        }
      } else {
        for (final n in _ios) {
          await HomeWidget.updateWidget(iOSName: n);
        }
      }
    } catch (e) {
      debugPrint('Widgets: $e');
    }
  }
}

const _nombresDia = {
  'lunes': 1,
  'martes': 2,
  'miercoles': 3,
  'jueves': 4,
  'viernes': 5,
  'sabado': 6,
  'domingo': 7,
};

String _sinAcentos(String s) => s
    .toLowerCase()
    .replaceAll('á', 'a')
    .replaceAll('é', 'e')
    .replaceAll('í', 'i')
    .replaceAll('ó', 'o')
    .replaceAll('ú', 'u');

/// «Martes y viernes, 7:00 hrs» → [2, 5]; «Lunes a sábado» → [1..6];
/// «Diario» → [1..7].
List<int> diasDeTexto(String texto) {
  final t = _sinAcentos(texto);
  if (t.contains('diario') || t.contains('todos los dias')) {
    return [1, 2, 3, 4, 5, 6, 7];
  }
  final rango = RegExp(r'([a-z]+) a ([a-z]+)').firstMatch(t);
  if (rango != null) {
    final a = _nombresDia[rango[1]], b = _nombresDia[rango[2]];
    if (a != null && b != null && a <= b) {
      return [for (var d = a; d <= b; d++) d];
    }
  }
  return [
    for (final MapEntry(:key, :value) in _nombresDia.entries)
      if (RegExp('\\b$key\\b').hasMatch(t)) value,
  ]..sort();
}

/// Primera hora «H:MM» del texto, o ''.
String horaDeTexto(String texto) =>
    RegExp(r'\b(\d{1,2}:\d{2})').firstMatch(texto)?[1] ?? '';

/// «Hoy», «Mañana» o «El jueves» para la siguiente pasada; null sin días.
String? proximaPasada(List<int> dias, DateTime ahora) {
  if (dias.isEmpty) return null;
  const nombres = [
    'lunes',
    'martes',
    'miércoles',
    'jueves',
    'viernes',
    'sábado',
    'domingo',
  ];
  for (var i = 0; i < 7; i++) {
    final d = (ahora.weekday - 1 + i) % 7 + 1;
    if (dias.contains(d)) {
      return switch (i) {
        0 => 'Hoy',
        1 => 'Mañana',
        _ => 'El ${nombres[d - 1]}',
      };
    }
  }
  return null;
}
