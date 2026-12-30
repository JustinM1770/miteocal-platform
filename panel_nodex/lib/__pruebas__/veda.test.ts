import { describe, expect, it } from "vitest";
import { categoriaPermitida, cfg, enVeda, guardarConfig } from "../config";

describe("veda electoral", () => {
  it("sin veda se publica cualquier categoría", async () => {
    await guardarConfig("veda", { activa: false, motivo: "", desde: "", hasta: "" });
    expect(enVeda()).toBe(false);
    expect(categoriaPermitida("Obras")).toBe(true);
  });

  it("en veda solo salud y seguridad", async () => {
    await guardarConfig("veda", { activa: true, motivo: "Proceso electoral 2027", desde: "2027-03-30", hasta: "2027-06-06" });
    expect(enVeda()).toBe(true);
    expect(cfg().veda.motivo).toBe("Proceso electoral 2027");
    expect(categoriaPermitida("Salud")).toBe(true);
    expect(categoriaPermitida("Seguridad")).toBe(true);
    for (const c of ["Obras", "Cultura", "Gobierno", ""]) expect(categoriaPermitida(c)).toBe(false);
  });

  it("la decide «activa», no las fechas (igual que las reglas)", async () => {
    await guardarConfig("veda", { activa: true, motivo: "x", desde: "2020-01-01", hasta: "2020-01-02" });
    expect(enVeda()).toBe(true);
    await guardarConfig("veda", { activa: false, motivo: "", desde: "", hasta: "" });
  });
});
