/** Conversão unitário ↔ total da linha na cotação do fluxo padrão
 *  (um preço por fornecedor para a requisição inteira).
 *
 *  O banco (`quotation_suppliers.price`) guarda SEMPRE o total — é isso que a
 *  Aprovação, a alçada e a Compra leem. O comprador, porém, digita o preço
 *  UNITÁRIO que o fornecedor passou. Quando a requisição é de um único item
 *  com quantidade > 1 (M1), a multiplicação tem que acontecer antes de gravar;
 *  sem ela o total fica igual ao unitário (M1-000340: 10 × R$ 34,99 saía como
 *  R$ 34,99). */

import { QUOTE_TOTAL_WASM_BASE64 } from "@/lib/quote-total-wasm.generated";

const round = (n: number, decimals: number) => {
  const f = 10 ** decimals;
  return Math.round((n + Number.EPSILON) * f) / f;
};

/** Quantidade do item único de uma requisição M1 no fluxo padrão; 1 em
 *  qualquer outro caso (outros módulos, quantidade ausente/inválida). */
export function singleItemQuantity(
  module: string | null | undefined,
  moduleData: Record<string, unknown> | null | undefined,
): number {
  if (module !== "M1" || !moduleData) return 1;
  const items = moduleData.items;
  const raw = Array.isArray(items) && items.length === 1 ? items[0]?.quantity : moduleData.quantity;
  const qty = Number(raw);
  return Number.isFinite(qty) && qty > 0 ? qty : 1;
}

type LineTotalFn = (unitCents: bigint, qtyMilli: bigint) => bigint;

/** Carrega o cálculo em Rust (WASM, rust/quote-total). Síncrono — o módulo tem
 *  ~1,7 KB. Qualquer falha (sem WebAssembly, CSP, BigInt) devolve null e o
 *  chamador cai no cálculo em JS, então o WASM nunca derruba a cotação. */
let wasmFn: LineTotalFn | null | undefined;
function loadWasm(): LineTotalFn | null {
  if (wasmFn !== undefined) return wasmFn;
  try {
    const bin =
      typeof Buffer !== "undefined"
        ? Buffer.from(QUOTE_TOTAL_WASM_BASE64, "base64")
        : Uint8Array.from(atob(QUOTE_TOTAL_WASM_BASE64), (c) => c.charCodeAt(0));
    const inst = new WebAssembly.Instance(new WebAssembly.Module(bin));
    wasmFn = inst.exports.line_total as LineTotalFn;
  } catch (err) {
    console.warn("[quote-total] WASM indisponível, usando JS:", err);
    wasmFn = null;
  }
  return wasmFn;
}

/** Unitário digitado (número) → total da linha, em centavos. */
export function unitToTotal(unit: number | null, quantity: number): number | null {
  if (unit == null) return null;
  const qty = quantity > 0 ? quantity : 1;
  const fn = loadWasm();
  if (fn) {
    const unitCents = Math.round(unit * 100);
    const qtyMilli = Math.round(qty * 1000);
    if (Number.isSafeInteger(unitCents) && Number.isSafeInteger(qtyMilli)) {
      return Number(fn(BigInt(unitCents), BigInt(qtyMilli))) / 100;
    }
  }
  return unitToTotalJs(unit, qty);
}

/** Implementação em JS — fallback e referência para o teste de paridade. */
export function unitToTotalJs(unit: number, quantity: number): number {
  return round(unit * (quantity > 0 ? quantity : 1), 2);
}

/** Total gravado → unitário para exibir no campo (string pt-BR com vírgula,
 *  até 4 casas, para o round-trip não perder centavos). Vazio se não há total. */
export function totalToUnitText(total: number | string | null | undefined, quantity: number) {
  if (total == null || total === "") return "";
  const n = Number(total);
  if (!Number.isFinite(n)) return "";
  const unit = round(n / (quantity > 0 ? quantity : 1), 4);
  return String(unit).replace(".", ",");
}

export const formatBRL = (n: number) =>
  n.toLocaleString("pt-BR", { style: "currency", currency: "BRL" });
