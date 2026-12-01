# ADR-014 — Correção de preço depois da aprovação reabre a aprovação

- **Status:** Aceita
- **Data aproximada:** 2026-08-25 (reconstruída pelo histórico do Git)
- **Confiança:** 🟢
- **Natureza:** ADR retroativo — decisão inferida do código, dos commits e dos relatórios; não há registro original da decisão.

## Contexto
Um preço errado (M1-000155) só foi percebido em V4, e a aprovação concedida ficava imutável.

## Decisão
Comprador/admin leva a aprovação de `approved` a `pending` (policy `approvals_reopen_comprador`); trigger `enforce_approvals_reopen_transition` garante que nada mais mude sem voltar a `pending`; a requisição volta a APROVAÇÃO e o valor recalcula o nível.

## Evidências
Commit cdd2cd2 (#90); migração 025; relatório 2026-08-25.

## Consequências
Exige reaprovação sempre que o valor muda; tickets M1 reprovados também precisaram de uma policy extra aplicada direto no banco (ADR-016).
