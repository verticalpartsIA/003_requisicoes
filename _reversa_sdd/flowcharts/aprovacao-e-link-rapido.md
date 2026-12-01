# Fluxograma — aprovação por alçada e link rápido

```mermaid
flowchart TD
  A[Cotação finalizada: vencedor com preço] --> B{valor ≤ tier1_max?}
  B -- sim --> N1[approval_level = 1]
  B -- não --> C{valor ≤ tier2_max?}
  C -- sim --> N2[approval_level = 2]
  C -- não --> N3[approval_level = 3]
  N1 & N2 & N3 --> P[(approvals: decision=pending)]
  P --> W[WhatsApp APROVACAO_PENDENTE aos aprovadores do tier + link rápido 24h]
  P --> L[/approval: aprovador logado/]
  L --> R[RPC decide_approval_items: tudo ou nada, FOR UPDATE]
  W --> Q[/aprovar/token/]
  Q --> QD[RPC quick_decide_approval: hash do token, uso único, revalida alçada]
  R --> D{todos itens reprovados?}
  QD --> D
  D -- sim --> REJ[approvals=rejected, requisição=REJEITADO]
  D -- não --> OK[approvals=approved, requisição=COMPRA]
```
