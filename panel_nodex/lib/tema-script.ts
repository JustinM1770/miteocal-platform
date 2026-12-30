/* Va aparte de lib/tema.ts (módulo de cliente) porque lo usa el layout del
   servidor: se ejecuta en <head> antes de pintar, para que el panel no
   parpadee en blanco cuando el usuario eligió el modo oscuro. */

export const CLAVE_TEMA = "nodex-tema";

export const SCRIPT_TEMA = `(function(){try{var a=localStorage.getItem("${CLAVE_TEMA}");if(a==="claro"||a==="oscuro")document.documentElement.setAttribute("data-tema",a)}catch(e){}})()`;
