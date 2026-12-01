# ADR-013 — Sugestão de compra do Omie: cobertura 90 d + lead time, arredondamento para cima e lote com confiança

- **Status:** Aceita
- **Data aproximada:** 2026-07-10 (reconstruída pelo histórico do Git)
- **Confiança:** 🟢
- **Natureza:** ADR retroativo — decisão inferida do código, dos commits e dos relatórios; não há registro original da decisão.

## Contexto
Compras em massa guiadas pelo sistema precisam ser seguras: falta de peça pesa mais que sobra.

## Decisão
Estoque-alvo = 90 dias + lead time (curva A/B/C com vendas); `ceil` em todas as etapas; lote/múltiplo só vale após confirmação do comprador; sugestão só com moda de frequência ≥ 2. Sincronização por Edge Functions sequenciais (Omie recusa chamadas concorrentes).

## Evidências
Commits 938d94e, f9b750d; migrações 013–022; `sync-omie-*`.

## Consequências
63 % dos produtos têm um só pedido no histórico: sem sugestão. A chave anon do Supabase está embutida nos 4 agendamentos (pública por desenho).
