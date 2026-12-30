import { getDocs, query, where, Timestamp } from "firebase/firestore";
import { coleccion, db, firebaseListo } from "./firebase";
import { colonias } from "./config";
import { publicacionesDeTipo, aFecha } from "./datos";

/* ─── Cuándo falta el agua ──────────────────────────────────
   Los pozos no tienen horario fijo. El patrón se aprende de lo que pasa:
     • sinAgua/{id}       un vecino tocó «No tengo agua» (app)
     • publicaciones      el personal publicó «Sin servicio»
   Cada evento cae en una casilla día × franja (hora del municipio, UTC−6).
   Una casilla cuenta SEMANAS distintas, no avisos: diez vecinos el mismo
   sábado pesan lo mismo que uno. Sin suficientes semanas no se dice nada.
   ───────────────────────────────────────────────────────── */

export const DIAS = ["Lunes", "Martes", "Miércoles", "Jueves", "Viernes", "Sábado", "Domingo"] as const;
export const FRANJAS = [
  { nombre: "Madrugada", desde: 0, hasta: 6 },
  { nombre: "Mañana", desde: 6, hasta: 12 },
  { nombre: "Tarde", desde: 12, hasta: 18 },
  { nombre: "Noche", desde: 18, hasta: 24 },
] as const;

/** Semanas que se miran hacia atrás */
export const SEMANAS = 8;
/** Mínimo de semanas con algún dato antes de hablar de patrón */
export const MIN_SEMANAS_CON_DATOS = 6;
/** Una casilla es patrón si se repite en al menos esta parte de las semanas con datos */
export const UMBRAL = 0.6;

export interface Evento { pozo: string; fecha: Date }

export interface PatronPozo {
  pozo: string;
  /** [día 0=lunes][franja] → semanas distintas con falla */
  semanas: number[][];
  semanasConDatos: number;
  /** Frase lista para mostrar, o null si no hay patrón claro */
  frase: string | null;
  /** «6 de las últimas 8 semanas» de la casilla más fuerte del patrón */
  veces: number;
}

const OFFSET_MS = 6 * 3600_000; // UTC−6, sin horario de verano

/** Día (0 = lunes), franja y semana (lunes de esa semana, AAAA-MM-DD) en hora del municipio */
export function casilla(f: Date): { dia: number; franja: number; semana: string } {
  const local = new Date(f.getTime() - OFFSET_MS);
  const dia = (local.getUTCDay() + 6) % 7;
  const h = local.getUTCHours();
  const franja = FRANJAS.findIndex((x) => h >= x.desde && h < x.hasta);
  const lunes = new Date(local.getTime() - dia * 86400_000);
  return { dia, franja, semana: lunes.toISOString().slice(0, 10) };
}

export function calcularPatrones(eventos: Evento[], ahora = new Date()): PatronPozo[] {
  const desde = ahora.getTime() - SEMANAS * 7 * 86400_000;
  const porPozo = new Map<string, { celdas: Set<string>[][]; semanas: Set<string> }>();
  for (const e of eventos) {
    if (!e.pozo || e.fecha.getTime() < desde || e.fecha.getTime() > ahora.getTime()) continue;
    const c = casilla(e.fecha);
    let p = porPozo.get(e.pozo);
    if (!p) {
      p = { celdas: DIAS.map(() => FRANJAS.map(() => new Set<string>())), semanas: new Set() };
      porPozo.set(e.pozo, p);
    }
    p.celdas[c.dia][c.franja].add(c.semana);
    p.semanas.add(c.semana);
  }
  return [...porPozo.entries()]
    .map(([pozo, p]) => {
      const semanas = p.celdas.map((fila) => fila.map((s) => s.size));
      const conDatos = p.semanas.size;
      const { frase, veces } = describir(semanas, conDatos);
      return { pozo, semanas, semanasConDatos: conDatos, frase, veces };
    })
    // Primero los que tienen patrón; luego por nombre
    .sort((a, b) => Number(!!b.frase) - Number(!!a.frase) || a.pozo.localeCompare(b.pozo, "es"));
}

/** «Los fines de semana en la tarde suele faltar agua», o null */
export function describir(semanas: number[][], conDatos: number): { frase: string | null; veces: number } {
  if (conDatos < MIN_SEMANAS_CON_DATOS) return { frase: null, veces: 0 };
  const minimo = Math.ceil(conDatos * UMBRAL);
  // Por franja, los días que la cumplen
  const grupos: { dias: number[]; franja: number; veces: number }[] = [];
  FRANJAS.forEach((_, f) => {
    const dias = DIAS.map((_, d) => d).filter((d) => semanas[d][f] >= minimo);
    if (dias.length) grupos.push({ dias, franja: f, veces: Math.max(...dias.map((d) => semanas[d][f])) });
  });
  if (!grupos.length) return { frase: null, veces: 0 };
  // La franja con más días; a igualdad, la que más se repite
  grupos.sort((a, b) => b.dias.length - a.dias.length || b.veces - a.veces);
  const g = grupos[0];
  const cuando = `${nombrarDias(g.dias)} ${enFranja(g.franja)}`;
  return { frase: `${cuando[0].toUpperCase()}${cuando.slice(1)} suele faltar agua`, veces: g.veces };
}

