# Fluxograma — ciclo de vida da requisição (M1–M6)

> Arqueólogo · 🟢 extraído de `features/*/client.ts`, `gestor/api.ts`, `requisitions/api.ts`

```mermaid
stateDiagram-v2
  [*] --> GESTOR: cria requisição (M1 nasce GESTOR)
  GESTOR --> ABERTO: gestorApprove (GESTOR_APPROVED)
  GESTOR --> REJEITADO: gestorReject (GESTOR_REJECTED)
  ABERTO --> COTAÇÃO: cotador salva fornecedores (QUOTATION_STARTED)
  COTAÇÃO --> APROVAÇÃO: finalizeQuotation (WINNER_SELECTED + APPROVAL_REQUESTED)
  COTAÇÃO --> REJEITADO: returnQuotationForInfo
  APROVAÇÃO --> COMPRA: approve / decide_approval_items / quick_decide
  APROVAÇÃO --> REJEITADO: reprovação total
  APROVAÇÃO --> APROVAÇÃO: correção de preço reabre (approved→pending)
  COMPRA --> RECEBIMENTO: confirmPurchase (requires_receipt)
  COMPRA --> CONCLUÍDO: confirmPurchase (sem recebimento)
  RECEBIMENTO --> CONCLUÍDO: recibo ok
  RECEBIMENTO --> COMPRA: damaged / mismatch
  REJEITADO --> ABERTO: edição, se último motivo = devolvida p/ info ou reprovação financeira
  REJEITADO --> REJEITADO: edição após GESTOR_REJECTED não reabre
```
