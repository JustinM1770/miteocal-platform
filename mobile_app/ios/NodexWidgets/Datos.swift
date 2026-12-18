import Foundation

// Lo que muestran los widgets. Lo arma el propio widget leyendo lo público de
// Firestore (la cuenta gratuita de Apple no permite compartir datos con la
// app). La lógica es la misma que lib/nucleo/servicios/widgets_inicio.dart.

struct Alerta: Equatable {
  var nivel: String
  var riesgo: String
  var titulo: String
  var texto: String
  var hasta: Date?

  /// «Aviso» va en naranja; «Alerta» y «Emergencia», en rojo.
  var esAviso: Bool { nivel == "Aviso" }
}

struct Agua: Equatable {
  /// activo | sin-servicio | sin-dato | "" (sin reporte de hoy)
  var estado: String
  var horario: String
  var vuelve: String?
}

struct Basura: Equatable {
  /// 1 = lunes … 7 = domingo
  var dias: [Int]
  var hora: String
}

struct Resumen: Equatable {
  var municipio: String
  var colonia: String
  var alerta: Alerta?
  var agua: Agua
  var basura: Basura
  var actualizado: Date
  /// No se pudo leer nada (sin internet)
  var sinConexion = false

  static let ejemplo = Resumen(
    municipio: "Teocaltiche", colonia: "Teocaltiche Centro", alerta: nil,
    agua: Agua(estado: "activo", horario: "6:00 – 14:00 hrs", vuelve: nil),
    basura: Basura(dias: [2, 5], hora: "7:00"), actualizado: Date())

  static let ejemploAlerta: Resumen = {
    var r = ejemplo
    r.alerta = Alerta(
      nivel: "Alerta", riesgo: "Lluvias e inundación", titulo: "Crecida del río Teocaltiche",
      texto: "No cruces el vado de la calle Hidalgo.", hasta: nil)
    return r
  }()
}

// MARK: - Basura: «Hoy», «Mañana», «El jueves»

enum Calendario {
  static let nombres = ["lunes", "martes", "miércoles", "jueves", "viernes", "sábado", "domingo"]

  /// 1 = lunes … 7 = domingo
  static func diaSemana(_ fecha: Date) -> Int {
    let w = Calendar(identifier: .gregorian).component(.weekday, from: fecha)  // 1 = domingo
    return (w + 5) % 7 + 1
  }

  /// (días que faltan, nombre del día) de la siguiente pasada
  static func proxima(_ dias: [Int], desde fecha: Date) -> (faltan: Int, dia: Int)? {
    guard !dias.isEmpty else { return nil }
    let hoy = diaSemana(fecha)
    for i in 0..<7 {
      let d = (hoy - 1 + i) % 7 + 1
      if dias.contains(d) { return (i, d) }
    }
    return nil
  }

  static func texto(_ dias: [Int], desde fecha: Date) -> String? {
    guard let p = proxima(dias, desde: fecha) else { return nil }
    switch p.faltan {
    case 0: return "Hoy"
    case 1: return "Mañana"
    default: return "El \(nombres[p.dia - 1])"
    }
  }

  static func sinAcentos(_ s: String) -> String {
    s.lowercased().folding(options: .diacriticInsensitive, locale: Locale(identifier: "es_MX"))
  }

  static let porNombre: [String: Int] = [
    "lunes": 1, "martes": 2, "miercoles": 3, "jueves": 4, "viernes": 5, "sabado": 6, "domingo": 7,
  ]

  /// «Martes y viernes, 7:00 hrs» → [2, 5]
  static func diasDeTexto(_ texto: String) -> [Int] {
    let t = sinAcentos(texto)
    if t.contains("diario") || t.contains("todos los dias") { return Array(1...7) }
    if let r = t.range(of: #"([a-z]+) a ([a-z]+)"#, options: .regularExpression) {
      let partes = t[r].components(separatedBy: " a ")
      if partes.count == 2, let a = porNombre[partes[0]], let b = porNombre[partes[1]], a <= b {
        return Array(a...b)
      }
    }
    let palabras = Set(t.components(separatedBy: CharacterSet.letters.inverted))
    return porNombre.filter { palabras.contains($0.key) }.map(\.value).sorted()
  }

