"use client";

import { useCallback, useEffect, useState } from "react";
import { useAuth } from "@/lib/auth";
import Modal from "@/components/Modal";
import { Kpi } from "@/components/graficas";
import { haceTexto } from "@/lib/datos";
import { pesos } from "@/lib/almacen";
import { CATEGORIAS_COMERCIO } from "@/lib/comercios";
import { MODULOS } from "@/lib/modulos";
import {
  aprobarPropuesta, enMeses, ETIQUETA_PROPUESTA, listarPropuestas, PRECIO_DESTACADO, rechazarPropuesta,
  type AltaComercio, type EstadoPropuesta, type Propuesta, type TipoPropuesta,
} from "@/lib/propuestas";

const ESTADO: Record<EstadoPropuesta, [string, string]> = {
  pendiente: ["Por revisar", "naranja"], publicada: ["Publicada", "verde"], rechazada: ["No se publicó", "gris"],
};
const DATO: Record<string, string> = {
  negocio: "Negocio", categoria: "Categoría", salario: "Sueldo", precio: "Precio", direccion: "Dirección",
  fallecio: "Falleció el", lugar: "Lugar de la misa", fecha: "Fecha", hora: "Hora", abre: "Abre", cierra: "Cierra",
};
const REVISA: Record<TipoPropuesta, string> = {
  comercio: "Confirma por teléfono que el negocio existe y que quien lo manda es el dueño.",
  vacante: "Llama al contacto antes de publicar. No debe pedir dinero a quien se postula.",
  clasificado: "Revisa que no sea algo prohibido: armas, medicinas, animales silvestres o documentos.",
  esquela: "Confirma por teléfono con la familia. Una esquela falsa hace mucho daño.",
};
const MOTIVOS = ["No pudimos confirmar el teléfono.", "Faltan datos. Complétalos y vuelve a enviarla.", "No se permite este tipo de anuncio."];

