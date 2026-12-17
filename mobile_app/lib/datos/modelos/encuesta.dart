import 'package:cloud_firestore/cloud_firestore.dart';

/// Consulta del municipio (municipios/{id}/encuestas). El vecino vota una
/// vez; los resultados los ve el personal en el panel.
class Encuesta {
  const Encuesta({
    required this.id,
    required this.pregunta,
    required this.opciones,
    this.colonia,
    this.cierraEn,
  });

  final String id;
  final String pregunta;
  final List<String> opciones;

  /// null = todo el municipio
  final String? colonia;
  final DateTime? cierraEn;

  bool abiertaEn(DateTime ahora) =>
      cierraEn == null || cierraEn!.isAfter(ahora);
  bool esPara(String? coloniaVecino) =>
      colonia == null || coloniaVecino == null || colonia == coloniaVecino;

  static Encuesta? desdeMapa(String id, Map<String, dynamic> m) {
    final opciones = [
      for (final o in (m['opciones'] as List?) ?? const [])
        if (o is String && o.trim().isNotEmpty) o.trim(),
    ];
    final pregunta = (m['pregunta'] as String?)?.trim() ?? '';
    if (m['activa'] != true || opciones.length < 2 || pregunta.isEmpty) {
      return null;
    }
    final c = m['cierraEn'];
    return Encuesta(
      id: id,
      pregunta: pregunta,
      opciones: opciones,
      colonia: m['colonia'] as String?,
      cierraEn: c is Timestamp ? c.toDate() : null,
    );
  }
}
