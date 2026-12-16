import {
  collection, doc, getCountFromServer, getDoc, getDocs, limit, orderBy, query, serverTimestamp, Timestamp, where, writeBatch,
  type DocumentReference, type Firestore,
} from "firebase/firestore";
import { cuentaDePrueba, db, documento, firebaseListo } from "./firebase";
import { conectarEspejo, espejoDisponible, MUNICIPIO_ESPEJO } from "./espejo-demo";
import { actualizar, f, type Fecha } from "./almacen";
import { alcanceDe, aSlug } from "./config";
import { guardarComercio, type Comercio } from "./comercios";
import { publicar, registrar, type Publicacion } from "./datos";
import { MODULOS } from "./modulos";

/* ─── Propuestas de los vecinos ─────────────────────────────
   municipios/{id}/propuestas. El vecino manda desde la app una vacante, un
   clasificado, una esquela o su negocio; aquí se revisa y, si procede, se
   publica. El anuncio guarda `propuestaId` para que su autor lo pueda retirar
   desde la app (backend/firestore.rules).
   ───────────────────────────────────────────────────────── */

export type TipoPropuesta = "comercio" | "vacante" | "clasificado" | "esquela";
export type EstadoPropuesta = "pendiente" | "publicada" | "rechazada";

export interface Propuesta {
  id?: string;
  uid: string;
  tipo: TipoPropuesta;
  titulo: string;
  mensaje: string;
  datos: Record<string, string>;
  nombre: string;
  telefono: string;
  estado: EstadoPropuesta;
  creadoEn: Fecha;
  motivo?: string;
  publicacionId?: string;
  revisadoPor?: string;
  /** Cuenta de prueba: llegó de la app y vive en el Firebase real */
  real?: boolean;
}

export const ETIQUETA_PROPUESTA: Record<TipoPropuesta, string> = {
  comercio: "Negocio", vacante: "Vacante", clasificado: "Clasificado", esquela: "Esquela",
};
export const PRECIO_DESTACADO = 350;

/** Lo que quien revisa decide sobre un negocio */
export interface AltaComercio {
  categoria: string;
  /** AAAA-MM-DD: último día pagado. Vacío = sin destacar (aún no paga) */
  destacadoHasta: string;
  /** enlace a su tienda, si ya la tiene */
  tienda: string;
}

const hace = (h: number) => new Date(Date.now() - h * 3600_000);
const ejemplo = (x: Pick<Propuesta, "id" | "tipo" | "titulo" | "mensaje" | "datos" | "nombre"> & { horas: number }): Propuesta => {
  const { horas, ...resto } = x;
  return { ...resto, uid: "demo", telefono: "3460000000", estado: "pendiente", creadoEn: hace(horas) };
};
const demoPropuestas: Propuesta[] = firebaseListo ? [] : [
  ejemplo({ id: "prop-1", horas: 2, tipo: "comercio", titulo: "Panadería La Espiga", nombre: "Rosa M.", mensaje: "Pan artesanal y pasteles sobre pedido.",
    datos: { categoria: "Tiendas", direccion: "Allende 14, Centro", contacto: "3460000001", abre: "07:00", cierra: "21:00", plan: "destacado", qboard: "si" } }),
  ejemplo({ id: "prop-2", horas: 5, tipo: "vacante", titulo: "Ayudante de cocina", nombre: "Luis G.", mensaje: "Con ganas de aprender. Fines de semana.",
    datos: { negocio: "Fonda Doña Mary", categoria: "Medio tiempo", salario: "$1,800 a la semana", contacto: "3460000002" } }),
  ejemplo({ id: "prop-3", horas: 20, tipo: "clasificado", titulo: "Vendo refrigerador semi nuevo", nombre: "Marta R.", mensaje: "Dos puertas, dos años de uso.",
    datos: { categoria: "Otro", precio: "$4,200", contacto: "3460000003" } }),
];

