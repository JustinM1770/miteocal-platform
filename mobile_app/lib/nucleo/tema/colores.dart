import 'package:flutter/material.dart';

/// Tokens de color del Figma (Fundamentos y componentes).
///
/// OJO: estos son los valores por DEFECTO. Los cuatro colores de marca
/// (primary, primarySoft, success, danger) los manda el documento del
/// municipio en su campo `tema` — ver la regla 3 de
/// docs/arquitectura-multimunicipio.md: "los colores son dato, no codigo".
/// Usalos como respaldo mientras carga la configuracion, nunca como la
/// unica fuente.
/// Colores de respaldo: la paleta de la administración de Teocaltiche
/// 2024–2027 (azul río, verde y rojo de su logo).
class Colores {
  const Colores._();

  /// Modo oscuro activo. Lo fija la raiz de la app (ver `ModoTema`) antes de
  /// construir las pantallas; al cambiar, la app se reconstruye completa.
  static bool oscuro = false;

  static Color _m(int claro, int noche) => Color(oscuro ? noche : claro);

  // Marca
  static const primary = Color(0xFF1C99D7);
  static const primaryOscuro = Color(0xFF0F6FA3);
  static Color get soft => _m(0xFFF2F2EF, 0xFF23262B);

  // Texto
  static Color get textoPrimario => _m(0xFF0E1116, 0xFFF2F3F5);
  static Color get textoSecundario => _m(0xFF7D828B, 0xFF9AA0A8);

  /// Texto sobre fondos de color o sobre [fondoInverso]: siempre claro.
  static const textoInverso = Color(0xFFFFFFFF);

  // Fondos
  static Color get fondoTarjeta => _m(0xFFFFFFFF, 0xFF1A1C20);

  /// Blanco en claro (estilo Revolut): las hojas y ventanas van en vidrio.
  static Color get fondoPantalla => _m(0xFFF5F5F6, 0xFF0B0C0E);
  static Color get fondoSutil => _m(0xFFF2F2EF, 0xFF23262B);

  /// Botones y pestaña activa: negro en claro; gris grafito en oscuro para
  /// que no se pierda contra el fondo. El texto encima sigue siendo blanco.
  static Color get fondoInverso => _m(0xFF0E1116, 0xFF353A42);

  // Bordes
  static Color get borde => _m(0xFFECECE8, 0xFF2A2D33);
  static Color get bordePunteado => _m(0xFFC7CFD9, 0xFF3D424A);
  static Color get manija => _m(0xFFD1D6DE, 0xFF3D424A);

  // Estado
  static const exito = Color(0xFF49AB35);
  static Color get exitoSuave => _m(0xFFE6F6EE, 0xFF15301C);
  static const peligro = Color(0xFFE30913);
  static Color get peligroSuave => _m(0xFFFDECEC, 0xFF3A1416);
  static const aviso = Color(0xFFD98A1A);
  static Color get avisoSuave => _m(0xFFFCF3E4, 0xFF3A2A12);

  // Acento
  static const whatsapp = Color(0xFF25D366);

  // Paleta del logo de la administración 2024–2027
  static const marcaAzul = Color(0xFF1C99D7);
  static const marcaVerde = Color(0xFF49AB35);
  static const marcaRojo = Color(0xFFE30913);
  static const marcaNaranja = Color(0xFFF59C13);
  static const marcaAmarillo = Color(0xFFFED117);
  static const marcaCarmin = Color(0xFFD51031);
  static const marcaLima = Color(0xFF96C021);
}
