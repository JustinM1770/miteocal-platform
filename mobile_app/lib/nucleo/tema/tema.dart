import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'colores.dart';
import 'tipografia.dart';

export 'colores.dart';
export 'medidas.dart';
export 'tipografia.dart';

/// Tema de la app.
///
/// Los cuatro colores de marca llegan como parametro porque los define el
/// municipio en su documento de configuracion, no el codigo. Mientras esa
/// configuracion carga se usan los valores de Teocaltiche como respaldo.
class TemaMiTeocal {
  const TemaMiTeocal._();

  /// Usa el modo vigente en [Colores.oscuro]: la raiz lo fija antes de
  /// llamar aqui.
  static ThemeData claro({
    Color primary = Colores.primary,
    Color? primarySoft,
    Color success = Colores.exito,
    Color danger = Colores.peligro,
  }) {
    final brillo = Colores.oscuro ? Brightness.dark : Brightness.light;
    return ThemeData(
      useMaterial3: true,
      brightness: brillo,
      fontFamily: GoogleFonts.geist().fontFamily,
      scaffoldBackgroundColor: Colores.fondoPantalla,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        brightness: brillo,
        primary: primary,
        surface: Colores.fondoTarjeta,
        error: danger,
      ),
      textTheme: TextTheme(
        titleMedium: Tipografia.titulo,
        bodyMedium: Tipografia.cuerpo,
        labelMedium: Tipografia.subtitulo,
        headlineSmall: Tipografia.tituloPantalla,
        labelSmall: Tipografia.micro,
      ),
      dividerTheme: DividerThemeData(
        color: Colores.borde,
        thickness: 1,
        space: 1,
      ),
      cardTheme: CardThemeData(
        color: Colores.fondoTarjeta,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
      ),
    );
  }
}