export default function Propuestas() {
  const [lista, setLista] = useState<Propuesta[] | null>(null);
  const [filtro, setFiltro] = useState<EstadoPropuesta | "todas">("pendiente");
  const [sel, setSel] = useState<Propuesta | null>(null);
  const [error, setError] = useState(false);

  const cargar = useCallback(async () => {
    try { setLista([...(await listarPropuestas())]); setError(false); } catch { setError(true); }
  }, []);
  useEffect(() => {
    cargar();
    window.addEventListener("focus", cargar);
    return () => window.removeEventListener("focus", cargar);
  }, [cargar]);

  const todas = lista ?? [];
  const cuenta = (e: EstadoPropuesta | "todas") => (e === "todas" ? todas.length : todas.filter((p) => p.estado === e).length);
  const visibles = todas.filter((p) => filtro === "todas" || p.estado === filtro);
  const pidenPlan = todas.filter((p) => p.estado === "pendiente" && p.datos.plan === "destacado").length;

  return (
    <>
      <div className="row">
        <Kpi n={cuenta("pendiente")} t="Por revisar" s="Las mandaron los vecinos desde la app" onClick={() => setFiltro("pendiente")} />
        <Kpi n={cuenta("publicada")} t="Publicadas" s="Ya se ven en la app" onClick={() => setFiltro("publicada")} />
        <Kpi n={pidenPlan} t="Piden plan Destacado" s={`${pesos(PRECIO_DESTACADO)} al mes cada uno`} onClick={() => setFiltro("pendiente")} />
      </div>

      <div className="card col" style={{ gap: 0, paddingBottom: 8 }}>
        <div className="row" style={{ gap: 10, paddingBottom: 12, alignItems: "center" }}>
          <div className="seg grow">
            {(["pendiente", "publicada", "rechazada", "todas"] as const).map((x) => (
              <button key={x} type="button" className={filtro === x ? "on azul" : ""} onClick={() => setFiltro(x)}>
                {x === "todas" ? "Todas" : ESTADO[x][0]} · {cuenta(x)}
              </button>
            ))}
          </div>
          <button className="btn ghost" type="button" onClick={cargar}>Actualizar</button>
        </div>
        {error && <div className="banner" style={{ background: "var(--danger-soft)" }}>No se pudieron cargar las propuestas. Revisa la conexión y toca Actualizar.</div>}
        <table className="tabla">
          <thead><tr><th>PROPUESTA</th><th>TIPO</th><th>VECINO</th><th>LLEGÓ</th><th>ESTADO</th></tr></thead>
          <tbody>
            {lista === null && !error && <tr><td colSpan={5} className="muted">Cargando…</td></tr>}
            {lista !== null && visibles.length === 0 && <tr><td colSpan={5} className="muted">{filtro === "pendiente" ? "Nada por revisar." : "No hay propuestas en esta vista."}</td></tr>}
            {visibles.map((p) => (
              <tr key={p.id} className="click" onClick={() => setSel(p)}>
                <td><strong>{p.titulo}</strong>{p.datos.plan === "destacado" && <span className="tag azul" style={{ marginLeft: 8 }}>Plan Destacado</span>}
                  {p.mensaje && <div className="muted" style={{ fontSize: 11 }}>{p.mensaje.length > 80 ? `${p.mensaje.slice(0, 80)}…` : p.mensaje}</div>}</td>
                <td>{ETIQUETA_PROPUESTA[p.tipo]}</td>
                <td>{p.nombre}</td>
                <td className="muted" style={{ whiteSpace: "nowrap" }}>{haceTexto(p.creadoEn)}</td>
                <td><span className={`tag ${ESTADO[p.estado][1]}`}>{ESTADO[p.estado][0]}</span></td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>

      {sel && <Revision p={sel} onCerrar={() => setSel(null)} onListo={async () => { setSel(null); await cargar(); }} />}
    </>
  );
}

function Revision({ p, onCerrar, onListo }: { p: Propuesta; onCerrar: () => void; onListo: () => Promise<void> }) {
  const { sesion } = useAuth();
  const [alta, setAlta] = useState<AltaComercio>({ categoria: p.datos.categoria || CATEGORIAS_COMERCIO[0], destacadoHasta: "", tienda: "" });
  const [rechazando, setRechazando] = useState(false);
  const [motivo, setMotivo] = useState("");
  const [guardando, setGuardando] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const negocio = p.tipo === "comercio";
  const tiendaValida = !alta.tienda || /^https:\/\/(www\.)?qboard\.mx\//.test(alta.tienda);
  const horas = MODULOS.find((m) => m.tipo === p.tipo)?.caducaHoras;
  const tel = p.datos.contacto || p.telefono;

  async function correr(accion: () => Promise<void>) {
    setGuardando(true); setError(null);
    try { await accion(); await onListo(); } catch (e) {
      console.error(e);
      setError("No se pudo guardar. Puede que el vecino la haya retirado: cierra y toca Actualizar.");
      setGuardando(false);
    }
  }

  return (
    <Modal titulo={p.titulo} onCerrar={onCerrar} ancho={600}>
      <div className="col" style={{ gap: 14 }}>
        <span className="muted" style={{ fontSize: 13 }}>
          {ETIQUETA_PROPUESTA[p.tipo]} · la mandó {p.nombre} {haceTexto(p.creadoEn)} · <a href={`tel:+52${tel}`} style={{ fontWeight: 600 }}>{tel}</a>
        </span>
        {p.mensaje && <p style={{ margin: 0, whiteSpace: "pre-wrap" }}>{p.mensaje}</p>}
        <div className="grid2">
          {Object.entries(DATO).filter(([k]) => p.datos[k]).map(([k, t]) => (
            <div key={k} className="acard flat"><span className="s">{t}</span><span className="t" style={{ fontSize: 13 }}>{p.datos[k]}</span></div>
          ))}
        </div>

        {p.estado === "pendiente" && <div className="banner" style={{ background: "var(--warn-soft)" }}>{REVISA[p.tipo]}{p.tipo === "esquela" && p.datos.permiso === "si" ? " Quien la mandó declaró tener el permiso de la familia." : ""}</div>}

        {p.estado === "pendiente" && negocio && !rechazando && (
          <div className="col" style={{ gap: 12 }}>
            <div className="field"><label className="section-label">CATEGORÍA</label>
              <div className="seg">{CATEGORIAS_COMERCIO.map((x) => <button key={x} type="button" className={alta.categoria === x ? "on azul" : ""} onClick={() => setAlta({ ...alta, categoria: x })}>{x}</button>)}</div></div>
            <div className="row" style={{ alignItems: "center", gap: 14 }}>
              <div className="col grow" style={{ gap: 2 }}>
                <strong style={{ fontSize: 13 }}>Ya pagó el plan Destacado ({pesos(PRECIO_DESTACADO)} al mes)</strong>
                <span className="muted" style={{ fontSize: 12 }}>{p.datos.plan === "destacado" ? "Lo pidió en la app. " : "No lo pidió. "}El cobro se hace fuera del panel. Sin pago se publica en el directorio normal.</span>
              </div>
              <button type="button" className={`toggle${alta.destacadoHasta ? " on" : ""}`} aria-pressed={Boolean(alta.destacadoHasta)} aria-label="Ya pagó el plan Destacado"
                onClick={() => setAlta({ ...alta, destacadoHasta: alta.destacadoHasta ? "" : enMeses(1) })}><span className="knob" /></button>
            </div>
            {alta.destacadoHasta && (
              <div className="field" style={{ width: 200 }}><label className="section-label">PAGADO HASTA</label>
                <input className="input" type="date" min={new Date().toLocaleDateString("en-CA")} value={alta.destacadoHasta} onChange={(e) => setAlta({ ...alta, destacadoHasta: e.target.value })} /></div>
            )}
            <div className="field"><label className="section-label">TIENDA EN QBOARD.MX · OPCIONAL</label>
              <input className={`input${tiendaValida ? "" : " error"}`} value={alta.tienda} placeholder="https://qboard.mx/su-negocio" onChange={(e) => setAlta({ ...alta, tienda: e.target.value.trim() })} />
              <span className="muted" style={{ fontSize: 11 }}>{p.datos.qboard === "si" ? "Pidió su tienda y aceptó compartir su nombre y WhatsApp con qboard." : "No pidió tienda: no compartas sus datos con qboard."} La puedes agregar después en el directorio.</span></div>
          </div>
        )}

        {rechazando && (
          <div className="field"><label className="section-label" htmlFor="motivo">MOTIVO · LO LEE EL VECINO</label>
            <div className="row" style={{ gap: 6, flexWrap: "wrap" }}>{MOTIVOS.map((m) => <button key={m} type="button" className="chip" onClick={() => setMotivo(m)}>{m}</button>)}</div>
            <textarea id="motivo" className="textarea" maxLength={300} value={motivo} onChange={(e) => setMotivo(e.target.value)} /></div>
        )}

        {p.estado !== "pendiente" && <div className="banner" style={{ background: "var(--subtle)" }}>{ESTADO[p.estado][0]}{p.revisadoPor ? ` por ${p.revisadoPor}` : ""}{p.motivo ? `: ${p.motivo}` : ""}</div>}
        {error && <span role="alert" style={{ color: "var(--danger-t)", fontSize: 13 }}>{error}</span>}

        {p.estado === "pendiente" && (
          <div className="row" style={{ justifyContent: "space-between", alignItems: "center", gap: 10 }}>
            <span className="muted" style={{ fontSize: 12 }}>{!rechazando && horas ? `Se quita sola en ${Math.round(horas / 24)} días.` : ""}</span>
            <div className="row" style={{ gap: 10 }}>
              <button className="btn ghost" type="button" disabled={guardando} onClick={() => setRechazando(!rechazando)}>{rechazando ? "Regresar" : "No publicar"}</button>
              {rechazando
                ? <button className="btn primary" type="button" disabled={guardando || !motivo.trim()} onClick={() => correr(() => rechazarPropuesta(p, motivo.trim(), sesion!.nombre, sesion!.uid))}>{guardando ? "Enviando…" : "Responder al vecino"}</button>
                : <button className="btn primary" type="button" disabled={guardando || (negocio && !tiendaValida)} onClick={() => correr(() => aprobarPropuesta(p, sesion!.nombre, sesion!.uid, negocio ? alta : undefined))}>{guardando ? "Publicando…" : "Publicar en la app"}</button>}
            </div>
          </div>
        )}
      </div>
    </Modal>
  );
}
