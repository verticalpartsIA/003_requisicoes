import { describe, expect, it } from "vitest";
import {
  approvedItemLabel,
  buildPurchaseApprovedMessage,
} from "@/features/whatsapp/approved-purchase";
import { MAX_LISTED_ITEMS } from "@/features/whatsapp/partial-approval";

const base = "https://vprequisicoes.vpsistema.com";

describe("buildPurchaseApprovedMessage", () => {
  it("traz o ticket, o título, o solicitante, os itens aprovados e o link da Compra", () => {
    const text = buildPurchaseApprovedMessage({
      ticketNumber: "M1-000343",
      title: "Sensores para manutenção",
      requesterName: "Fulano",
      items: [
        {
          productCode: "VPEL-226N",
          description: "Sensor Fotoelétrico",
          quantity: "10",
          supplierName: "NEW PARTS",
        },
        { description: "Chave Fim de Curso", quantity: 20, supplierName: "NEW PARTS" },
      ],
      baseUrl: base,
    });
    expect(text).toContain("✅ Compra aprovada — ticket *M1-000343*");
    expect(text).toContain("Sensores para manutenção — solicitante: Fulano");
    expect(text).toContain(
      "Itens aprovados (2):\n• [VPEL-226N] Sensor Fotoelétrico — qtd. 10 · NEW PARTS\n• Chave Fim de Curso — qtd. 20 · NEW PARTS",
    );
    expect(text).toContain(`${base}/purchasing`);
  });

  it("sem itens (módulos de item único) não mostra a lista", () => {
    const text = buildPurchaseApprovedMessage({
      ticketNumber: "M3-000001",
      title: "Pintura",
      requesterName: "X",
      items: [],
      baseUrl: base,
    });
    expect(text).not.toContain("Itens aprovados");
    expect(text).toContain("ticket *M3-000001*");
  });

  it("lista longa é resumida", () => {
    const items = Array.from({ length: MAX_LISTED_ITEMS + 2 }, (_, i) => ({
      description: `Item ${i + 1}`,
    }));
    const text = buildPurchaseApprovedMessage({
      ticketNumber: "M1-1",
      title: "T",
      requesterName: "X",
      items,
      baseUrl: base,
    });
    expect(text).toContain(`Itens aprovados (${MAX_LISTED_ITEMS + 2}):`);
    expect(text).toContain("• +2 outro(s)");
  });

  it("item de viagem sem descrição usa o tipo", () => {
    expect(approvedItemLabel({ itemType: "hotel", supplierName: "Booking" })).toBe(
      "hotel · Booking",
    );
  });
});
