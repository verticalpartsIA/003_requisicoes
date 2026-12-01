# ADR-005 — Decisão de aprovação por item numa única transação (RPC)

- **Status:** Aceita
- **Data aproximada:** 2026-09-23 (reconstruída pelo histórico do Git)
- **Confiança:** 🟢
- **Natureza:** ADR retroativo — decisão inferida do código, dos commits e dos relatórios; não há registro original da decisão.

## Contexto
A aprovação em massa gravava ~30 chamadas HTTP por ticket; uma queda no meio deixava itens parcialmente decididos.

## Decisão
RPC `decide_approval_items` (`SECURITY INVOKER`, `FOR UPDATE`): valida sessão, alçada, etapa, cobertura de todos os itens e motivo; grava itens, aprovação, requisição e deixa o log para o cliente. RLS continua valendo.

## Evidências
Commit 1b1d9b8; migração 031.

## Consequências
Primeiro (e único) fluxo realmente transacional do V3. Compra, recebimento e fechamento de cotação ainda gravam em passos separados.
