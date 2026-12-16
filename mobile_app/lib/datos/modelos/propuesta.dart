import 'package:cloud_firestore/cloud_firestore.dart';

/// Lo que un vecino puede pedir que se publique. El municipio lo revisa en el
/// panel antes de que salga. La [clave] es la que usa el panel.
enum TipoPropuesta {
  negocio('comercio', 'Negocio'),
  vacante('vacante', 'Vacante'),
  clasificado('clasificado', 'Clasificado'),
  esquela('esquela', 'Esquela');

  const TipoPropuesta(this.clave, this.nombre);
  final String clave;
  final String nombre;

  static TipoPropuesta? deClave(Object? v) =>
      values.where((t) => t.clave == v).firstOrNull;
}

/// Lo que cuesta al mes aparecer como destacado. Se cobra fuera de la app.
const precioDestacado = 350;

enum EstadoPropuesta {
  pendiente('En revisión'),
  publicada('Publicada'),
  rechazada('No se publicó');

  const EstadoPropuesta(this.etiqueta);
  final String etiqueta;

  static EstadoPropuesta deTexto(Object? v) =>
      values.where((e) => e.name == v).firstOrNull ?? pendiente;
}

class NuevaPropuesta {
  const NuevaPropuesta({
    required this.tipo,
    required this.titulo,
    this.mensaje = '',
    this.datos = const {},
  });

  final TipoPropuesta tipo;

  /// Puesto, nombre del negocio, artículo o nombre del difunto.
  final String titulo;
  final String mensaje;

  /// Campos propios de cada tipo, con las claves del panel (lib/modulos.ts).
  final Map<String, String> datos;
}

class Propuesta {
  const Propuesta({
    required this.id,
    required this.tipo,
    required this.titulo,
    required this.estado,
    required this.creadoEn,
    this.motivo = '',
    this.publicacionId,
  });

  final String id;
  final TipoPropuesta tipo;
  final String titulo;
  final EstadoPropuesta estado;
  final DateTime creadoEn;

  /// Por qué no se publicó.
  final String motivo;

  /// El anuncio (o el negocio) que salió de esta propuesta.
  final String? publicacionId;

  static Propuesta? desdeMapa(String id, Map<String, dynamic> m) {
    final tipo = TipoPropuesta.deClave(m['tipo']);
    if (tipo == null) return null;
    final f = m['creadoEn'];
    return Propuesta(
      id: id,
      tipo: tipo,
      titulo: (m['titulo'] as String?) ?? '',
      estado: EstadoPropuesta.deTexto(m['estado']),
      creadoEn: f is Timestamp ? f.toDate() : DateTime.now(),
      motivo: (m['motivo'] as String?) ?? '',
      publicacionId: m['publicacionId'] as String?,
    );
  }
}
