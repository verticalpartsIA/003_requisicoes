# ADR-003 — Etapa GESTOR (ciência) antes de qualquer alçada financeira

- **Status:** Aceita
- **Data aproximada:** 2026-06-19 (reconstruída pelo histórico do Git)
- **Confiança:** 🟢
- **Natureza:** ADR retroativo — decisão inferida do código, dos commits e dos relatórios; não há registro original da decisão.

## Contexto
A empresa quis que o gestor do solicitante tomasse conhecimento antes de a requisição entrar na fila de cotação.

## Decisão
Novo status `GESTOR`: toda requisição nasce nele. Gestor decide por aprovador designado (`profiles.approver_id`, carimbado na criação — 016, jul/2026), admin, ou gestor do departamento (`department_managers`) se não houver designado. Rótulos dizem **ciência**, não aprovação.

## Evidências
Commits 7058004 (feature), 1f1576f (terminologia), 072be03 (aprovador por colaborador), 2335c66 (departamento por seleção), 7ba0423 (admin decide todas); migrações 010 e 016; relatório 2026-08-18.

## Consequências
Duas regras de roteamento convivem (designado × departamento). Departamento por texto exato já quebrou a fila. A etapa conta no SLA (24 h) e dispara WhatsApp `LIDER_CIENCIA`.
