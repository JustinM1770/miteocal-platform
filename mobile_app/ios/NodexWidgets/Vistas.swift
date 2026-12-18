import SwiftUI

// Vistas de los widgets. Solo SwiftUI (sin WidgetKit) para poder dibujarlas
// también fuera del teléfono. Estilo de la app: bento, mucho aire, color
// solo cuando algo importa.

enum Tamano { case pequeno, mediano, bloqueo, linea, circulo }

enum Paleta {
  static let azul = Color(red: 0x1C / 255, green: 0x99 / 255, blue: 0xD7 / 255)
  static let verde = Color(red: 0x49 / 255, green: 0xAB / 255, blue: 0x35 / 255)
  static let rojo = Color(red: 0xE3 / 255, green: 0x09 / 255, blue: 0x13 / 255)
  static let naranja = Color(red: 0xD9 / 255, green: 0x8A / 255, blue: 0x1A / 255)

  static func alerta(_ a: Alerta) -> Color { a.esAviso ? naranja : rojo }
}

private struct Etiqueta: View {
  let texto: String
  var color: Color = .secondary
  var body: some View {
    Text(texto.uppercased())
      .font(.system(size: 10, weight: .semibold, design: .monospaced))
      .tracking(0.6)
      .foregroundStyle(color)
      .lineLimit(1)
  }
}

private func colonia(_ r: Resumen) -> String {
  r.colonia.isEmpty ? "Elige tu colonia" : r.colonia.replacingOccurrences(of: "Teocaltiche ", with: "")
}

// MARK: - Agua

private struct EstadoAgua {
  let texto: String
  let detalle: String
  let color: Color

  init(_ a: Agua) {
    switch a.estado {
    case "sin-servicio":
      texto = "Sin agua"
      detalle = a.vuelve.map { "Vuelve ~\($0)" } ?? "El municipio ya lo sabe"
      color = Paleta.rojo
    case "activo":
      texto = "Con agua"
      detalle = a.horario
      color = Paleta.verde
    default:
      texto = a.horario.isEmpty ? "Sin reporte" : "Horario"
      detalle = a.horario.isEmpty ? "Hoy aún no hay dato" : a.horario
      color = .secondary
    }
  }
}

// MARK: - Basura

private func basuraTitulo(_ b: Basura, _ ahora: Date) -> String {
  Calendario.texto(b.dias, desde: ahora) ?? "Sin ruta"
}

private func basuraDetalle(_ b: Basura) -> String {
  b.hora.isEmpty ? "Ruta del municipio" : "~\(b.hora) hrs"
}

// MARK: - Alerta (fondo de color)

struct VistaAlerta: View {
  let a: Alerta
  let tamano: Tamano
  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack(spacing: 6) {
        Image(systemName: "light.beacon.max.fill").font(.system(size: 13, weight: .semibold))
        Etiqueta(
          texto: tamano == .pequeno ? a.nivel : "Protección Civil · \(a.nivel)",
          color: .white.opacity(0.85))
      }
      Spacer(minLength: 0)
      Text(a.titulo)
        .font(.system(size: tamano == .pequeno ? 17 : 20, weight: .bold))
        .lineLimit(tamano == .pequeno ? 4 : 2)
        .minimumScaleFactor(0.8)
      if tamano == .mediano, !a.texto.isEmpty {
        Text(a.texto).font(.system(size: 13)).opacity(0.9).lineLimit(2)
      }
    }
    .foregroundStyle(.white)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
  }
}

// MARK: - «Hoy en mi colonia»

struct VistaHoy: View {
  let r: Resumen
  let tamano: Tamano
  let ahora: Date

  var body: some View {
    if let a = r.alerta, tamano == .pequeno {
      VistaAlerta(a: a, tamano: tamano)
    } else {
      switch tamano {
      case .mediano: mediano
      default: pequeno
      }
    }
  }

