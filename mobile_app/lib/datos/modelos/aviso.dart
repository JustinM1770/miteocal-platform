import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../nucleo/tema/colores.dart';

/// Los cuatro servicios que cubre Nodex en la entrega del hackathon.
enum Servicio {
  agua('Agua', LucideIcons.droplet, Colores.marcaAzul),
  basura('Basura', LucideIcons.truck, Colores.marcaVerde),
  cierres('Cierres viales', LucideIcons.trafficCone, Colores.marcaNaranja),
  escuelas('Escuelas', LucideIcons.graduationCap, Colores.marcaCarmin),

  /// Alertas de riesgo. No se pueden silenciar.
  proteccionCivil('Protección Civil', LucideIcons.siren, Colores.peligro);

  const Servicio(this.nombre, this.icono, this.color);
  final String nombre;
  final IconData icono;

  /// Color de la paleta de la administración para este servicio
  final Color color;

  /// Tipo de publicación del panel → servicio. null = no es de los cuatro.
  static Servicio? deTipo(String tipo) => switch (tipo) {
    'agua' || 'corte' || 'incidente' => Servicio.agua,
    'basura' => Servicio.basura,
    'cierre' => Servicio.cierres,
    'escuela' => Servicio.escuelas,
    'alerta' => Servicio.proteccionCivil,
    _ => null,
  };
}

/// Aviso que publica el municipio desde el panel (municipios/{id}/publicaciones).
/// Siempre trae servicio, colonia (o todo el municipio) y vigencia: es la
/// tesis del proyecto, nada de avisos sueltos sin caducidad.
class Aviso {
  const Aviso({
    required this.id,
    required this.servicio,
    required this.tipo,
    required this.titulo,
    required this.mensaje,
    required this.publicadoEn,
    this.colonia,
    this.caducaEn,
    this.estado,
    this.horaEstimada,
    this.pozo,
    this.paraTodos = false,
    this.datos = const {},
  });

  /// Campos extra del panel (en alertas: nivel, categoria, recomendacion…).
  final Map<String, dynamic> datos;

  bool get esAlerta => servicio == Servicio.proteccionCivil;
  String? _d(String k) {
    final v = datos[k];
    return v is String && v.trim().isNotEmpty ? v.trim() : null;
  }

  /// Aviso | Alerta | Emergencia
  String? get nivel => _d('nivel');
  String? get riesgo => _d('categoria');
  String? get recomendacion => _d('recomendacion');
  String? get telefono => _d('telefono');

  final String id;
  final Servicio servicio;

  /// agua | corte | incidente | basura | cierre | escuela
  final String tipo;
  final String titulo;
  final String mensaje;
  final DateTime publicadoEn;

  /// null = todo el municipio
  final String? colonia;
  final DateTime? caducaEn;

  /// activo | sin_servicio | sin_dato (solo agua)
  final String? estado;
  final String? horaEstimada;

  /// Avisos de agua de un pozo: le llegan a todas las colonias que abastece.
  final String? pozo;

  /// Aviso de la demostración en vivo (cuenta de prueba del panel): le llega
  /// a todos, sin importar colonia ni pozo, para que nunca falle en escena.
  final bool paraTodos;

  bool vigenteEn(DateTime ahora) =>
      !publicadoEn.isAfter(ahora) &&
      (caducaEn == null || caducaEn!.isAfter(ahora));

  /// ¿Le toca a quien vive en esta colonia?
  bool esPara(String? coloniaVecino, {String? pozoVecino}) {
    if (paraTodos) return true;
    if (pozo != null && pozoVecino != null) return pozo == pozoVecino;
    return colonia == null || coloniaVecino == null || colonia == coloniaVecino;
  }

  /// "Vigente hasta 16:00", "Hasta mar 18" o "Vigente"
  String get vigencia {
    final c = caducaEn;
    if (c == null) return 'Vigente';
    final hoy = DateTime.now();
    final hh = '${c.hour}:${c.minute.toString().padLeft(2, '0')}';
    if (c.year == hoy.year && c.month == hoy.month && c.day == hoy.day) {
      return 'Vigente hasta $hh';
    }
    const dias = ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'];
    return 'Hasta ${dias[c.weekday - 1]} ${c.day}';
  }

  static DateTime? _fecha(dynamic v) => v is Timestamp
      ? v.toDate()
      : v is String
      ? DateTime.tryParse(v)
      : v is DateTime
      ? v
      : null;

  /// null si la publicación no es de los cuatro servicios.
  static Aviso? desdeMapa(String id, Map<String, dynamic> m) {
    final tipo = (m['tipo'] as String?) ?? '';
    final servicio = Servicio.deTipo(tipo);
    if (servicio == null) return null;
    return Aviso(
      id: id,
      servicio: servicio,
      tipo: tipo,
      titulo: (m['titulo'] as String?) ?? '',
      mensaje: (m['mensaje'] as String?) ?? '',
      publicadoEn: _fecha(m['publicarEn']) ?? DateTime.now(),
      colonia: m['colonia'] as String?,
      caducaEn: _fecha(m['caducaEn']),
      estado: m['estado'] as String?,
      horaEstimada: m['horaEstimada'] as String?,
      pozo: (m['datos'] as Map?)?['pozo'] as String?,
      paraTodos: (m['datos'] as Map?)?['demo'] == true,
      datos: {...?(m['datos'] as Map?)?.cast<String, dynamic>()},
    );
  }
}
