import { describe, expect, it } from "vitest";
import { aComercio, aPublicacion, enMeses, type Propuesta } from "../propuestas";

const p = (x: Partial<Propuesta>): Propuesta => ({
  id: "abc123", uid: "u1", tipo: "vacante", titulo: "Cajera", mensaje: "", datos: {}, nombre: "Ana", telefono: "3461234567",
  estado: "pendiente", creadoEn: new Date(), ...x,
});

describe("propuestas de los vecinos", () => {
  it("la vacante dura 30 días y no manda notificación", () => {
    const ahora = new Date("2026-12-15T10:00");
    const pub = aPublicacion(p({}), "Laura", "func1", ahora);
    expect((+(pub.caducaEn as Date) - +ahora) / 86400_000).toBe(30);
    expect(pub).toMatchObject({ canal: "publico", notificar: false, autorUid: "func1" });
  });
  it("no publica la declaración de permiso de la esquela", () => {
    expect(aPublicacion(p({ tipo: "esquela", datos: { lugar: "Parroquia", permiso: "si" } }), "L", "f").datos).toEqual({ lugar: "Parroquia" });
  });
  it("pedir el plan no destaca: solo el pago", () => {
    const n = p({ tipo: "comercio", datos: { plan: "destacado", contacto: "3461234567" } });
    const sin = aComercio(n, { categoria: "Tiendas", destacadoHasta: "", tienda: "" });
    expect(sin).toMatchObject({ destacado: false, whatsapp: "+523461234567", propuestaId: "abc123" });
    expect(sin.qboard).toBeUndefined();
    expect(aComercio(n, { categoria: "Tiendas", destacadoHasta: "2027-01-15", tienda: "" })).toMatchObject({ destacado: true, destacadoHasta: "2027-01-15" });
  });
  it("un mes después del 31 es fin de mes", () => {
    expect(enMeses(1, new Date("2027-01-31T12:00"))).toBe("2027-02-28");
    expect(enMeses(1, new Date("2026-12-15T12:00"))).toBe("2027-01-15");
  });
});