  static func horaDeTexto(_ texto: String) -> String {
    guard let r = texto.range(of: #"\d{1,2}:\d{2}"#, options: .regularExpression) else { return "" }
    return String(texto[r])
  }
}

// MARK: - Firestore por REST (solo lectura de lo público)

struct Fuente {
  var proyecto: String
  var municipio: String

  static var actual: Fuente {
    let info = Bundle.main.infoDictionary ?? [:]
    return Fuente(
      proyecto: info["NodexProyecto"] as? String ?? "miteocal",
      municipio: info["NodexMunicipio"] as? String ?? "teocaltiche")
  }

  private var base: String {
    "https://firestore.googleapis.com/v1/projects/\(proyecto)/databases/(default)/documents/municipios/\(municipio)"
  }

  private static let sesion: URLSession = {
    let c = URLSessionConfiguration.ephemeral
    c.timeoutIntervalForRequest = 10
    return URLSession(configuration: c)
  }()

  private func json(_ url: String, cuerpo: Data? = nil) async -> Any? {
    guard let u = URL(string: url) else { return nil }
    var r = URLRequest(url: u)
    if let cuerpo {
      r.httpMethod = "POST"
      r.httpBody = cuerpo
      r.setValue("application/json", forHTTPHeaderField: "Content-Type")
    }
    guard let (d, resp) = try? await Self.sesion.data(for: r),
      (resp as? HTTPURLResponse)?.statusCode == 200
    else { return nil }
    return try? JSONSerialization.jsonObject(with: d)
  }

  func documento(_ ruta: String) async -> [String: Any]? {
    guard let d = await json(ruta.isEmpty ? base : "\(base)/\(ruta)") as? [String: Any] else { return nil }
    return Valor.campos(d["fields"] as? [String: Any] ?? [:])
  }

  func coleccion(_ nombre: String) async -> [[String: Any]] {
    let d = await json("\(base)/\(nombre)?pageSize=100") as? [String: Any]
    return (d?["documents"] as? [[String: Any]] ?? []).map {
      Valor.campos($0["fields"] as? [String: Any] ?? [:])
    }
  }

  /// Publicaciones públicas ya visibles, de la más nueva a la más vieja
  /// (la misma consulta que la app; las reglas solo permiten esa).
  func publicaciones() async -> [[String: Any]] {
    let ahora = ISO8601DateFormatter().string(from: Date())
    let q: [String: Any] = [
      "structuredQuery": [
        "from": [["collectionId": "publicaciones"]],
        "where": [
          "compositeFilter": [
            "op": "AND",
            "filters": [
              ["fieldFilter": ["field": ["fieldPath": "canal"], "op": "EQUAL", "value": ["stringValue": "publico"]]],
              ["fieldFilter": ["field": ["fieldPath": "publicarEn"], "op": "LESS_THAN_OR_EQUAL", "value": ["timestampValue": ahora]]],
            ],
          ]
        ],
        "orderBy": [["field": ["fieldPath": "publicarEn"], "direction": "DESCENDING"]],
        "limit": 40,
      ]
    ]
    guard let cuerpo = try? JSONSerialization.data(withJSONObject: q),
      let filas = await json("\(base):runQuery", cuerpo: cuerpo) as? [[String: Any]]
    else { return [] }
    return filas.compactMap { ($0["document"] as? [String: Any])?["fields"] as? [String: Any] }
      .map(Valor.campos)
  }

  func colonias() async -> [[String: Any]] {
    (await documento("config/colonias"))?["lista"] as? [[String: Any]] ?? []
  }

  // MARK: Resumen

