import AppIntents
import SwiftUI
import WidgetKit

// MARK: - Configuración: la colonia del vecino

struct ColoniaEntidad: AppEntity {
  let id: String
  static var typeDisplayRepresentation: TypeDisplayRepresentation = "Colonia"
  static var defaultQuery = ColoniasConsulta()
  var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(id)") }
}

struct ColoniasConsulta: EntityQuery {
  func entities(for identifiers: [String]) async throws -> [ColoniaEntidad] {
    identifiers.map(ColoniaEntidad.init)
  }

  func suggestedEntities() async throws -> [ColoniaEntidad] {
    await Fuente.actual.colonias()
      .compactMap { $0["nombre"] as? String }
      .sorted()
      .map(ColoniaEntidad.init)
  }
}

struct ElegirColonia: WidgetConfigurationIntent {
  static var title: LocalizedStringResource = "Tu colonia"
  static var description = IntentDescription("Elige tu colonia para ver su agua, basura y alertas.")

  @Parameter(title: "Colonia")
  var colonia: ColoniaEntidad?
}

// MARK: - Línea de tiempo

struct Entrada: TimelineEntry {
  let date: Date
  let resumen: Resumen
}

struct Proveedor: AppIntentTimelineProvider {
  func placeholder(in context: Context) -> Entrada { Entrada(date: Date(), resumen: .ejemplo) }

  func snapshot(for config: ElegirColonia, in context: Context) async -> Entrada {
    if context.isPreview { return Entrada(date: Date(), resumen: .ejemplo) }
    return Entrada(date: Date(), resumen: await Fuente.actual.resumen(colonia: config.colonia?.id))
  }

  func timeline(for config: ElegirColonia, in context: Context) async -> Timeline<Entrada> {
    let ahora = Date()
    let r = await Fuente.actual.resumen(colonia: config.colonia?.id, ahora: ahora)
    // Con alerta se revisa más seguido; y siempre a medianoche (cambia «Hoy»)
    let siguiente = ahora.addingTimeInterval(r.alerta == nil ? 30 * 60 : 15 * 60)
    let medianoche = Calendar.current.startOfDay(for: ahora.addingTimeInterval(86_400))
    return Timeline(entries: [Entrada(date: ahora, resumen: r)], policy: .after(min(siguiente, medianoche)))
  }
}

extension WidgetFamily {
  var tamano: Tamano {
    switch self {
    case .systemMedium, .systemLarge, .systemExtraLarge: return .mediano
    case .accessoryRectangular: return .bloqueo
    case .accessoryInline: return .linea
    case .accessoryCircular: return .circulo
    default: return .pequeno
    }
  }
}

private extension View {
  func fondo(_ color: Color?) -> some View {
    containerBackground(for: .widget) {
      if let color { color } else { Color(uiColor: .systemBackground) }
    }
  }
}

// MARK: - Widgets

struct HoyVista: View {
  @Environment(\.widgetFamily) var familia
  let e: Entrada
  var body: some View {
    let t = familia.tamano
    let color = t == .pequeno ? e.resumen.alerta.map(Paleta.alerta) : nil
    VistaHoy(r: e.resumen, tamano: t, ahora: e.date).fondo(color)
  }
}

struct NodexHoy: Widget {
  var body: some WidgetConfiguration {
    AppIntentConfiguration(kind: "NodexHoy", intent: ElegirColonia.self, provider: Proveedor()) {
      HoyVista(e: $0)
    }
    .configurationDisplayName("Hoy en mi colonia")
    .description("Agua, basura y alertas de tu colonia.")
    .supportedFamilies([.systemSmall, .systemMedium])
  }
}

struct BasuraVista: View {
  @Environment(\.widgetFamily) var familia
  let e: Entrada
  var body: some View {
    VistaBasura(r: e.resumen, tamano: familia.tamano, ahora: e.date).fondo(nil)
  }
}

struct NodexBasura: Widget {
  var body: some WidgetConfiguration {
    AppIntentConfiguration(kind: "NodexBasura", intent: ElegirColonia.self, provider: Proveedor()) {
      BasuraVista(e: $0)
    }
    .configurationDisplayName("Basura")
    .description("Qué día pasa el camión por tu colonia.")
    .supportedFamilies([.systemSmall, .accessoryRectangular, .accessoryInline, .accessoryCircular])
  }
}

struct AlertaVista: View {
  @Environment(\.widgetFamily) var familia
  let e: Entrada
  var body: some View {
    let t = familia.tamano
    let color = (t == .pequeno || t == .mediano) ? e.resumen.alerta.map(Paleta.alerta) : nil
    VistaProteccion(r: e.resumen, tamano: t).fondo(color)
  }
}

struct NodexAlerta: Widget {
  var body: some WidgetConfiguration {
    AppIntentConfiguration(kind: "NodexAlerta", intent: ElegirColonia.self, provider: Proveedor()) {
      AlertaVista(e: $0)
    }
    .configurationDisplayName("Protección Civil")
    .description("Alertas de riesgo en tu colonia.")
    .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline, .accessoryCircular])
  }
}

@main
struct NodexWidgets: WidgetBundle {
  var body: some Widget {
    NodexHoy()
    NodexBasura()
    NodexAlerta()
  }
}