const PLURAL = ["los lunes", "los martes", "los miércoles", "los jueves", "los viernes", "los sábados", "los domingos"];

export function nombrarDias(dias: number[]): string {
  const k = [...dias].sort().join(",");
  if (k === "0,1,2,3,4,5,6") return "todos los días";
  if (k === "5,6") return "los fines de semana";
  if (k === "0,1,2,3,4") return "entre semana";
  if (k === "4,5,6") return "de viernes a domingo";
  const n = dias.map((d) => PLURAL[d]);
  return n.length === 1 ? n[0] : `${n.slice(0, -1).join(", ")} y ${n[n.length - 1].replace("los ", "")}`;
}

function enFranja(f: number): string {
  return ["en la madrugada", "en la mañana", "en la tarde", "en la noche"][f];
}

/* ─── Lectura ─────────────────────────────────────────────── */

/** Cómo se agrupa una colonia: por su pozo («Pozo El Salitre») o, si no
 *  tiene pozo dado de alta, por la colonia misma. Así nunca se pierde un aviso. */
function grupoDe(c: { nombre: string; pozo?: string }): string {
  return c.pozo ? `Pozo ${c.pozo}` : c.nombre;
}

/** Grupos de una colonia (por id o nombre); null = todo el municipio */
function gruposDe(colonia: string | null | undefined): string[] {
  const lista = colonias();
  if (!colonia) return [...new Set(lista.map(grupoDe))];
  const c = lista.find((x) => x.id === colonia || x.nombre === colonia);
  return [c ? grupoDe(c) : colonia];
}

export interface AvisoAhora { colonia: string; vecinos: number }

/** Eventos de las últimas semanas y los avisos de vecinos de la última hora, por colonia */
export async function cargarAgua(ahora = new Date()): Promise<{ eventos: Evento[]; ahora: AvisoAhora[] }> {
  if (!firebaseListo || !db) return demo(ahora);
  const desde = new Date(ahora.getTime() - SEMANAS * 7 * 86400_000);
  const [avisos, pubs] = await Promise.all([
    getDocs(query(coleccion("sinAgua"), where("creadoEn", ">=", Timestamp.fromDate(desde)))),
    publicacionesDeTipo("agua", 400),
  ]);
  const eventos: Evento[] = [];
  const recientes = new Map<string, number>();
  for (const d of avisos.docs) {
    const f = aFecha(d.get("creadoEn"));
    const colonia = d.get("colonia") as string;
    if (!f) continue;
    for (const pozo of gruposDe(colonia)) eventos.push({ pozo, fecha: f });
    if (!d.get("regresoEn") && ahora.getTime() - f.getTime() < 3600_000) {
      const nombre = colonias().find((c) => c.id === colonia)?.nombre ?? colonia;
      recientes.set(nombre, (recientes.get(nombre) ?? 0) + 1);
    }
  }
  for (const p of pubs) {
    if (p.estado !== "sin_servicio") continue;
    const f = aFecha(p.publicarEn as never);
    if (!f || f < desde) continue;
    for (const pozo of gruposDe(p.colonia)) eventos.push({ pozo, fecha: f });
  }
  return {
    eventos,
    ahora: [...recientes.entries()].map(([colonia, vecinos]) => ({ colonia, vecinos })).sort((a, b) => b.vecinos - a.vecinos),
  };
}

/** Modo demo: fallas simuladas los fines de semana en la tarde en un pozo */
function demo(ahora: Date): { eventos: Evento[]; ahora: AvisoAhora[] } {
  const pozos = [...new Set(colonias().map(grupoDe))].slice(0, 4);
  const eventos: Evento[] = [];
  const a = (semana: string, dia: number, hora: number) =>
    new Date(new Date(`${semana}T00:00:00-06:00`).getTime() + (dia * 24 + hora) * 3600_000);
  for (let s = 1; s <= SEMANAS; s++) {
    const semana = casilla(new Date(ahora.getTime() - s * 7 * 86400_000)).semana;
    pozos.forEach((pozo, i) => {
      // El primer pozo: sábado y domingo a las 15:00, en 6 de 8 semanas
      if (i === 0 && s % 4 !== 0) for (const dia of [5, 6]) eventos.push({ pozo, fecha: a(semana, dia, 15) });
      // Los demás: alguna falla suelta, sin patrón
      if (i > 0 && (s + i) % 3 === 0) eventos.push({ pozo, fecha: a(semana, (s + i) % 7, 8 + i) });
    });
  }
  const primera = colonias()[0]?.nombre;
  return { eventos, ahora: primera ? [{ colonia: primera, vecinos: 4 }] : [] };
}