  func resumen(colonia nombreColonia: String?, ahora: Date = Date()) async -> Resumen {
    async let municipioDoc = documento("")
    async let listaColonias = colonias()
    async let aguaDoc = documento("agua/\(Self.dia(ahora))")
    async let rutas = coleccion("rutasBasura")
    async let pubs = publicaciones()

    let (mun, cols, aguaHoy, rutasBasura, publicadas) = await (municipioDoc, listaColonias, aguaDoc, rutas, pubs)
    let colonia = cols.first { ($0["nombre"] as? String) == nombreColonia }
    let nombre = colonia?["nombre"] as? String
    let pozo = colonia?["pozo"] as? String

    // Agua: lo de su colonia gana a lo de su pozo, y eso a lo general
    var agua: [String: Any] = aguaHoy ?? [:]
    if let p = pozo, let m = (aguaHoy?["pozos"] as? [String: Any])?[p] as? [String: Any] { agua.merge(m) { $1 } }
    if let n = nombre, let m = (aguaHoy?["colonias"] as? [String: Any])?[n] as? [String: Any] { agua.merge(m) { $1 } }
    let estadoAgua: String = {
      guard aguaHoy != nil else { return "" }
      let e = agua["estado"] as? String ?? "activo"
      return ["sin-servicio", "sin-dato"].contains(e) ? e : "activo"
    }()
    let horario = (agua["horario"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? colonia?["horario"] as? String ?? ""

    // Basura: la ruta trazada en el panel o, si no hay, el texto de la colonia
    var basura = Basura(
      dias: Calendario.diasDeTexto(colonia?["basura"] as? String ?? ""),
      hora: Calendario.horaDeTexto(colonia?["basura"] as? String ?? ""))
    if let n = nombre,
      let ruta = rutasBasura.first(where: {
        ($0["activa"] as? Bool) != false && (($0["colonias"] as? [String]) ?? []).contains(n)
      })
    {
      let dias = ((ruta["dias"] as? [String]) ?? []).compactMap { ["L": 1, "M": 2, "X": 3, "J": 4, "V": 5, "S": 6, "D": 7][$0] }
      if !dias.isEmpty { basura.dias = dias }
      if let h = ruta["inicio"] as? String, !h.isEmpty { basura.hora = h }
    }

    // Protección Civil: vigentes y para su colonia (o para todos)
    let peso = ["Emergencia": 0, "Alerta": 1]
    let alertas: [Alerta] = publicadas.compactMap { p in
      guard p["tipo"] as? String == "alerta" else { return nil }
      if let c = p["caducaEn"] as? Date, c <= ahora { return nil }
      let datos = p["datos"] as? [String: Any] ?? [:]
      let col = p["colonia"] as? String ?? ""
      guard col.isEmpty || nombre == nil || col == nombre || datos["demo"] as? Bool == true else { return nil }
      let recomendacion = datos["recomendacion"] as? String ?? ""
      return Alerta(
        nivel: datos["nivel"] as? String ?? "Alerta",
        riesgo: datos["categoria"] as? String ?? "",
        titulo: p["titulo"] as? String ?? "",
        texto: recomendacion.isEmpty ? (p["mensaje"] as? String ?? "") : recomendacion,
        hasta: p["caducaEn"] as? Date)
    }.sorted { (peso[$0.nivel] ?? 2) < (peso[$1.nivel] ?? 2) }

    return Resumen(
      municipio: mun?["nombre"] as? String ?? "",
      colonia: nombre ?? "",
      alerta: alertas.first,
      agua: Agua(estado: estadoAgua, horario: horario, vuelve: agua["horaEstimada"] as? String),
      basura: basura,
      actualizado: ahora,
      sinConexion: mun == nil && cols.isEmpty)
  }

  static func dia(_ f: Date) -> String {
    let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: f)
    return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
  }
}

/// Valores de la API REST de Firestore → tipos de Swift
enum Valor {
  static func campos(_ f: [String: Any]) -> [String: Any] {
    f.compactMapValues { ($0 as? [String: Any]).flatMap(valor) }
  }

  static func valor(_ v: [String: Any]) -> Any? {
    if let s = v["stringValue"] as? String { return s }
    if let b = v["booleanValue"] as? Bool { return b }
    if let i = v["integerValue"] as? String { return Int(i) }
    if let d = v["doubleValue"] as? Double { return d }
    if let t = v["timestampValue"] as? String { return fecha(t) }
    if let m = v["mapValue"] as? [String: Any] { return campos(m["fields"] as? [String: Any] ?? [:]) }
    if let a = v["arrayValue"] as? [String: Any] {
      return (a["values"] as? [[String: Any]] ?? []).compactMap(valor)
    }
    return nil
  }

  static func fecha(_ s: String) -> Date? {
    let f = ISO8601DateFormatter()
    f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    if let d = f.date(from: s) { return d }
    f.formatOptions = [.withInternetDateTime]
    return f.date(from: s)
  }
}