/** Fecha corta AAAA-MM-DD a `n` meses de hoy, en hora local */
export function enMeses(n: number, desde = new Date()): string {
  const d = new Date(desde);
  const dia = d.getDate();
  d.setDate(1); d.setMonth(d.getMonth() + n);
  // 31 de enero + 1 mes = último de febrero, no 3 de marzo
  d.setDate(Math.min(dia, new Date(d.getFullYear(), d.getMonth() + 1, 0).getDate()));
  return d.toLocaleDateString("en-CA");
}

/** Propuesta → publicación del módulo que le toca, con su caducidad */
export function aPublicacion(p: Propuesta, autor: string, uid: string, ahora = new Date()): Omit<Publicacion, "municipioId" | "creadoEn"> {
  const horas = MODULOS.find((m) => m.tipo === p.tipo)?.caducaHoras ?? null;
  // `permiso` es para quien revisa, no para publicarlo
  const { permiso: _permiso, ...datos } = p.datos;
  void _permiso;
  return {
    tipo: p.tipo as Publicacion["tipo"], canal: "publico", colonia: null, estado: null, titulo: p.titulo, mensaje: p.mensaje,
    horaEstimada: null, publicarEn: ahora, caducaEn: horas ? new Date(+ahora + horas * 3600_000) : null,
    notificar: false, alcance: alcanceDe(null), autorNombre: autor, autorUid: uid, datos,
  };
}

/** Propuesta de negocio → ficha del directorio */
export function aComercio(p: Propuesta, alta: AltaComercio, hoy = new Date().toLocaleDateString("en-CA")): Comercio {
  const digitos = (p.datos.contacto ?? "").replace(/\D/g, "").slice(-10);
  return {
    nombre: p.titulo, categoria: alta.categoria, whatsapp: digitos ? `+52${digitos}` : "",
    destacado: Boolean(alta.destacadoHasta), ...(alta.destacadoHasta ? { destacadoHasta: alta.destacadoHasta } : {}),
    aceptaUsd: false, enviaFamilia: false, direccion: p.datos.direccion ?? "", descripcion: p.mensaje,
    abre: p.datos.abre ?? "09:00", cierra: p.datos.cierra ?? "20:00", dias: ["L", "M", "X", "J", "V", "S"], activo: true,
    ...(alta.tienda ? { qboard: { tienda: alta.tienda, desde: hoy } } : {}),
    ...(p.id ? { propuestaId: p.id } : {}),
  };
}

async function leerDe(raiz: DocumentReference, real: boolean, max: number): Promise<Propuesta[]> {
  const snap = await getDocs(query(collection(raiz, "propuestas"), orderBy("creadoEn", "desc"), limit(max)));
  return snap.docs.map((d) => ({ ...(d.data() as Propuesta), datos: d.data().datos ?? {}, id: d.id, ...(real ? { real } : {}) }));
}

export async function listarPropuestas(max = 200): Promise<Propuesta[]> {
  if (firebaseListo && db) return leerDe(documento("propuestas", "_").parent.parent!, false, max);
  let reales: Propuesta[] = [];
  if (cuentaDePrueba && espejoDisponible) {
    try {
      const { db: bd } = await conectarEspejo();
      reales = await leerDe(doc(bd, "municipios", MUNICIPIO_ESPEJO), true, max);
    } catch (e) { console.warn("No se pudieron leer las propuestas de la app", e); }
  }
  return [...reales, ...demoPropuestas].sort((a, b) => +f(b.creadoEn) - +f(a.creadoEn));
}

/** Cuántas esperan revisión (para el Escritorio) */
export async function propuestasPendientes(): Promise<number> {
  if (!firebaseListo || !db) return (await listarPropuestas()).filter((p) => p.estado === "pendiente").length;
  const snap = await getCountFromServer(query(documento("propuestas", "_").parent, where("estado", "==", "pendiente")));
  return snap.data().count;
}

interface Destino { bd: Firestore; raiz: DocumentReference; uid: string; municipio: string }

