"use client";

import { useCallback, useEffect, useRef, useState } from "react";
import { flushSync } from "react-dom";
import Icono, { type NombreIcono } from "@/components/Icono";
import { aplicarApariencia, useApariencia, type Apariencia } from "@/lib/tema";

/* Selector de apariencia al estilo Revolut: el botón del sol se expande hasta
   volverse la tarjeta de opciones (View Transitions) y el sol gira hasta
   convertirse en la X de cerrar. Al cerrar, la tarjeta se encoge de vuelta
   en el botón. Sin soporte del navegador, solo abre y cierra. */

const OPCIONES: { valor: Apariencia; nombre: string; detalle: string; icono: NombreIcono }[] = [
  { valor: "claro", nombre: "Claro", detalle: "Fondo claro siempre", icono: "sol" },
  { valor: "oscuro", nombre: "Oscuro", detalle: "Fondo oscuro siempre", icono: "luna" },
  { valor: "auto", nombre: "Automático", detalle: "Igual que tu equipo", icono: "pantalla" },
];

type DocumentoConTransicion = Document & {
  startViewTransition?: (cambio: () => void) => { finished: Promise<void> };
};

/** Corre el cambio dentro de una View Transition si el navegador la soporta */
function conTransicion(cambio: () => void, clase?: string) {
  const doc = document as DocumentoConTransicion;
  const reducido = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
  if (!doc.startViewTransition || reducido) { cambio(); return; }
  const html = document.documentElement;
  if (clase) html.classList.add(clase);
  const t = doc.startViewTransition(() => flushSync(cambio));
  t.finished.finally(() => { if (clase) html.classList.remove(clase); });
}

export default function SelectorTema() {
  const [abierto, setAbierto] = useState(false);
  const apariencia = useApariencia();
  const caja = useRef<HTMLDivElement>(null);
  const boton = useRef<HTMLButtonElement>(null);
  const cerrarBtn = useRef<HTMLButtonElement>(null);

  const cambiar = useCallback((v: boolean) => conTransicion(() => setAbierto(v), "vt-tema"), []);

  // Al cerrar, el foco regresa al botón del sol
  const estabaAbierto = useRef(false);
  useEffect(() => {
    if (estabaAbierto.current && !abierto) boton.current?.focus({ preventScroll: true });
    estabaAbierto.current = abierto;
  }, [abierto]);

  useEffect(() => {
    if (!abierto) return;
    cerrarBtn.current?.focus();
    const fuera = (e: PointerEvent) => { if (!caja.current?.contains(e.target as Node)) cambiar(false); };
    const tecla = (e: KeyboardEvent) => { if (e.key === "Escape") { cambiar(false); } };
    document.addEventListener("pointerdown", fuera);
    document.addEventListener("keydown", tecla);
    return () => {
      document.removeEventListener("pointerdown", fuera);
      document.removeEventListener("keydown", tecla);
    };
  }, [abierto, cambiar]);

  // El cambio de modo también se funde suave (transición de toda la página)
  const elegir = (a: Apariencia) => { if (a !== apariencia) conTransicion(() => aplicarApariencia(a)); };

  return (
    <div className="tema" ref={caja}>
      {!abierto ? (
        <button
          ref={boton}
          type="button"
          className="icono-btn grande tema-boton"
          aria-label="Apariencia"
          aria-haspopup="dialog"
          aria-expanded={false}
          onClick={() => cambiar(true)}
        >
          <span className="tema-icono"><Icono n="sol" tam={18} /></span>
        </button>
      ) : (
        <div className="tema-tarjeta" role="dialog" aria-label="Apariencia">
          <div className="tema-cabeza">
            <div className="col" style={{ gap: 2 }}>
              <strong>Apariencia</strong>
              <span>Cómo se ve el panel</span>
            </div>
            <button ref={cerrarBtn} type="button" className="icono-btn grande tema-cerrar" aria-label="Cerrar" onClick={() => cambiar(false)}>
              <span className="tema-icono"><Icono n="cerrar" tam={18} /></span>
            </button>
          </div>
          <div className="tema-opciones" role="radiogroup" aria-label="Apariencia">
            {OPCIONES.map((o) => (
              <button
                key={o.valor}
                type="button"
                role="radio"
                aria-checked={apariencia === o.valor}
                className={`tema-opcion${apariencia === o.valor ? " on" : ""}`}
                onClick={() => elegir(o.valor)}
              >
                <span className="burbuja" style={{ width: 34, height: 34, flex: "0 0 34px" }}><Icono n={o.icono} tam={16} /></span>
                <span className="col" style={{ gap: 1, flex: 1, textAlign: "left" }}>
                  <strong>{o.nombre}</strong>
                  <span>{o.detalle}</span>
                </span>
                {apariencia === o.valor && <Icono n="palomita" tam={16} />}
              </button>
            ))}
          </div>
        </div>
      )}
    </div>
  );
}
