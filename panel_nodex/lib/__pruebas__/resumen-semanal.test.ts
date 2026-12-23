import { describe, expect, it } from "vitest";
import { cifrasDeLaSemana, muestrasDeLaSemana, type ReporteParaResumen } from "../resumen-semanal";

const AHORA = new Date("2026-12-23T18:00:00Z");
const hace = (dias: number, horas = 0) => new Date(AHORA.getTime() - (dias * 24 + horas) * 3600_000);

function rep(parcial: Partial<ReporteParaResumen>): ReporteParaResumen {
  return {
    folio: "TEC-1", tipo: "bache", colonia: "Centro", descripcion: "Bache", estado: "recibido",
    urgencia: null, creadoEn: hace(1), resueltoEn: null, ...parcial,
  };
}

describe("cifrasDeLaSemana", () => {
  it("cuenta solo los últimos 7 días y compara con la semana anterior", () => {
    const c = cifrasDeLaSemana([
      rep({ folio: "A", creadoEn: hace(1) }),
      rep({ folio: "B", creadoEn: hace(6), estado: "resuelto", resueltoEn: hace(5) }),
      rep({ folio: "C", creadoEn: hace(9) }),
      rep({ folio: "D", creadoEn: hace(20), estado: "resuelto", resueltoEn: hace(19) }),
    ], AHORA);
    expect(c.total).toBe(2);
    expect(c.resueltos).toBe(1);
    expect(c.sinAtender).toBe(1);
    expect(c.semanaAnterior).toBe(1);
    expect(c.horasMedianaResolucion).toBe(24);
  });

  it("rezagados y urgentes miran todos los abiertos, no solo la semana", () => {
    const c = cifrasDeLaSemana([
      rep({ folio: "A", creadoEn: hace(10), urgencia: "alta" }),
      rep({ folio: "B", creadoEn: hace(1), urgencia: "alta", estado: "en_proceso" }),
      rep({ folio: "C", creadoEn: hace(4), estado: "resuelto", urgencia: "alta", resueltoEn: hace(3) }),
    ], AHORA);
    expect(c.urgentesAbiertos).toBe(2);
    expect(c.rezagados).toBe(1);
  });

  it("agrupa por tipo y colonia de mayor a menor", () => {
    const c = cifrasDeLaSemana([
      rep({ folio: "A", tipo: "fuga", colonia: "Norte" }),
      rep({ folio: "B", tipo: "fuga", colonia: "Norte" }),
      rep({ folio: "C", tipo: "bache", colonia: " " }),
    ], AHORA);
    expect(c.porTipo).toEqual([{ tipo: "Fuga de agua", total: 2 }, { tipo: "Bache", total: 1 }]);
    expect(c.porColonia[0]).toEqual({ colonia: "Norte", total: 2 });
    expect(c.porColonia[1].colonia).toBe("Sin colonia");
  });

  it("sin resueltos la mediana es nula", () => {
    expect(cifrasDeLaSemana([rep({})], AHORA).horasMedianaResolucion).toBeNull();
  });
});

describe("muestrasDeLaSemana", () => {
  it("oculta teléfonos y correos y recorta el texto", () => {
    const [m] = muestrasDeLaSemana([rep({ descripcion: "Llamen al 346 123 4567 o a ana@correo.com " + "x".repeat(400) })], AHORA);
    expect(m.descripcion).not.toMatch(/346|ana@/);
    expect(m.descripcion).toContain("[número]");
    expect(m.descripcion).toContain("[correo]");
    expect(m.descripcion.length).toBeLessThanOrEqual(240);
  });
});