/** Dónde vive la propuesta: el municipio de la sesión o, en la cuenta de prueba, el real */
async function destino(p: Propuesta, uid: string): Promise<Destino | null> {
  if (firebaseListo && db) {
    const raiz = documento("propuestas", "_").parent.parent!;
    return { bd: db, raiz, uid, municipio: raiz.id };
  }
  if (!p.real) return null;
  const e = await conectarEspejo();
  return { bd: e.db, raiz: doc(e.db, "municipios", MUNICIPIO_ESPEJO), uid: e.uid, municipio: MUNICIPIO_ESPEJO };
}

/** Publica la propuesta: el anuncio, la respuesta al vecino y la bitácora van juntos o no va nada */
export async function aprobarPropuesta(p: Propuesta, autor: string, autorUid: string, alta?: AltaComercio): Promise<void> {
  if (p.tipo === "comercio" && !alta) throw new Error("Faltan los datos del negocio");
  const d = await destino(p, autorUid);
  const accion = `Publicó ${ETIQUETA_PROPUESTA[p.tipo].toLowerCase()} de un vecino`;

  if (!d) {
    if (p.tipo === "comercio") await guardarComercio(aComercio(p, alta!), autor);
    else await publicar(aPublicacion(p, autor, autorUid), { accion });
    await actualizar("propuestas", demoPropuestas, p.id!, { estado: "publicada", revisadoPor: autor });
    return;
  }

  const lote = writeBatch(d.bd);
  const ahora = serverTimestamp();
  let destinoId: string;
  if (p.tipo === "comercio") {
    // Otro negocio con el mismo nombre no se pisa
    const base = aSlug(p.titulo) || p.id!;
    const ocupado = (await getDoc(doc(d.raiz, "comercios", base))).exists();
    destinoId = ocupado ? `${base}-${p.id!.slice(0, 5).toLowerCase()}` : base;
    lote.set(doc(d.raiz, "comercios", destinoId), { ...aComercio(p, alta!), municipioId: d.municipio });
  } else {
    const ref = doc(collection(d.raiz, "publicaciones"));
    destinoId = ref.id;
    const pub = aPublicacion(p, autor, d.uid);
    lote.set(ref, {
      ...pub, municipioId: d.municipio, creadoEn: ahora, propuestaId: p.id,
      publicarEn: Timestamp.fromDate(f(pub.publicarEn)), caducaEn: pub.caducaEn ? Timestamp.fromDate(f(pub.caducaEn)) : null,
    });
  }
  lote.update(doc(d.raiz, "propuestas", p.id!), { estado: "publicada", publicacionId: destinoId, revisadoPor: autor, revisadoEn: ahora });
  lote.set(doc(collection(d.raiz, "auditoria")), { accion, detalle: p.titulo, canal: "publico", autorNombre: autor, autorUid: d.uid, creadoEn: ahora });
  await lote.commit();
}

export async function rechazarPropuesta(p: Propuesta, motivo: string, autor: string, autorUid: string): Promise<void> {
  const d = await destino(p, autorUid);
  const accion = `No publicó ${ETIQUETA_PROPUESTA[p.tipo].toLowerCase()} de un vecino`;
  if (!d) {
    await actualizar("propuestas", demoPropuestas, p.id!, { estado: "rechazada", motivo, revisadoPor: autor });
    await registrar(accion, p.titulo, "publico", autor);
    return;
  }
  const lote = writeBatch(d.bd);
  const ahora = serverTimestamp();
  lote.update(doc(d.raiz, "propuestas", p.id!), { estado: "rechazada", motivo, revisadoPor: autor, revisadoEn: ahora });
  lote.set(doc(collection(d.raiz, "auditoria")), { accion, detalle: `${p.titulo} · ${motivo}`, canal: "publico", autorNombre: autor, autorUid: d.uid, creadoEn: ahora });
  await lote.commit();
}
