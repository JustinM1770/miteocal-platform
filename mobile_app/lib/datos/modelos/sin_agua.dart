/// Un «No tengo agua» del vecino (municipios/{id}/sinAgua/{id}).
class AvisoSinAgua {
  const AvisoSinAgua({
    required this.id,
    required this.coloniaId,
    required this.creadoEn,
  });

  final String id;
  final String coloniaId;
  final DateTime creadoEn;

  /// Pasado este tiempo la tarjeta vuelve a preguntar.
  static const vigencia = Duration(hours: 6);

  bool vigenteEn(DateTime ahora) => ahora.difference(creadoEn) < vigencia;

  Map<String, Object> aMapa() => {
    'id': id,
    'colonia': coloniaId,
    'ms': creadoEn.millisecondsSinceEpoch,
  };

  static AvisoSinAgua? desdeMapa(Map<String, dynamic>? m) {
    if (m == null || m['id'] is! String || m['ms'] is! int) return null;
    return AvisoSinAgua(
      id: m['id'] as String,
      coloniaId: '${m['colonia'] ?? ''}',
      creadoEn: DateTime.fromMillisecondsSinceEpoch(m['ms'] as int),
    );
  }
}

/// Ya avisó hace menos de 30 minutos (lo frenan también las reglas).
class AvisoSinAguaReciente implements Exception {
  const AvisoSinAguaReciente();
}
