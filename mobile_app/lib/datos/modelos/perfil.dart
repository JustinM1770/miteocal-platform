import '../../nucleo/servicios/paises.dart' as paises_;

/// Lo que el vecino captura al registrarse. Se guarda en el telefono y,
/// con Firebase, en usuarios/{uid} (sin `rol` ni `municipioId`: esos los
/// pone el servidor, ver firestore.rules).
class Perfil {
  const Perfil({
    required this.uid,
    required this.nombre,
    required this.telefono,
    required this.coloniaId,
    this.direccion = '',
    this.aceptoAvisoEn,
    this.vivoFuera = false,
  });

  final String uid;
  final String nombre;
  final String telefono;
  final String direccion;
  final String coloniaId;

  /// Cuándo aceptó el aviso de privacidad (null en registros anteriores).
  final DateTime? aceptoAvisoEn;

  /// Paisano: vive fuera del municipio y sigue la colonia de su familia.
  final bool vivoFuera;

  /// "AM" de "Ana Martínez López"
  String get iniciales => nombre
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .take(2)
      .map((p) => String.fromCharCode(p.runes.first).toUpperCase())
      .join();

  /// "346 123 4567"; de otro país con su lada: "+1 323 555 1234"
  String get telefonoBonito => telefono.startsWith('+')
      ? paises_.telefonoBonito(telefono)
      : telefono.length != 10
      ? telefono
      : '${telefono.substring(0, 3)} ${telefono.substring(3, 6)} ${telefono.substring(6)}';

  /// "Ana" de "Ana Martínez López"
  String get nombreCorto => nombre.trim().split(RegExp(r'\s+')).first;

  Perfil copiarCon({
    String? coloniaId,
    String? direccion,
    String? nombre,
    String? telefono,
  }) => Perfil(
    uid: uid,
    nombre: nombre ?? this.nombre,
    telefono: telefono ?? this.telefono,
    direccion: direccion ?? this.direccion,
    coloniaId: coloniaId ?? this.coloniaId,
    aceptoAvisoEn: aceptoAvisoEn,
    vivoFuera: vivoFuera,
  );

  Map<String, dynamic> aMapa() => {
    'uid': uid,
    'nombre': nombre,
    'telefono': telefono,
    'direccion': direccion,
    'colonia': coloniaId,
    if (aceptoAvisoEn != null)
      'aceptoAvisoEn': aceptoAvisoEn!.toIso8601String(),
    if (vivoFuera) 'vivoFuera': true,
  };

  factory Perfil.desdeMapa(Map<String, dynamic> m) => Perfil(
    uid: (m['uid'] as String?) ?? '',
    nombre: (m['nombre'] as String?) ?? '',
    telefono: (m['telefono'] as String?) ?? '',
    direccion: (m['direccion'] as String?) ?? '',
    coloniaId: (m['colonia'] as String?) ?? '',
    aceptoAvisoEn: DateTime.tryParse((m['aceptoAvisoEn'] as String?) ?? ''),
    vivoFuera: m['vivoFuera'] == true,
  );
}
