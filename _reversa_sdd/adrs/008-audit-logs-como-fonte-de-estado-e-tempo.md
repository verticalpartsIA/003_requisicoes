# ADR-008 — `audit_logs` como linha do tempo, fonte do SLA e do critério de reabertura

- **Status:** Aceita (frágil)
- **Data aproximada:** 2026-05-01 (reconstruída pelo histórico do Git)
- **Confiança:** 🟢
- **Natureza:** ADR retroativo — decisão inferida do código, dos commits e dos relatórios; não há registro original da decisão.

## Contexto
A auditoria precisava ser a fonte para timeline, tempo por etapa e saber por que um ticket foi recusado.

## Decisão
Cada transição grava `action` + `old/new_status` + `details`. `audit-actions.ts` é a fonte única de rótulos e etapa. A volta de REJEITADO para ABERTO consulta o último log de recusa; SLA e analytics derivam tempos dos logs.

## Evidências
Commits 560218b/7e65d87 (log não bloqueante), `audit-actions.ts`, `updateRequisition`, migração 035.

## Consequências
Logs de auditoria viraram dado de negócio: falha ao gravar é só `warn` na maioria das transições (exceto devolução por falta de informação, que propaga), e a política de INSERT é aberta a qualquer autenticado (005).
