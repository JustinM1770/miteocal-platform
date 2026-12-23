/**
 * Enlaces de descarga. Mientras estén vacíos, la landing dice «Muy pronto»
 * en vez de mandar a una tienda que todavía no tiene la app.
 */
export const TIENDAS = {
  /** Ej. 'https://apps.apple.com/mx/app/…' */
  appStore: '',
  /** Ej. 'https://play.google.com/store/apps/details?id=…' */
  googlePlay: '',
};

export const hayTiendas = () => Boolean(TIENDAS.appStore || TIENDAS.googlePlay);

/** Contacto de soporte y para ayuntamientos. Vacío = no se muestra. */
export const CONTACTO = {
  /** 10 dígitos, sin +52. Ej. '3461234567'. */
  whatsapp: '',
  correo: '',
};

export function enlaceAyuntamientos(): string | null {
  if (CONTACTO.whatsapp) {
    const texto = 'Hola, trabajo en un ayuntamiento y me interesa Nodex.';
    return `https://wa.me/52${CONTACTO.whatsapp}?text=${encodeURIComponent(texto)}`;
  }
  if (CONTACTO.correo) return `mailto:${CONTACTO.correo}?subject=${encodeURIComponent('Nodex para mi municipio')}`;
  return null;
}
