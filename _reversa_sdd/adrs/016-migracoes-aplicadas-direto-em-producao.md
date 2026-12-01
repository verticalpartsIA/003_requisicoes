# ADR-016 — Migrações aplicadas direto no banco, fora de `database/`

- **Status:** Observada (risco)
- **Data aproximada:** 2026-09-15 (reconstruída pelo histórico do Git)
- **Confiança:** 🟡
- **Natureza:** ADR retroativo — decisão inferida do código, dos commits e dos relatórios; não há registro original da decisão.

## Contexto
Correções urgentes foram aplicadas por MCP no Supabase para desbloquear usuários antes do deploy.

## Decisão
O repositório guarda SQL numerado em `database/` (não em `supabase/migrations/`); algumas mudanças existem só em produção (ex.: valor `GESTOR` do enum, policy `rejected→pending` da 593f95f, bucket `comando-anexos`). Há dois arquivos `004_*`.

## Evidências
Commit 593f95f ("já aplicado direto em produção"); migração 016 usa `GESTOR` sem criá-lo.

## Consequências
O repositório não reproduz o banco: um ambiente novo falharia. Validar o schema real com o MCP do Supabase (🔴 L1, L3, L8) e consolidar.
