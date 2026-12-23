import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

/// Tipos de reporte. Los valores (`bache`, `fuga`...) son los mismos que usa
/// el panel (panel_nodex/lib/datos.ts → TipoReporte): no cambiarlos.
enum TipoReporte {
  bache('Bache'),
  fuga('Fuga de agua'),
  luminaria('Luminaria'),
  basura('Basura'),
  drenaje('Drenaje'),
  otro('Otro');

  const TipoReporte(this.etiqueta);
  final String etiqueta;

  static TipoReporte deTexto(Object? v) =>
      values.where((t) => t.name == v).firstOrNull ?? otro;
}

/// En qué va un reporte. Los valores los escribe el panel (EstadoReporte).
enum EstadoReporte {
  recibido('recibido', 'Recibido'),
  enProceso('en_proceso', 'En proceso'),
  resuelto('resuelto', 'Resuelto');

  const EstadoReporte(this.clave, this.etiqueta);
  final String clave;
  final String etiqueta;

  static EstadoReporte deTexto(Object? v) =>
      values.where((e) => e.clave == v).firstOrNull ?? recibido;
}

/// Un movimiento del reporte: lo agrega el panel al atenderlo.
class PasoReporte {
  const PasoReporte({
    required this.estado,
    required this.fecha,
    this.mensaje = '',
  });

  final EstadoReporte estado;
  final DateTime fecha;
  final String mensaje;
}

/// Lo que llena el vecino antes de enviar.
class NuevoReporte {
  const NuevoReporte({
    required this.tipo,
    required this.coloniaId,
    this.descripcion = '',
    this.fotoJpeg,
    this.lat,
    this.lng,
  });

  final TipoReporte tipo;
  final String coloniaId;
  final String descripcion;

  /// JPEG ya reducido en el telefono (~1000 px). Sin Storage (plan gratis),
  /// se guarda dentro del documento, que admite hasta 1 MB.
  final List<int>? fotoJpeg;
  final double? lat;
  final double? lng;
}

/// Reporte ya registrado, con su folio de seguimiento.
class Reporte {
  const Reporte({
    required this.folio,
    required this.tipo,
    required this.colonia,
    required this.estado,
    required this.creadoEn,
    this.id = '',
    this.descripcion = '',
    this.foto,
    this.fotoUrl,
    this.respuesta,
    this.historial = const [],
  });

  /// Id del documento; el folio es corto y podría repetirse.
  final String id;
  final String folio;
  final TipoReporte tipo;

  /// Nombre de la colonia, como lo muestra el panel.
  final String colonia;

  /// 'recibido' | 'en_proceso' | 'resuelto'
  final String estado;
  final DateTime creadoEn;

  final String descripcion;
  final Uint8List? foto;

  /// La foto en Firebase Storage (reportes nuevos). Los viejos traen [foto].
  final String? fotoUrl;

  /// Último mensaje del municipio al vecino.
  final String? respuesta;
  final List<PasoReporte> historial;

  EstadoReporte get avance => EstadoReporte.deTexto(estado);

  factory Reporte.desdeMapa(String id, Map<String, dynamic> m) {
    final historial = [
      for (final h in (m['historial'] as List? ?? const []).whereType<Map>())
        PasoReporte(
          estado: EstadoReporte.deTexto(h['estado']),
          fecha: _fecha(h['fecha']),
          mensaje: (h['mensaje'] as String?)?.trim() ?? '',
        ),
    ];
    final directa = (m['respuesta'] as String?)?.trim() ?? '';
    final ultima = historial.reversed
        .map((h) => h.mensaje)
        .where((t) => t.isNotEmpty)
        .firstOrNull;
    return Reporte(
      id: id,
      folio: (m['folio'] as String?) ?? id,
      tipo: TipoReporte.deTexto(m['tipo']),
      colonia: (m['colonia'] as String?) ?? '',
      estado: (m['estado'] as String?) ?? 'recibido',
      creadoEn: _fecha(m['creadoEn']),
      descripcion: (m['descripcion'] as String?) ?? '',
      foto: _foto(m['foto']),
      fotoUrl: m['foto'] is String && (m['foto'] as String).startsWith('https://')
          ? m['foto'] as String
          : null,
      respuesta: directa.isNotEmpty ? directa : ultima,
      historial: historial,
    );
  }

  /// Recién enviado, la hora del servidor todavía no llega: se usa la del
  /// teléfono.
  static DateTime _fecha(Object? v) =>
      v is Timestamp ? v.toDate() : DateTime.now();

  /// `data:image/jpeg;base64,…`, como la guarda enviarReporte.
  static Uint8List? _foto(Object? v) {
    if (v is! String || !v.startsWith('data:')) return null;
    try {
      return base64Decode(v.substring(v.indexOf(',') + 1));
    } on FormatException {
      return null;
    }
  }
}
