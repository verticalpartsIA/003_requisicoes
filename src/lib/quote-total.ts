/** Conversão unitário ↔ total da linha na cotação do fluxo padrão
 *  (um preço por fornecedor para a requisição inteira).
 *
 *  O banco (`quotation_suppliers.price`) guarda SEMPRE o total — é isso que a
 *  Aprovação, a alçada e a Compra leem. O comprador, porém, digita o preço
 *  UNITÁRIO que o fornecedor passou. Quando a requisição é de um único item
 *  com quantidade > 1 (M1), a multiplicação tem que acontecer antes de gravar;
 *  sem ela o total fica igual ao unitário (M1-000340: 10 × R$ 34,99 saía como
 *  R$ 34,99). */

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

/** Unitário digitado (número) → total da linha, em centavos. */
export function unitToTotal(unit: number | null, quantity: number): number | null {
  if (unit == null) return null;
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
