import { describe, expect, it, vi } from "vitest";
import { singleItemQuantity, totalToUnitText, unitToTotal, unitToTotalJs } from "@/lib/quote-total";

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

describe("Rust/WASM × JS (paridade)", () => {
  it("o WASM carrega neste ambiente (senão o teste de paridade seria vazio)", () => {
    const spy = vi.spyOn(console, "warn");
    expect(unitToTotal(34.99, 10)).toBe(349.9);
    expect(spy).not.toHaveBeenCalled();
    spy.mockRestore();
  });

  // Referência exata em BigInt (centavos × milésimos, metade afasta do zero).
  const exact = (unitCents: number, qtyMilli: number) => {
    const p = BigInt(unitCents) * BigInt(qtyMilli);
    return Number((p + 500n) / 1000n) / 100;
  };

  it("WASM bate com a referência exata em 20 mil combinações; JS só diverge em quantidade fracionada", () => {
    let seed = 12345;
    const rnd = () => (seed = (seed * 1103515245 + 12345) % 2147483648) / 2147483648;
    let jsDivergeFrac = 0;
    for (let i = 0; i < 20000; i++) {
      const unitCents = Math.floor(rnd() * 500000);
      const intQty = rnd() < 0.8;
      const qtyMilli = intQty
        ? (1 + Math.floor(rnd() * 1000)) * 1000
        : 1 + Math.floor(rnd() * 100000);
      const unit = unitCents / 100;
      const qty = qtyMilli / 1000;
      const want = exact(unitCents, qtyMilli);
      expect(unitToTotal(unit, qty), `${unit} × ${qty}`).toBe(want);
      if (unitToTotalJs(unit, qty) !== want) {
        // quantidades inteiras nunca podem divergir; só fracionadas (ex.: 38,004)
        expect(intQty, `JS divergiu com qtd inteira: ${unit} × ${qty}`).toBe(false);
        jsDivergeFrac++;
      }
    }
    console.log(
      `JS divergiu da referência exata em ${jsDivergeFrac} casos de quantidade fracionada`,
    );
  });
});
