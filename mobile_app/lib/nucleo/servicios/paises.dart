/// Países para el celular del registro. México y Estados Unidos van primero:
/// buena parte de las familias tiene a alguien «del otro lado» que sigue lo
/// que pasa en su colonia.
///
/// Cómo se guarda el teléfono:
/// - México: los 10 dígitos, sin prefijo (como siempre; así las cuentas de
///   antes se siguen encontrando).
/// - Otro país: con su lada, «+13235551234».
class Pais {
  const Pais(
    this.iso,
    this.nombre,
    this.lada,
    this.bandera, {
    this.minimo = 10,
    this.maximo = 10,
  });

  final String iso;
  final String nombre;

  /// Sin «+»: «52», «1».
  final String lada;
  final String bandera;
  final int minimo;
  final int maximo;

  bool get esMexico => iso == 'MX';

  /// Grupos de 3-3-4 para los de 10 dígitos; de 3 en 3 para los demás.
  String formatear(String digitos) {
    final d = digitos.replaceAll(RegExp(r'\D'), '');
    if (maximo == 10) {
      if (d.length <= 3) return d;
      if (d.length <= 6) return '${d.substring(0, 3)} ${d.substring(3)}';
      return '${d.substring(0, 3)} ${d.substring(3, 6)} ${d.substring(6)}';
    }
    final grupos = <String>[];
    for (var i = 0; i < d.length; i += 3) {
      grupos.add(d.substring(i, i + 3 > d.length ? d.length : i + 3));
    }
    return grupos.join(' ');
  }

  bool valido(String digitos) =>
      digitos.length >= minimo && digitos.length <= maximo;

  /// Como se guarda en el perfil (ver arriba).
  String guardar(String digitos) => esMexico ? digitos : '+$lada$digitos';

  /// Pista del campo, con el largo correcto.
  String get pista => esMexico ? '346 123 4567' : formatear('5' * maximo);
}

const mexico = Pais('MX', 'México', '52', '🇲🇽');

const paises = <Pais>[
  mexico,
  Pais('US', 'Estados Unidos', '1', '🇺🇸'),
  Pais('CA', 'Canadá', '1', '🇨🇦'),
  Pais('GT', 'Guatemala', '502', '🇬🇹', minimo: 8, maximo: 8),
  Pais('SV', 'El Salvador', '503', '🇸🇻', minimo: 8, maximo: 8),
  Pais('HN', 'Honduras', '504', '🇭🇳', minimo: 8, maximo: 8),
  Pais('CO', 'Colombia', '57', '🇨🇴'),
  Pais('ES', 'España', '34', '🇪🇸', minimo: 9, maximo: 9),
  Pais('AR', 'Argentina', '54', '🇦🇷'),
  Pais('DE', 'Alemania', '49', '🇩🇪', minimo: 10, maximo: 11),
];

/// Teléfono en formato internacional para mandar el SMS: «+523461234567».
String telefonoInternacional(String guardado) =>
    guardado.startsWith('+') ? guardado : '+52$guardado';

/// Separa lo guardado en país y dígitos (para mostrarlo o editarlo).
(Pais, String) separarTelefono(String guardado) {
  if (!guardado.startsWith('+')) return (mexico, guardado);
  final resto = guardado.substring(1);
  // La lada más larga primero: «502» antes que «5»
  final ordenados = [...paises]
    ..sort((a, b) => b.lada.length.compareTo(a.lada.length));
  for (final p in ordenados) {
    if (resto.startsWith(p.lada)) {
      // +1 es de EE. UU. y Canadá; se muestra como EE. UU.
      final pais = p.lada == '1' ? paises[1] : p;
      return (pais, resto.substring(p.lada.length));
    }
  }
  return (Pais('??', 'Otro', '', '🌐', minimo: 6, maximo: 15), resto);
}

/// «+52 346 123 4567» o «+1 323 555 1234».
String telefonoBonito(String guardado) {
  final (pais, digitos) = separarTelefono(guardado);
  if (pais.lada.isEmpty) return guardado;
  return '+${pais.lada} ${pais.formatear(digitos)}';
}
