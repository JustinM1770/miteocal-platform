import { describe, expect, it } from "vitest";
import { calcularPatrones, casilla, describir, nombrarDias } from "../agua-patrones";

const ahora = new Date("2027-03-01T18:00:00Z"); // lunes 12:00 en Teocaltiche
// Un instante en hora del municipio (UTC−6)
const local = (s: string) => new Date(`${s}-06:00`);

describe("patrones del agua", () => {
  it("ubica el día y la franja en hora del municipio", () => {
    // Domingo 23:30 local = lunes 05:30 UTC: sigue siendo domingo en la noche
    const c = casilla(new Date("2027-02-22T05:30:00Z"));
    expect(c.dia).toBe(6);
    expect(c.franja).toBe(3);
    expect(c.semana).toBe("2027-02-15");
  });

  it("los fines de semana en la tarde, contando semanas y no avisos", () => {
    const eventos = [];
    const sabados = ["2027-01-09", "2027-01-16", "2027-01-23", "2027-01-30", "2027-02-06", "2027-02-13"];
    for (const sab of sabados) {
      const dom = new Date(local(`${sab}T15:00:00`).getTime() + 86400_000);
      // Diez vecinos el mismo sábado pesan como uno
      for (let v = 0; v < 10; v++) eventos.push({ pozo: "El Salitre", fecha: local(`${sab}T15:0${v % 10}:00`) });
      eventos.push({ pozo: "El Salitre", fecha: dom });
    }
    eventos.push({ pozo: "El Salitre", fecha: local("2027-02-17T09:00:00") }); // una semana más con datos
    const [p] = calcularPatrones(eventos, ahora);
    expect(p.semanas[5][2]).toBe(6);
    expect(p.semanasConDatos).toBe(7);
    expect(p.frase).toBe("Los fines de semana en la tarde suele faltar agua");
    expect(p.veces).toBe(6);
  });

  it("sin suficientes semanas no inventa patrón", () => {
    const eventos = ["2027-02-13", "2027-02-20"].map((d) => ({ pozo: "X", fecha: local(`${d}T15:00:00`) }));
    expect(calcularPatrones(eventos, ahora)[0].frase).toBeNull();
  });

  it("fallas sueltas no son patrón", () => {
    const grid = Array.from({ length: 7 }, () => [1, 1, 0, 0]);
    expect(describir(grid, 8).frase).toBeNull();
  });

  it("ignora lo que pasó hace más de 8 semanas", () => {
    expect(calcularPatrones([{ pozo: "X", fecha: local("2026-10-01T15:00:00") }], ahora)).toEqual([]);
  });

  it("nombra los días como se dicen", () => {
    expect(nombrarDias([5, 6])).toBe("los fines de semana");
    expect(nombrarDias([0, 1, 2, 3, 4])).toBe("entre semana");
    expect(nombrarDias([0, 1, 2, 3, 4, 5, 6])).toBe("todos los días");
    expect(nombrarDias([1])).toBe("los martes");
    expect(nombrarDias([1, 3])).toBe("los martes y jueves");
  });
});
