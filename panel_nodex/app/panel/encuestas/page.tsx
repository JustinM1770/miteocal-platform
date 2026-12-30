"use client";

import { useCallback, useEffect, useState } from "react";
import { useAuth } from "@/lib/auth";
import Modal from "@/components/Modal";
import { Barras, Kpi } from "@/components/graficas";
import { cfg, enVeda } from "@/lib/config";
import { haceTexto } from "@/lib/datos";
import { f } from "@/lib/almacen";
import {
  abierta, cerrarEncuesta, crearEncuesta, listarEncuestas, MAX_OPCIONES, resultados,
  type Encuesta, type Resultado,
} from "@/lib/encuestas";

/* Consulta a los vecinos: una pregunta, de 2 a 6 opciones, un voto por
   teléfono. Sale en la app (Inicio) mientras esté abierta. */

export default function EncuestasPagina() {
  const [lista, setLista] = useState<Encuesta[] | null>(null);
  const [error, setError] = useState(false);
  const [nueva, setNueva] = useState(false);
  const [sel, setSel] = useState<Encuesta | null>(null);

  const cargar = useCallback(async () => {
    setError(false);
    try { setLista(await listarEncuestas()); } catch { setError(true); }
  }, []);
  useEffect(() => { cargar(); }, [cargar]);

  const todas = lista ?? [];
  const abiertas = todas.filter((e) => abierta(e));

  return (
    <>
      <div className="row">
        <Kpi n={abiertas.length} t="Abiertas" s="Se ven en la app ahora" />
        <Kpi n={todas.length - abiertas.length} t="Cerradas" s="Con resultados guardados" />
      </div>

      <div className="card col" style={{ gap: 0, paddingBottom: 8 }}>
        <div className="row" style={{ gap: 10, paddingBottom: 12, alignItems: "center" }}>
          <strong className="grow">Encuestas</strong>
          <button className="btn ghost" type="button" onClick={cargar}>Actualizar</button>
          <button className="btn" type="button" onClick={() => setNueva(true)} disabled={enVeda()}
            title={enVeda() ? "En veda electoral no se abren encuestas" : undefined}>Nueva encuesta</button>
        </div>
        {enVeda() && <div className="banner">Veda electoral: no se pueden abrir encuestas y la app no muestra las abiertas.</div>}
        {error && <div className="banner" style={{ background: "var(--danger-soft)" }}>No se pudieron cargar. Revisa la conexión.</div>}
        <table className="tabla">
          <thead><tr><th>PREGUNTA</th><th>PARA</th><th>CREADA</th><th>CIERRA</th><th>ESTADO</th></tr></thead>
          <tbody>
            {lista === null && !error && <tr><td colSpan={5} className="muted">Cargando…</td></tr>}
            {lista !== null && todas.length === 0 && <tr><td colSpan={5} className="muted">Aún no hay encuestas.</td></tr>}
            {todas.map((e) => (
              <tr key={e.id} className="click" onClick={() => setSel(e)}>
                <td><strong>{e.pregunta}</strong><div className="muted" style={{ fontSize: 11 }}>{e.opciones.join(" · ")}</div></td>
                <td>{e.colonia ?? "Todo el municipio"}</td>
                <td className="muted" style={{ whiteSpace: "nowrap" }}>{haceTexto(e.creadoEn as Date)}</td>
                <td className="muted" style={{ whiteSpace: "nowrap" }}>{e.cierraEn ? f(e.cierraEn).toLocaleDateString("es-MX", { day: "numeric", month: "short" }) : "Sin fecha"}</td>
                <td><span className={`tag ${abierta(e) ? "verde" : "gris"}`}>{abierta(e) ? "Abierta" : "Cerrada"}</span></td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>

      {nueva && <Nueva onCerrar={() => setNueva(false)} onListo={async () => { setNueva(false); await cargar(); }} />}
      {sel && <Detalle e={sel} onCerrar={() => setSel(null)} onListo={async () => { setSel(null); await cargar(); }} />}
    </>
  );
}

function Nueva({ onCerrar, onListo }: { onCerrar: () => void; onListo: () => void }) {
  const { sesion } = useAuth();
  const [pregunta, setPregunta] = useState("");
  const [opciones, setOpciones] = useState(["", ""]);
  const [colonia, setColonia] = useState("");
  const [cierra, setCierra] = useState("");
  const [enviando, setEnviando] = useState(false);
  const [falta, setFalta] = useState("");
  const llenas = opciones.map((o) => o.trim()).filter(Boolean);

  const guardar = async () => {
    if (pregunta.trim().length < 5) return setFalta("Escribe la pregunta.");
    if (llenas.length < 2) return setFalta("Pon al menos dos opciones.");
    setEnviando(true);
    try {
      await crearEncuesta({ pregunta, opciones: llenas, colonia: colonia || null, cierraEn: cierra ? new Date(`${cierra}T23:59:00`) : null }, sesion?.nombre ?? "Panel");
      onListo();
    } catch (e) {
      setFalta(e instanceof Error ? e.message : "No se pudo guardar.");
      setEnviando(false);
    }
  };

  return (
    <Modal titulo="Nueva encuesta" onCerrar={onCerrar}>
      <div className="col" style={{ gap: 14 }}>
        <div className="field"><label className="section-label">PREGUNTA</label>
          <input className="input" value={pregunta} maxLength={140} placeholder="¿Qué calle rehabilitamos primero?" onChange={(e) => setPregunta(e.target.value)} /></div>
        <div className="field"><label className="section-label">OPCIONES</label>
          {opciones.map((o, i) => (
            <div key={i} className="row" style={{ gap: 8 }}>
              <input className="input grow" value={o} maxLength={60} placeholder={`Opción ${i + 1}`} onChange={(e) => setOpciones(opciones.map((x, j) => (j === i ? e.target.value : x)))} />
              {opciones.length > 2 && <button type="button" className="btn ghost" onClick={() => setOpciones(opciones.filter((_, j) => j !== i))} aria-label={`Quitar opción ${i + 1}`}>Quitar</button>}
            </div>
          ))}
          {opciones.length < MAX_OPCIONES && <button type="button" className="btn ghost" style={{ alignSelf: "flex-start" }} onClick={() => setOpciones([...opciones, ""])}>Agregar opción</button>}
        </div>
        <div className="grid2">
          <div className="field"><label className="section-label">PARA</label>
            <select className="input" value={colonia} onChange={(e) => setColonia(e.target.value)}>
              <option value="">Todo el municipio</option>
              {cfg().colonias.map((c) => <option key={c.id} value={c.nombre}>{c.nombre}</option>)}
            </select></div>
          <div className="field"><label className="section-label">CIERRA · OPCIONAL</label>
            <input className="input" type="date" min={new Date().toLocaleDateString("en-CA")} value={cierra} onChange={(e) => setCierra(e.target.value)} /></div>
        </div>
        <span className="muted" style={{ fontSize: 12 }}>Un voto por teléfono. Los votos son anónimos para el vecino; el personal ve el total y por colonia.</span>
        {falta && <div className="banner" style={{ background: "var(--warn-soft)" }}>{falta}</div>}
        <div className="row" style={{ gap: 10, justifyContent: "flex-end" }}>
          <button type="button" className="btn ghost" onClick={onCerrar}>Cancelar</button>
          <button type="button" className="btn" onClick={guardar} disabled={enviando}>{enviando ? "Publicando…" : "Publicar encuesta"}</button>
        </div>
      </div>
    </Modal>
  );
}

function Detalle({ e, onCerrar, onListo }: { e: Encuesta; onCerrar: () => void; onListo: () => void }) {
  const { sesion } = useAuth();
  const [r, setR] = useState<Resultado | null>(null);
  const [cerrando, setCerrando] = useState(false);
  useEffect(() => { resultados(e).then(setR).catch(() => setR({ total: 0, porOpcion: e.opciones.map(() => 0), porColonia: {} })); }, [e]);
  const pct = (n: number) => (r?.total ? Math.round((n / r.total) * 100) : 0);
  const colonias = Object.entries(r?.porColonia ?? {}).sort((a, b) => b[1].reduce((s, n) => s + n, 0) - a[1].reduce((s, n) => s + n, 0)).slice(0, 8);

  return (
    <Modal titulo={e.pregunta} onCerrar={onCerrar} ancho={620}>
      <div className="col" style={{ gap: 14 }}>
        <span className="muted" style={{ fontSize: 13 }}>
          {e.colonia ?? "Todo el municipio"} · {abierta(e) ? "abierta" : "cerrada"} · {r ? `${r.total} votos` : "contando…"}
        </span>
        {r && <Barras datos={e.opciones.map((o, i) => ({ etiqueta: o, valor: r.porOpcion[i] ?? 0, detalle: `${pct(r.porOpcion[i] ?? 0)}%` }))} titulo="Resultados" formato={(n) => `${n} · ${pct(n)}%`} />}
        {colonias.length > 1 && (
          <table className="tabla">
            <thead><tr><th>COLONIA</th>{e.opciones.map((o) => <th key={o}>{o.toUpperCase()}</th>)}</tr></thead>
            <tbody>{colonias.map(([c, v]) => <tr key={c}><td>{c}</td>{v.map((n, i) => <td key={i}>{n}</td>)}</tr>)}</tbody>
          </table>
        )}
        <div className="row" style={{ gap: 10, justifyContent: "flex-end" }}>
          {e.real && <span className="tag azul" style={{ alignSelf: "center" }}>Votos reales de la app</span>}
          <span className="grow" />
          {abierta(e) && (
            <button type="button" className="btn ghost" disabled={cerrando}
              onClick={async () => { setCerrando(true); await cerrarEncuesta(e, sesion?.nombre ?? "Panel"); onListo(); }}>
              {cerrando ? "Cerrando…" : "Cerrar encuesta"}
            </button>
          )}
        </div>
      </div>
    </Modal>
  );
}
