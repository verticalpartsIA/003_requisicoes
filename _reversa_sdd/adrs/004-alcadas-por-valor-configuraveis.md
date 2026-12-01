# ADR-004 — Alçadas de aprovação por faixa de valor, configuráveis pelo admin

- **Status:** Aceita
- **Data aproximada:** 2026-05-01 (reconstruída pelo histórico do Git)
- **Confiança:** 🟢
- **Natureza:** ADR retroativo — decisão inferida do código, dos commits e dos relatórios; não há registro original da decisão.

## Contexto
A aprovação financeira depende do valor: três níveis de aprovador.

## Decisão
`approval_level` = 1/2/3 pelo valor do vencedor, com limites em `settings` (`tier1_max=1500`, `tier2_max=3500`); `user_roles.approval_tier` define até que nível o aprovador decide; admin sempre decide. `lib/approval.ts` é a função única.

## Evidências
Migração 004; commit 4a89729 (removeu a cópia com 1500/3000 que mandava R$ 3.000,01–3.500 ao nível 3); commit 8ca5dca (painel de papéis/alçadas).

## Consequências
A regra vive em TS (`getApprovalLevelForValue`) e em SQL (`can_approve_level`, `quick_decide_approval`). Mudar faixas exige conferir os dois.
