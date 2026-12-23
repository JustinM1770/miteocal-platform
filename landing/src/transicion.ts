import { flushSync } from 'react-dom';

const sinMovimiento = () =>
  window.matchMedia('(prefers-reduced-motion: reduce)').matches;

/**
 * Corre un cambio de estado dentro de una View Transition. Donde el navegador
 * no la soporta (o la persona pidió menos movimiento) el cambio es directo.
 */
export function conTransicion(cambio: () => void) {
  if (!document.startViewTransition || sinMovimiento()) {
    cambio();
    return;
  }
  document.startViewTransition(() => flushSync(cambio));
}
