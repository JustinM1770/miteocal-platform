import { ETIQUETA_REPORTE, TIPOS_REPORTE, type TipoReporte, type UrgenciaReporte } from "./reportes-modelo";

/** Lo mínimo de un reporte que necesita el resumen. Sin nombre ni teléfono del vecino. */
export interface ReporteParaResumen {
  folio: string;
  tipo: TipoReporte;
  colonia: string;
  descripcion: string;
  estado: "recibido" | "en_proceso" | "resuelto";
  urgencia: UrgenciaReporte | null;
  creadoEn: Date;
  resueltoEn: Date | null;
}

export interface CifrasSemana {
  desde: string;
  hasta: string;
  total: number;
  resueltos: number;
  enProceso: number;
  sinAtender: number;
  urgentesAbiertos: number;
  /** Pendientes (no resueltos) con más de 3 días, de cualquier semana. */
  rezagados: number;
  horasMedianaResolucion: number | null;
  porTipo: { tipo: string; total: number }[];
  porColonia: { colonia: string; total: number }[];
  semanaAnterior: number;
}

const DIA = 24 * 60 * 60 * 1000;

function contar<T extends string>(valores: T[]): { clave: T; total: number }[] {
  const mapa = new Map<T, number>();
  for (const v of valores) mapa.set(v, (mapa.get(v) ?? 0) + 1);
  return [...mapa.entries()]
    .map(([clave, total]) => ({ clave, total }))
    .sort((a, b) => b.total - a.total || a.clave.localeCompare(b.clave, "es"));
}

function mediana(numeros: number[]): number | null {
  if (numeros.length === 0) return null;
  const orden = [...numeros].sort((a, b) => a - b);
  const mitad = Math.floor(orden.length / 2);
  return orden.length % 2 ? orden[mitad] : (orden[mitad - 1] + orden[mitad]) / 2;
}

/** Cifras exactas de los 7 días previos a `ahora`. La IA solo las redacta; nunca las calcula. */
export function cifrasDeLaSemana(reportes: ReporteParaResumen[], ahora: Date): CifrasSemana {
  const inicio = new Date(ahora.getTime() - 7 * DIA);
  const inicioAnterior = new Date(ahora.getTime() - 14 * DIA);
  const semana = reportes.filter((r) => r.creadoEn >= inicio && r.creadoEn <= ahora);
  const anterior = reportes.filter((r) => r.creadoEn >= inicioAnterior && r.creadoEn < inicio);

  const horas = semana
    .filter((r) => r.estado === "resuelto" && r.resueltoEn)
    .map((r) => (r.resueltoEn!.getTime() - r.creadoEn.getTime()) / (60 * 60 * 1000))
    .filter((h) => h >= 0);
  const med = mediana(horas);

  return {
    desde: inicio.toISOString().slice(0, 10),
    hasta: ahora.toISOString().slice(0, 10),
    total: semana.length,
    resueltos: semana.filter((r) => r.estado === "resuelto").length,
    enProceso: semana.filter((r) => r.estado === "en_proceso").length,
    sinAtender: semana.filter((r) => r.estado === "recibido").length,
    urgentesAbiertos: reportes.filter((r) => r.estado !== "resuelto" && r.urgencia === "alta").length,
    rezagados: reportes.filter((r) => r.estado !== "resuelto" && ahora.getTime() - r.creadoEn.getTime() > 3 * DIA).length,
    horasMedianaResolucion: med === null ? null : Math.round(med),
    porTipo: contar(semana.map((r) => r.tipo))
      .filter(({ clave }) => TIPOS_REPORTE.includes(clave))
      .map(({ clave, total }) => ({ tipo: ETIQUETA_REPORTE[clave], total })),
    porColonia: contar(semana.map((r) => r.colonia.trim() || "Sin colonia"))
      .slice(0, 8)
      .map(({ clave, total }) => ({ colonia: clave, total })),
    semanaAnterior: anterior.length,
  };
}

/** Muestras de texto para que la IA detecte temas; recortadas y sin datos personales. */
export function muestrasDeLaSemana(reportes: ReporteParaResumen[], ahora: Date, maximo = 60) {
  const inicio = new Date(ahora.getTime() - 7 * DIA);
  return reportes
    .filter((r) => r.creadoEn >= inicio && r.creadoEn <= ahora)
    .sort((a, b) => b.creadoEn.getTime() - a.creadoEn.getTime())
    .slice(0, maximo)
    .map((r) => ({
      folio: r.folio,
      tipo: ETIQUETA_REPORTE[r.tipo],
      colonia: r.colonia,
      estado: r.estado,
      urgencia: r.urgencia,
      descripcion: r.descripcion
        .replace(/\+?\d[\d\s-]{6,}\d/g, "[número]")
        .replace(/[\w.+-]+@[\w-]+\.[\w.]+/g, "[correo]")
        .replace(/\s+/g, " ")
        .trim()
        .slice(0, 240),
    }));
}
