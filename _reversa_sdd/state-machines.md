# Máquinas de estado — VPRequisições

> Detetive · 🟢 confirmado no código/SQL · 🟡 inferido · 🔴 lacuna

## 1. `requisitions.status`

Valores: `RASCUNHO`, `GESTOR`, `ABERTO`, `COTAÇÃO`, `APROVAÇÃO`, `COMPRA`, `RECEBIMENTO`, `CONCLUÍDO`, `CANCELADO`, `REJEITADO` (`GESTOR` entrou por migração fora de `database/` — 🔴).

```mermaid
stateDiagram-v2
  [*] --> GESTOR: criação
  GESTOR --> ABERTO: ciência do gestor
  GESTOR --> REJEITADO: reprovação do gestor
  ABERTO --> COTAÇÃO: fornecedores salvos
  COTAÇÃO --> APROVAÇÃO: vencedor(es) escolhido(s)
  COTAÇÃO --> REJEITADO: devolvida por falta de informação
  APROVAÇÃO --> COMPRA: aprovada (total ou parcial)
  APROVAÇÃO --> REJEITADO: reprovada
  COMPRA --> RECEBIMENTO: compra confirmada (requires_receipt)
  COMPRA --> CONCLUÍDO: compra confirmada (sem recebimento)
  COMPRA --> APROVAÇÃO: correção de preço (aprovação volta a pending)
  RECEBIMENTO --> CONCLUÍDO: recibo ok
  RECEBIMENTO --> COMPRA: avaria ou divergência
  REJEITADO --> ABERTO: edição (se última recusa = devolução/reprovação financeira)
  CONCLUÍDO --> [*]
```

> 🟢 Confirmado em `correctQuotationPriceClient`: a requisição vai de COMPRA para APROVAÇÃO, os `approval_items` voltam a `pending` (preço novo, `decided_at` nulo), o nível é recalculado e são gravados `QUOTATION_PRICE_CORRECTED` e `APPROVAL_REQUESTED` (ambos `COMPRA → APROVAÇÃO`).

| Transição | Gatilho | Guarda |
|---|---|---|
| →GESTOR | criação | — |
| GESTOR→ABERTO / REJEITADO | `gestorApprove/Reject` | `assertCanDecide` (RN-10) |
| ABERTO→COTAÇÃO | `saveQuotationSuppliersClient` | papel admin/comprador/cotador (RLS) |
| COTAÇÃO→APROVAÇÃO | `finalizeQuotation` / `saveM1ItemBidsClient` / `saveItemQuotes` | vencedor com preço |
| COTAÇÃO→REJEITADO | `returnQuotationForInfoClient` | motivo |
| APROVAÇÃO→COMPRA/REJEITADO | `approveRequisitionClient`, `decide_approval_items`, `quick_decide_approval` | alçada; todos itens decididos |
| COMPRA→RECEBIMENTO/CONCLUÍDO | `confirmPurchaseClient` | `requires_receipt` |
| RECEBIMENTO→CONCLUÍDO/COMPRA | `registerReceiptClient` | `condition`; notas se não-ok |
| REJEITADO→ABERTO | `updateRequisition` | último log de recusa |
| `RASCUNHO`, `CANCELADO` | — | 🔴 sem transição encontrada |

## 2. `quotations.status`
`pending → awaiting_proposals` (fornecedores salvos) `→ selecting_winner` (propostas salvas) `→ completed` (vencedor). Rollback para `pending` se a sincronização de fornecedores falhar. M1 fracionado cria direto em `completed`. 🟢

## 3. `approvals.decision`
`pending → approved | rejected` (aprovador/RPC/link). `approved → pending` só pela reabertura por correção (policy `approvals_reopen_comprador` + trigger `enforce_approvals_reopen_transition`); `rejected` é terminal. Reaberta, o `upsert` ao re-finalizar volta a `pending`. 🟢

## 4. `approval_items.decision` / `requisition_items.status`
`approval_items`: `pending → approved | rejected`. `requisition_items.status`: `pending → quoted → approved | rejected`; ao editar M1 reaberto, volta a `pending`. Itens de M1 têm ainda `received_at` (recebimento parcial). 🟢

## 5. `receipts.condition`
`ok | damaged | mismatch`; `upsert` por requisição (um recibo por ticket; novo registro substitui). 🟢

## 6. `comando_pedidos.status` (M7)
```mermaid
stateDiagram-v2
  [*] --> rascunho
  rascunho --> enviado: vendedor envia link
  enviado --> visualizado: cliente abre
  visualizado --> respondido: cliente envia
  enviado --> respondido: cliente envia sem reabrir
  respondido --> enviado: reabertura interna 🟡
```
Link expira em 7 dias (`expires_at`). Reabertura grava `reaberto_at/by`. 🟡 destino exato após reabrir.

## 7. `approval_quick_links`
`criado → usado` (`used_at`, `used_decision`) ou `expirado` (24 h). Não há estado "revogado" 🔴.

## 8. `central_eventos_outbox`
`pendente → entregue | falha definitiva (400/401/403/404/413) | retentativa (até 8, espera crescente)`. 🟡 nomes exatos de colunas de estado (037 não lido linha a linha).

## 9. `omie_sync_cursor.phase`
`idle → produtos → posestoque → idle`; ciclo em andamento há > 30 min é considerado órfão e reiniciado. 🟢

## 10. `sla_notifications`
Chave (`requisition_id`, `stage`); `last_notified_at` controla a repetição (≥ 20 h). Mudar de etapa inicia novo ciclo. 🟢

## 11. `whatsapp_notification_log.status`
`sent | error | skipped_no_apikey | skipped_no_number`. 🟢
