import { describe, expect, it } from "vitest";
import { singleItemQuantity, totalToUnitText, unitToTotal } from "@/lib/quote-total";

describe("singleItemQuantity", () => {
  it("lê a quantidade do item único do M1", () => {
    expect(singleItemQuantity("M1", { items: [{ quantity: 10 }] })).toBe(10);
  });
  it("aceita formato legado (quantity na raiz) e string", () => {
    expect(singleItemQuantity("M1", { quantity: "3" })).toBe(3);
  });
  it("1 para outros módulos, ausente ou inválida", () => {
    expect(singleItemQuantity("M3", { items: [{ quantity: 10 }] })).toBe(1);
    expect(singleItemQuantity("M1", {})).toBe(1);
    expect(singleItemQuantity("M1", { items: [{ quantity: 0 }] })).toBe(1);
    expect(singleItemQuantity("M1", null)).toBe(1);
  });
});

describe("unitToTotal / totalToUnitText", () => {
  it("M1-000340: 10 × 34,99 = 349,90", () => {
    expect(unitToTotal(34.99, 10)).toBe(349.9);
  });
  it("sem ruído de ponto flutuante", () => {
    expect(unitToTotal(0.1, 3)).toBe(0.3);
    expect(unitToTotal(19.99, 3)).toBe(59.97);
  });
  it("preserva null", () => {
    expect(unitToTotal(null, 5)).toBeNull();
  });
  it("round-trip total → unitário → total", () => {
    const text = totalToUnitText(349.9, 10);
    expect(text).toBe("34,99");
    expect(unitToTotal(Number(text.replace(",", ".")), 10)).toBe(349.9);
  });
  it("vazio quando não há total", () => {
    expect(totalToUnitText(null, 10)).toBe("");
    expect(totalToUnitText("", 10)).toBe("");
  });
});
