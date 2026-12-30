"use client";

import { useEffect, useState } from "react";
import { DIAS, FRANJAS, SEMANAS, MIN_SEMANAS_CON_DATOS, calcularPatrones, cargarAgua, type AvisoAhora, type PatronPozo } from "@/lib/agua-patrones";

/** Avisos de «No tengo agua» de la última hora y, por pozo, cuándo suele faltar */
export default function PatronesAgua() {
  const [datos, setDatos] = useState<{ patrones: PatronPozo[]; ahora: AvisoAhora[] } | null>(null);
  const [error, setError] = useState(false);

  useEffect(() => {
    cargarAgua()
      .then(({ eventos, ahora }) => setDatos({ patrones: calcularPatrones(eventos), ahora }))
      .catch(() => setError(true));
  }, []);

  if (error) return <div className="card"><span className="muted" style={{ fontSize: 13 }}>No se pudieron cargar los avisos de agua.</span></div>;
  if (!datos) return null;

  return (
    <>
      {datos.ahora.length > 0 && (
        <div className="banner" style={{ background: "var(--danger-soft)" }}>
          <div className="col" style={{ gap: 2 }}>
            <strong style={{ color: "var(--danger)" }}>Vecinos sin agua en la última hora</strong>
            <span className="muted" style={{ fontSize: 13 }}>
              {datos.ahora.map((a) => `${a.colonia}: ${a.vecinos} vecino${a.vecinos === 1 ? "" : "s"}`).join(" · ")}. Si se confirma, publica «Sin servicio».
            </span>
          </div>
        </div>
      )}

      <div className="card col" style={{ gap: 16 }}>
        <div className="col" style={{ gap: 2 }}>
          <h3 className="h3">Cuándo falta el agua</h3>
          <span className="muted" style={{ fontSize: 12 }}>
            Últimas {SEMANAS} semanas, por pozo (o por colonia si no tiene pozo dado de alta). Cuenta las semanas en que faltó (avisos de vecinos y «Sin servicio» publicado), no el número de avisos.
          </span>
        </div>
        {datos.patrones.length === 0 && <span className="muted" style={{ fontSize: 13 }}>Todavía no hay avisos ni cortes registrados.</span>}
        {datos.patrones.map((p) => <Pozo key={p.pozo} p={p} />)}
      </div>
    </>
  );
}

function Pozo({ p }: { p: PatronPozo }) {
  const max = Math.max(1, p.semanasConDatos);
  return (
    <div className="col" style={{ gap: 8, borderTop: "1px solid var(--border)", paddingTop: 14 }}>
      <div className="row" style={{ justifyContent: "space-between", alignItems: "baseline", gap: 10 }}>
        <strong>{p.pozo}</strong>
        <span className="muted" style={{ fontSize: 12 }}>{p.semanasConDatos} de {SEMANAS} semanas con datos</span>
      </div>
      <span style={{ fontSize: 13, color: p.frase ? "var(--brand)" : "var(--sec)", fontWeight: p.frase ? 600 : 400 }}>
        {p.frase
          ? `${p.frase} (${p.veces} de las últimas ${p.semanasConDatos} semanas con datos).`
          : p.semanasConDatos < MIN_SEMANAS_CON_DATOS
            ? `Aún no hay datos suficientes: se necesitan al menos ${MIN_SEMANAS_CON_DATOS} semanas.`
            : "Sin patrón claro: las fallas no se repiten en el mismo día y hora."}
      </span>
      <table style={{ borderCollapse: "separate", borderSpacing: 3, fontSize: 11 }}>
        <thead>
          <tr><th />{DIAS.map((d) => <th key={d} className="muted" style={{ fontWeight: 500 }}>{d.slice(0, 2)}</th>)}</tr>
        </thead>
        <tbody>
          {FRANJAS.map((f, j) => (
            <tr key={f.nombre}>
              <td className="muted" style={{ paddingRight: 8, whiteSpace: "nowrap" }}>{f.nombre} <span style={{ opacity: 0.6 }}>{f.desde}–{f.hasta}h</span></td>
              {DIAS.map((d, i) => {
                const n = p.semanas[i][j];
                return (
                  <td key={d} title={`${d} ${f.nombre.toLowerCase()}: ${n} semana${n === 1 ? "" : "s"}`}
                    style={{ width: 34, height: 22, borderRadius: 5, textAlign: "center", color: n / max > 0.5 ? "#fff" : "var(--sec)",
                      background: n === 0 ? "var(--subtle)" : `rgba(28, 153, 215, ${0.18 + 0.82 * (n / max)})` }}>
                    {n || ""}
                  </td>
                );
              })}
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}
