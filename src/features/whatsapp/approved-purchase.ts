// Mensagem de WhatsApp para o comprador quando a Aprovação (V3) libera a compra.
// Gelson 13/12/2026: o comprador recebe várias aprovações por dia — a mensagem
// precisa dizer QUAL ticket e QUAIS itens foram aprovados, não só "tem compra".

import { MAX_LISTED_ITEMS } from "@/features/whatsapp/partial-approval";

export interface ApprovedItem {
  productCode?: string | null;
  description?: string | null;
  quantity?: number | string | null;
  itemType?: string | null;
  supplierName?: string | null;
}

/** `[código] descrição — qtd. N · fornecedor` (o que faltar fica de fora). */
export function approvedItemLabel(item: ApprovedItem): string {
  const code = item.productCode ? `[${item.productCode}] ` : "";
  const name = item.description?.trim() || item.itemType?.trim() || "Item";
  const qty =
    item.quantity != null && item.quantity !== "" ? ` — qtd. ${Number(item.quantity)}` : "";
  const supplier = item.supplierName?.trim() ? ` · ${item.supplierName.trim()}` : "";
  return `${code}${name}${qty}${supplier}`;
}

export function buildPurchaseApprovedMessage({
  ticketNumber,
  title,
  requesterName,
  items,
  baseUrl,
}: {
  ticketNumber: string;
  title: string;
  requesterName: string;
  items: ApprovedItem[];
  baseUrl: string;
}): string {
  const listed = items.slice(0, MAX_LISTED_ITEMS).map((i) => `• ${approvedItemLabel(i)}`);
  const hidden = items.length - listed.length;
  if (hidden > 0) listed.push(`• +${hidden} outro(s)`);
  return (
    `✅ Compra aprovada — ticket *${ticketNumber}*\n\n` +
    `${title} — solicitante: ${requesterName}\n\n` +
    (listed.length ? `Itens aprovados (${items.length}):\n${listed.join("\n")}\n\n` : "") +
    `🔗 Comprar: ${baseUrl}/purchasing`
  );
}