  private var pequeno: some View {
    let agua = EstadoAgua(r.agua)
    return VStack(alignment: .leading, spacing: 0) {
      Etiqueta(texto: colonia(r))
      Spacer(minLength: 6)
      fila(color: agua.color, titulo: agua.texto, detalle: agua.detalle)
      Spacer(minLength: 8)
      fila(
        color: Paleta.azul, titulo: "Basura \(basuraTitulo(r.basura, ahora).lowercased())",
        detalle: basuraDetalle(r.basura))
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
  }

  private var mediano: some View {
    let agua = EstadoAgua(r.agua)
    return VStack(alignment: .leading, spacing: 10) {
      HStack {
        Etiqueta(texto: "Hoy · \(colonia(r))")
        Spacer()
      }
      if let a = r.alerta {
        VistaAlerta(a: a, tamano: .mediano)
          .padding(12)
          .background(Paleta.alerta(a), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
      } else {
        HStack(spacing: 10) {
          celda(etiqueta: "Agua", titulo: agua.texto, detalle: agua.detalle, color: agua.color)
          celda(
            etiqueta: "Basura", titulo: basuraTitulo(r.basura, ahora), detalle: basuraDetalle(r.basura),
            color: Paleta.azul)
        }
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
  }

  private func fila(color: Color, titulo: String, detalle: String) -> some View {
    VStack(alignment: .leading, spacing: 2) {
      HStack(spacing: 6) {
        Circle().fill(color).frame(width: 7, height: 7)
        Text(titulo).font(.system(size: 15, weight: .bold)).lineLimit(1).minimumScaleFactor(0.8)
      }
      Text(detalle).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
        .minimumScaleFactor(0.8)
    }
  }

  private func celda(etiqueta: String, titulo: String, detalle: String, color: Color) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack(spacing: 5) {
        Circle().fill(color).frame(width: 6, height: 6)
        Etiqueta(texto: etiqueta)
      }
      Spacer(minLength: 0)
      Text(titulo).font(.system(size: 20, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7)
      Text(detalle).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
        .minimumScaleFactor(0.8)
    }
    .padding(12)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
  }
}

// MARK: - Basura

struct VistaBasura: View {
  let r: Resumen
  let tamano: Tamano
  let ahora: Date

  var body: some View {
    let titulo = basuraTitulo(r.basura, ahora)
    switch tamano {
    case .linea:
      Label("Basura: \(titulo.lowercased())\(r.basura.hora.isEmpty ? "" : " \(r.basura.hora)")", systemImage: "trash")
    case .circulo:
      VStack(spacing: 0) {
        Image(systemName: "trash").font(.system(size: 12, weight: .semibold))
        Text(abreviado).font(.system(size: 15, weight: .bold)).minimumScaleFactor(0.6)
      }
    case .bloqueo:
      VStack(alignment: .leading, spacing: 1) {
        Label("Basura", systemImage: "trash").font(.system(size: 12, weight: .semibold))
        Text(titulo).font(.system(size: 17, weight: .bold)).lineLimit(1)
        Text("\(basuraDetalle(r.basura)) · \(colonia(r))").font(.system(size: 12)).lineLimit(1)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    default:
      VStack(alignment: .leading, spacing: 0) {
        HStack {
          Etiqueta(texto: "Basura")
          Spacer()
          Image(systemName: "trash").font(.system(size: 13, weight: .semibold)).foregroundStyle(Paleta.azul)
        }
        Spacer(minLength: 4)
        Text(titulo)
          .font(.system(size: titulo.count > 7 ? 24 : 32, weight: .bold))
          .lineLimit(1).minimumScaleFactor(0.6)
        Text(basuraDetalle(r.basura)).font(.system(size: 13, weight: .medium))
        Text(colonia(r)).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
  }

  /// «HOY», «MAÑ», «VIE»
  private var abreviado: String {
    guard let p = Calendario.proxima(r.basura.dias, desde: ahora) else { return "—" }
    if p.faltan == 0 { return "HOY" }
    return String(Calendario.nombres[p.dia - 1].prefix(3)).uppercased()
  }
}

// MARK: - Protección Civil

struct VistaProteccion: View {
  let r: Resumen
  let tamano: Tamano

  var body: some View {
    switch tamano {
    case .linea:
      if let a = r.alerta {
        Label("\(a.nivel): \(a.titulo)", systemImage: "light.beacon.max")
      } else {
        Label("Sin alertas", systemImage: "checkmark.shield")
      }
    case .circulo:
      Image(systemName: r.alerta == nil ? "checkmark.shield" : "light.beacon.max.fill")
        .font(.system(size: 22, weight: .semibold))
    case .bloqueo:
      VStack(alignment: .leading, spacing: 1) {
        Label("Protección Civil", systemImage: r.alerta == nil ? "checkmark.shield" : "light.beacon.max.fill")
          .font(.system(size: 12, weight: .semibold))
        Text(r.alerta?.titulo ?? "Sin alertas").font(.system(size: 16, weight: .bold)).lineLimit(2)
        if r.alerta == nil {
          Text(colonia(r)).font(.system(size: 12)).lineLimit(1)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    default:
      if let a = r.alerta {
        VistaAlerta(a: a, tamano: tamano)
      } else {
        VStack(alignment: .leading, spacing: 0) {
          Etiqueta(texto: "Protección Civil")
          Spacer(minLength: 4)
          Image(systemName: "checkmark.shield.fill").font(.system(size: 24)).foregroundStyle(Paleta.verde)
          Spacer(minLength: 6)
          Text("Sin alertas").font(.system(size: 18, weight: .bold))
          Text(colonia(r)).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      }
    }
  }
}

/// Fondo de cada widget: el del sistema o, si hay alerta, su color.
func fondoAlerta(_ r: Resumen, tamano: Tamano) -> Color? {
  guard let a = r.alerta, tamano == .pequeno || tamano == .mediano else { return nil }
  return Paleta.alerta(a)
}
