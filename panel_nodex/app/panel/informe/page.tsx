"use client";

import { useEffect, useMemo, useState } from "react";
import { Barras, Kpi, type Punto } from "@/components/graficas";
import { aFecha, ETIQUETA_REPORTE, listarReportes, publicacionesEntre, type Publicacion, type Reporte } from "@/lib/datos";
import { MODULOS } from "@/lib/modulos";
import { listarPropuestas, type Propuesta } from "@/lib/propuestas";
import { cfg } from "@/lib/config";

/* Informe mensual para el presidente municipal y el cabildo: qué pidieron
   los vecinos, qué tan rápido se atendió y qué se les informó. Se imprime
   o se guarda como PDF desde el navegador. */

const DIA = 86_400_000;
const mesActual = () => new Date().toLocaleDateString("en-CA").slice(0, 7);
const rango = (mes: string): [Date, Date] => {
  const [a, m] = mes.split("-").map(Number);
  return [new Date(a, m - 1, 1), new Date(a, m, 1)];
};
const nombreMes = (mes: string) => {
  const t = rango(mes)[0].toLocaleDateString("es-MX", { month: "long", year: "numeric" });
  return t.charAt(0).toUpperCase() + t.slice(1);
};

/** Horas desde que llegó hasta que se marcó resuelto (null si no se ha resuelto) */
function horasParaResolver(r: Reporte): number | null {
  const fin = r.historial.find((e) => e.estado === "resuelto");
  const a = aFecha(r.creadoEn), b = fin && aFecha(fin.fecha);
  return a && b ? Math.max(0, (+b - +a) / 3_600_000) : null;
}
const mediana = (l: number[]) => {
  if (!l.length) return null;
  const s = [...l].sort((a, b) => a - b), m = s.length >> 1;
  return s.length % 2 ? s[m] : (s[m - 1] + s[m]) / 2;
};
const duracion = (h: number | null) =>
  h === null ? "—" : h < 1 ? `${Math.round(h * 60)} min` : h < 48 ? `${Math.round(h)} h` : `${Math.round(h / 24)} días`;
const contar = <T,>(l: T[], clave: (x: T) => string, max = 8): Punto[] => {
  const m = new Map<string, number>();
  for (const x of l) m.set(clave(x), (m.get(clave(x)) ?? 0) + 1);
  return [...m.entries()].sort((a, b) => b[1] - a[1]).slice(0, max).map(([etiqueta, valor]) => ({ etiqueta, valor }));
};
const variacion = (hoy: number, antes: number) =>
  antes === 0 ? (hoy ? "Primer mes con datos" : "Sin cambios") : `${hoy >= antes ? "+" : ""}${Math.round(((hoy - antes) / antes) * 100)}% vs. mes anterior`;

