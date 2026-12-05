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

  // Marca
  static const primary = Color(0xFF1C99D7);
  static const primaryOscuro = Color(0xFF0F6FA3);
  static const soft = Color(0xFFF2F2EF);

  // Texto
  static const textoPrimario = Color(0xFF0E1116);
  static const textoSecundario = Color(0xFF7D828B);
  static const textoInverso = Color(0xFFFFFFFF);

  // Fondos
  static const fondoTarjeta = Color(0xFFFFFFFF);
  static const fondoPantalla = Color(0xFFF2F2EF);
  static const fondoSutil = Color(0xFFF2F2EF);
  static const fondoInverso = Color(0xFF0E1116);

  // Bordes
  static const borde = Color(0xFFECECE8);
  static const bordePunteado = Color(0xFFC7CFD9);
  static const manija = Color(0xFFD1D6DE);

  // Estado
  static const exito = Color(0xFF49AB35);
  static const exitoSuave = Color(0xFFE6F6EE);
  static const peligro = Color(0xFFE30913);
  static const peligroSuave = Color(0xFFFDECEC);
  static const aviso = Color(0xFFD98A1A);
  static const avisoSuave = Color(0xFFFCF3E4);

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
