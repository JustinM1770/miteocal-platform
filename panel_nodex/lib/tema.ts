"use client";

import { useSyncExternalStore } from "react";
import { CLAVE_TEMA as CLAVE } from "./tema-script";

/* Apariencia del panel: automática (igual que el sistema), clara u oscura.
   La elección vive en localStorage y se refleja en <html data-tema="…">.
   Sin atributo manda prefers-color-scheme (ver globals.css). */

export type Apariencia = "auto" | "claro" | "oscuro";

const EVENTO = "nodex-tema";

export function leerApariencia(): Apariencia {
  if (typeof window === "undefined") return "auto";
  const a = localStorage.getItem(CLAVE);
  return a === "claro" || a === "oscuro" ? a : "auto";
}

export function aplicarApariencia(a: Apariencia) {
  const html = document.documentElement;
  if (a === "auto") {
    localStorage.removeItem(CLAVE);
    html.removeAttribute("data-tema");
  } else {
    localStorage.setItem(CLAVE, a);
    html.setAttribute("data-tema", a);
  }
  window.dispatchEvent(new Event(EVENTO));
}

const consultaOscuro = () => window.matchMedia("(prefers-color-scheme: dark)");

export function temaOscuro(): boolean {
  if (typeof window === "undefined") return false;
  const a = document.documentElement.getAttribute("data-tema");
  return a === "oscuro" || (a !== "claro" && consultaOscuro().matches);
}

function suscribir(avisar: () => void) {
  const mq = consultaOscuro();
  window.addEventListener(EVENTO, avisar);
  mq.addEventListener("change", avisar);
  return () => {
    window.removeEventListener(EVENTO, avisar);
    mq.removeEventListener("change", avisar);
  };
}

/** true si el panel se está viendo en oscuro (por elección o por el sistema) */
export function useTemaOscuro(): boolean {
  return useSyncExternalStore(suscribir, temaOscuro, () => false);
}

/** La apariencia elegida (auto, claro u oscuro) */
export function useApariencia(): Apariencia {
  return useSyncExternalStore(suscribir, leerApariencia, () => "auto");
}

/** Estilo de Mapbox según el modo */
export const estiloMapa = (oscuro: boolean, claro = "streets-v12") =>
  `mapbox://styles/mapbox/${oscuro ? "dark-v11" : claro}`;
