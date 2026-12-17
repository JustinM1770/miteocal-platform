import {
  addDoc, collection, doc, getDocs, limit, orderBy, query, serverTimestamp, Timestamp, updateDoc,
  type DocumentReference,
} from "firebase/firestore";
import { cuentaDePrueba, db, documento, firebaseListo } from "./firebase";
import { conectarEspejo, espejoDisponible, MUNICIPIO_ESPEJO } from "./espejo-demo";
import { f, type Fecha } from "./almacen";
import { registrar } from "./datos";

/* ─── Encuestas ─────────────────────────────────────────────
   municipios/{id}/encuestas/{e} y sus votos en …/votos/{uid}: un voto por
   vecino (el id del voto es su uid; backend/firestore.rules). Solo el
   personal ve los votos; aquí se cuentan.
   ───────────────────────────────────────────────────────── */

export interface Encuesta {
  id?: string;
  pregunta: string;
  opciones: string[];
  /** null = todo el municipio */
  colonia: string | null;
  activa: boolean;
  cierraEn: Fecha | null;
  creadoEn: Fecha;
  autor: string;
  /** cuenta de prueba: vive en el Firebase real */
  real?: boolean;
}

export interface Resultado { total: number; porOpcion: number[]; porColonia: Record<string, number[]> }

export const MAX_OPCIONES = 6;

const hace = (dias: number) => new Date(Date.now() - dias * 86_400_000);
const demoEncuestas: Encuesta[] = [
  { id: "demo-calle", pregunta: "¿Qué calle rehabilitamos primero en 2027?", opciones: ["Hidalgo", "Morelos", "Zaragoza", "Juárez"],
    colonia: null, activa: true, cierraEn: new Date(Date.now() + 9 * 86_400_000), creadoEn: hace(5), autor: "Obras Públicas" },
  { id: "demo-feria", pregunta: "¿Qué día prefieres para el jaripeo de la feria?", opciones: ["Viernes", "Sábado", "Domingo"],
    colonia: null, activa: false, cierraEn: hace(20), creadoEn: hace(34), autor: "Comité de Feria" },
];
const demoVotos: Record<string, Resultado> = {
  "demo-calle": { total: 412, porOpcion: [168, 121, 74, 49], porColonia: {} },
  "demo-feria": { total: 958, porOpcion: [211, 563, 184], porColonia: {} },
};

/** Raíz del municipio en Firestore: el de la sesión o, en la cuenta de prueba, el real */
async function raiz(): Promise<{ r: DocumentReference; real: boolean } | null> {
  if (firebaseListo && db) return { r: documento("encuestas", "_").parent.parent!, real: false };
  if (cuentaDePrueba && espejoDisponible) {
    const { db: bd } = await conectarEspejo();
    return { r: doc(bd, "municipios", MUNICIPIO_ESPEJO), real: true };
  }
  return null;
}

export async function listarEncuestas(): Promise<Encuesta[]> {
  let reales: Encuesta[] = [];
  try {
    const x = await raiz();
    if (x) {
      const snap = await getDocs(query(collection(x.r, "encuestas"), orderBy("creadoEn", "desc"), limit(100)));
      reales = snap.docs.map((d) => ({ ...(d.data() as Encuesta), id: d.id, ...(x.real ? { real: true } : {}) }));
      if (!x.real) return reales;
    }
  } catch (e) { console.warn("No se pudieron leer las encuestas", e); }
  return [...reales, ...demoEncuestas].sort((a, b) => +f(b.creadoEn) - +f(a.creadoEn));
}

export async function crearEncuesta(e: Pick<Encuesta, "pregunta" | "opciones" | "colonia" | "cierraEn">, autor: string): Promise<void> {
  const datos = {
    pregunta: e.pregunta.trim(),
    opciones: e.opciones.map((o) => o.trim()).filter(Boolean).slice(0, MAX_OPCIONES),
    colonia: e.colonia || null,
    activa: true,
    cierraEn: e.cierraEn ? Timestamp.fromDate(f(e.cierraEn)) : null,
    creadoEn: serverTimestamp(),
    autor,
  };
  if (datos.opciones.length < 2) throw new Error("Pon al menos dos opciones.");
  const x = await raiz();
  if (x) await addDoc(collection(x.r, "encuestas"), datos);
  else demoEncuestas.unshift({ ...datos, id: `demo-${Date.now()}`, creadoEn: new Date(), cierraEn: e.cierraEn });
  await registrar("Creó una encuesta", datos.pregunta, "publico", autor);
}

export async function cerrarEncuesta(e: Encuesta, autor: string): Promise<void> {
  if (!e.id) return;
  const x = e.id.startsWith("demo-") ? null : await raiz();
  if (x) await updateDoc(doc(x.r, "encuestas", e.id), { activa: false });
  else { const d = demoEncuestas.find((y) => y.id === e.id); if (d) d.activa = false; }
  await registrar("Cerró una encuesta", e.pregunta, "publico", autor);
}

export async function resultados(e: Encuesta): Promise<Resultado> {
  const vacio = (): number[] => e.opciones.map(() => 0);
  if (!e.id) return { total: 0, porOpcion: vacio(), porColonia: {} };
  if (e.id.startsWith("demo-")) return demoVotos[e.id] ?? { total: 0, porOpcion: vacio(), porColonia: {} };
  const x = await raiz();
  if (!x) return { total: 0, porOpcion: vacio(), porColonia: {} };
  const snap = await getDocs(query(collection(x.r, "encuestas", e.id, "votos"), limit(10_000)));
  const r: Resultado = { total: 0, porOpcion: vacio(), porColonia: {} };
  for (const d of snap.docs) {
    const { opcion, colonia } = d.data() as { opcion: number; colonia?: string };
    if (typeof opcion !== "number" || opcion < 0 || opcion >= e.opciones.length) continue;
    r.total++;
    r.porOpcion[opcion]++;
    const c = colonia || "Sin colonia";
    (r.porColonia[c] ??= vacio())[opcion]++;
  }
  return r;
}

export const abierta = (e: Encuesta, ahora = Date.now()) => e.activa && (!e.cierraEn || +f(e.cierraEn) > ahora);
