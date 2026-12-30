import { describe, expect, it } from "vitest";
import { idCita } from "../tramites";

describe("idCita", () => {
  it("usa el mismo id que la app (hora del municipio, sin acentos)", () => {
    // 9:20 en Teocaltiche = 15:20 UTC
    const t = new Date(Date.UTC(2027, 0, 4, 15, 20));
    expect(idCita("Registro Civil", t, 2)).toBe("registro-civil_202701040920_2");
    expect(idCita("Secretaría General", t, 1)).toBe("secretaria-general_202701040920_1");
  });
});
