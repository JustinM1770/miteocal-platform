"use client";

import { useMemo, useState } from "react";
import { auth, firebaseListo } from "@/lib/firebase";
import { f } from "@/lib/almacen";
import type { Reporte } from "@/lib/datos";
import { cifrasDeLaSemana, muestrasDeLaSemana, type ReporteParaResumen } from "@/lib/resumen-semanal";
import type { ResumenSemanal as Resumen } from "@/app/api/reportes/resumen/route";

export function paraResumen(r: Reporte): ReporteParaResumen {
  const resuelto = [...r.historial].reverse().find((h) => h.estado === "resuelto");
  return {
    folio: r.folio,
    tipo: r.clasificacionFinal?.tipo ?? r.tipo,
    colonia: r.colonia,
    descripcion: r.descripcion,
    estado: r.estado,
    urgencia: r.clasificacionFinal?.urgencia ?? r.clasificacionIASugerida?.urgencia ?? null,
    creadoEn: f(r.creadoEn),
    resueltoEn: r.estado === "resuelto" && resuelto ? f(resuelto.fecha) : null,
  };
}

function Cifra({ valor, texto }: { valor: string | number; texto: string }) {
  return (
    <div className="col" style={{ gap: 2, minWidth: 92 }}>
      <strong style={{ fontSize: 22 }}>{valor}</strong>
      <span className="muted" style={{ fontSize: 12 }}>{texto}</span>
    </div>
  );
}

export default function ResumenSemanal({ reportes, onAbrirFolio }: { reportes: Reporte[]; onAbrirFolio: (folio: string) => void }) {
  const [ahora] = useState(() => new Date());
  const base = useMemo(() => reportes.map(paraResumen), [reportes]);
  const cifras = useMemo(() => cifrasDeLaSemana(base, ahora), [base, ahora]);
  const [estado, setEstado] = useState<"listo" | "generando" | "error">("listo");
  const [error, setError] = useState("");
  const [resumen, setResumen] = useState<Resumen | null>(null);
  const [abierto, setAbierto] = useState(false);

  const cambio = cifras.total - cifras.semanaAnterior;

  async function generar() {
    const usuario = auth?.currentUser;
    if (!usuario) return;
    setEstado("generando");
    setError("");
    try {
      const token = await usuario.getIdToken();
      const respuesta = await fetch("/api/reportes/resumen", {
        method: "POST",
        headers: { "content-type": "application/json", authorization: `Bearer ${token}` },
        body: JSON.stringify({ cifras, muestras: muestrasDeLaSemana(base, ahora) }),
      });
      const body: unknown = await respuesta.json();
      if (!respuesta.ok || typeof body !== "object" || body === null || !("resumen" in body)) {
        const mensaje = typeof body === "object" && body !== null && "error" in body && typeof body.error === "string"
          ? body.error : "No se pudo generar el resumen.";
        throw new Error(mensaje);
      }
      setResumen(body.resumen as Resumen);
      setEstado("listo");
    } catch (e) {
      setError(e instanceof Error ? e.message : "No se pudo generar el resumen.");
      setEstado("error");
    }
  }

  return (
    <div className="card col" style={{ gap: 12 }}>
      <div className="row" style={{ justifyContent: "space-between", alignItems: "center", gap: 10 }}>
        <div className="col" style={{ gap: 2 }}>
          <h3 className="h3">Resumen de la semana</h3>
          <span className="muted" style={{ fontSize: 12 }}>Del {cifras.desde} al {cifras.hasta}. Las cifras se calculan aquí; la IA solo las redacta.</span>
        </div>
        <button className="btn ghost" type="button" onClick={() => setAbierto(!abierto)}>{abierto ? "Ocultar" : "Ver resumen"}</button>
      </div>
      {abierto && (
        <>
          <div className="row" style={{ gap: 18, flexWrap: "wrap" }}>
            <Cifra valor={cifras.total} texto={`reportes (${cambio >= 0 ? "+" : ""}${cambio} vs. semana anterior)`} />
            <Cifra valor={cifras.resueltos} texto="resueltos" />
            <Cifra valor={cifras.enProceso} texto="en proceso" />
            <Cifra valor={cifras.sinAtender} texto="sin atender" />
            <Cifra valor={cifras.rezagados} texto="pendientes con más de 3 días" />
            <Cifra valor={cifras.urgentesAbiertos} texto="urgentes abiertos" />
            <Cifra valor={cifras.horasMedianaResolucion === null ? "—" : `${cifras.horasMedianaResolucion} h`} texto="tiempo típico de solución" />
          </div>
          {cifras.total > 0 && (
            <span className="muted" style={{ fontSize: 12 }}>
              Por tipo: {cifras.porTipo.map((t) => `${t.tipo} ${t.total}`).join(" · ")}
              {" — "}Colonias con más reportes: {cifras.porColonia.slice(0, 4).map((c) => `${c.colonia} ${c.total}`).join(" · ")}
            </span>
          )}
          {resumen ? (
            <div className="acard flat col" style={{ gap: 8 }}>
              <strong>{resumen.titular}</strong>
              <p style={{ margin: 0 }}>{resumen.resumen}</p>
              {resumen.puntos.length > 0 && <ul style={{ margin: 0, paddingLeft: 18 }}>{resumen.puntos.map((p, i) => <li key={i}>{p}</li>)}</ul>}
              {resumen.atencion.length > 0 && (
                <div className="col" style={{ gap: 4 }}>
                  <span className="section-label">PARA REVISAR</span>
                  {resumen.atencion.map((a) => (
                    <button key={a.folio} type="button" className="list-row"
                      style={{ border: "none", background: "var(--subtle)", textAlign: "left", width: "100%", padding: 8, borderRadius: 8 }}
                      onClick={() => onAbrirFolio(a.folio)}>
                      <strong style={{ fontSize: 12 }}>{a.folio}</strong>
                      <span className="muted" style={{ fontSize: 12 }}>{a.motivo}</span>
                    </button>
                  ))}
                </div>
              )}
              {resumen.recomendaciones.length > 0 && (
                <div className="col" style={{ gap: 4 }}>
                  <span className="section-label">PARA LA PRÓXIMA SEMANA</span>
                  <ul style={{ margin: 0, paddingLeft: 18 }}>{resumen.recomendaciones.map((r, i) => <li key={i}>{r}</li>)}</ul>
                </div>
              )}
              <span className="muted" style={{ fontSize: 11 }}>Redactado con IA a partir de las cifras de arriba. Revísalo antes de compartirlo.</span>
            </div>
          ) : !firebaseListo ? (
            <span className="muted" style={{ fontSize: 12 }}>La redacción con IA requiere Firebase y la llave de Anthropic en el servidor. Las cifras sí están disponibles.</span>
          ) : cifras.total === 0 ? (
            <span className="muted" style={{ fontSize: 12 }}>No hubo reportes en los últimos 7 días.</span>
          ) : null}
          {estado === "error" && <span role="alert" style={{ fontSize: 13 }}>{error}</span>}
          {firebaseListo && cifras.total > 0 && (
            <button className="btn primary" type="button" disabled={estado === "generando"} onClick={() => void generar()}>
              {estado === "generando" ? "Redactando…" : resumen ? "Volver a redactar" : "Redactar resumen para presidencia"}
            </button>
          )}
        </>
      )}
    </div>
  );
}