export default function InformePagina() {
  const [mes, setMes] = useState(mesActual);
  const [reportes, setReportes] = useState<Reporte[] | null>(null);
  const [pubs, setPubs] = useState<Publicacion[] | null>(null);
  const [propuestas, setPropuestas] = useState<Propuesta[]>([]);
  const [error, setError] = useState(false);

  useEffect(() => {
    let vivo = true;
    setPubs(null); setError(false);
    const [desde, hasta] = rango(mes);
    Promise.all([
      listarReportes(1000),
      publicacionesEntre(desde, hasta),
      listarPropuestas(500).catch(() => [] as Propuesta[]),
    ]).then(([r, p, pr]) => {
      if (!vivo) return;
      setReportes(r); setPubs(p); setPropuestas(pr);
    }).catch(() => vivo && setError(true));
    return () => { vivo = false; };
  }, [mes]);

  const d = useMemo(() => {
    if (!reportes || !pubs) return null;
    const [desde, hasta] = rango(mes);
    const antesDesde = new Date(desde.getFullYear(), desde.getMonth() - 1, 1);
    const en = (v: Parameters<typeof aFecha>[0], a: Date, b: Date) => { const x = aFecha(v); return !!x && x >= a && x < b; };
    const delMes = reportes.filter((r) => en(r.creadoEn, desde, hasta));
    const antes = reportes.filter((r) => en(r.creadoEn, antesDesde, desde));
    const resueltos = delMes.filter((r) => r.estado === "resuelto");
    const tiempos = resueltos.map(horasParaResolver).filter((h): h is number => h !== null);
    const corte = Math.min(Date.now(), +hasta);
    const rezagados = delMes
      .filter((r) => r.estado !== "resuelto")
      .map((r) => ({ r, dias: Math.floor((corte - +(aFecha(r.creadoEn) ?? new Date())) / DIA) }))
      .filter((x) => x.dias >= 7)
      .sort((a, b) => b.dias - a.dias);
    const publicos = pubs.filter((p) => p.canal === "publico");
    const nombreTipo = (t: string) => (t === "agua" ? "Estado del agua" : MODULOS.find((m) => m.tipo === t)?.nombre ?? t);
    const propMes = propuestas.filter((p) => en(p.creadoEn, desde, hasta));
    return {
      delMes, antes, resueltos, rezagados, publicos, propMes,
      mediana: mediana(tiempos),
      porTipo: contar(delMes, (r) => ETIQUETA_REPORTE[r.tipo] ?? r.tipo),
      porColonia: contar(delMes, (r) => r.colonia || "Sin colonia"),
      porModulo: contar(publicos, (p) => nombreTipo(p.tipo)),
      alertas: publicos.filter((p) => p.tipo === "alerta"),
    };
  }, [reportes, pubs, propuestas, mes]);

  const pct = (a: number, b: number) => (b ? `${Math.round((a / b) * 100)}%` : "—");

  return (
    <div className="col informe" style={{ gap: 14 }}>
      <div className="row no-imprimir" style={{ gap: 10, alignItems: "center" }}>
        <input type="month" className="input" value={mes} max={mesActual()} onChange={(e) => e.target.value && setMes(e.target.value)} aria-label="Mes del informe" style={{ maxWidth: 200 }} />
        <span className="grow" />
        <button type="button" className="btn" onClick={() => window.print()} disabled={!d}>Imprimir o guardar PDF</button>
      </div>

      <div className="col" style={{ gap: 2 }}>
        <span className="section-label">Informe mensual · {cfg().nombre}</span>
        <h2 style={{ margin: 0 }}>{nombreMes(mes)}</h2>
      </div>

      {error && <div className="banner" style={{ background: "var(--danger-soft)" }}>No se pudo armar el informe. Revisa la conexión.</div>}
      {!d && !error && <div className="card muted">Armando el informe…</div>}

      {d && (
        <>
          <div className="row">
            <Kpi n={d.delMes.length} t="Reportes de vecinos" s={variacion(d.delMes.length, d.antes.length)} />
            <Kpi n={pct(d.resueltos.length, d.delMes.length)} t="Resueltos" s={`${d.resueltos.length} de ${d.delMes.length}`} />
            <Kpi n={duracion(d.mediana)} t="Tiempo para resolver" s="Mediana, de que llega a resuelto" />
            <Kpi n={d.publicos.length} t="Avisos a la población" s={d.alertas.length ? `${d.alertas.length} de Protección Civil` : "Publicados en la app"} />
          </div>

          <div className="grid2">
            <div className="card col" style={{ gap: 12 }}>
              <strong>Qué reportaron</strong>
              {d.porTipo.length ? <Barras datos={d.porTipo} titulo="Reportes por tipo" /> : <span className="muted">Sin reportes este mes.</span>}
            </div>
            <div className="card col" style={{ gap: 12 }}>
              <strong>Dónde</strong>
              {d.porColonia.length ? <Barras datos={d.porColonia} titulo="Reportes por colonia" /> : <span className="muted">Sin reportes este mes.</span>}
            </div>
            <div className="card col" style={{ gap: 12 }}>
              <strong>Qué se informó</strong>
              {d.porModulo.length ? <Barras datos={d.porModulo} titulo="Avisos por módulo" /> : <span className="muted">No se publicó nada este mes.</span>}
            </div>
            <div className="card col" style={{ gap: 8 }}>
              <strong>Lo que propusieron los vecinos</strong>
              <span>{d.propMes.length} anuncios recibidos · {d.propMes.filter((p) => p.estado === "publicada").length} publicados · {d.propMes.filter((p) => p.estado === "rechazada").length} no procedieron</span>
              <span className="muted" style={{ fontSize: 12 }}>Vacantes, clasificados, esquelas y negocios enviados desde la app.</span>
            </div>
          </div>

          <div className="card col" style={{ gap: 0 }}>
            <strong style={{ paddingBottom: 10 }}>Pendientes con más de 7 días</strong>
            <table className="tabla">
              <thead><tr><th>FOLIO</th><th>TIPO</th><th>COLONIA</th><th>ESTADO</th><th>DÍAS</th></tr></thead>
              <tbody>
                {d.rezagados.length === 0 && <tr><td colSpan={5} className="muted">Ninguno. Todo lo de este mes se atendió en menos de una semana o ya está resuelto.</td></tr>}
                {d.rezagados.slice(0, 25).map(({ r, dias }) => (
                  <tr key={r.id ?? r.folio}>
                    <td><strong>{r.folio}</strong></td>
                    <td>{ETIQUETA_REPORTE[r.tipo] ?? r.tipo}</td>
                    <td>{r.colonia}</td>
                    <td><span className={`tag ${r.estado === "en_proceso" ? "azul" : "naranja"}`}>{r.estado === "en_proceso" ? "En proceso" : "Recibido"}</span></td>
                    <td>{dias}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>

          <span className="muted" style={{ fontSize: 11 }}>
            Generado el {new Date().toLocaleString("es-MX", { dateStyle: "long", timeStyle: "short" })} desde el panel Nodex. Las cifras salen de lo registrado en la plataforma.
          </span>
        </>
      )}
    </div>
  );
}
