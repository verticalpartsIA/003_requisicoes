# ADR-012 — Papéis `cotador` e `expedicao` separados de `comprador`/`almoxarife`

- **Status:** Aceita
- **Data aproximada:** 2026-09-24 (reconstruída pelo histórico do Git)
- **Confiança:** 🟢
- **Natureza:** ADR retroativo — decisão inferida do código, dos commits e dos relatórios; não há registro original da decisão.

## Contexto
Parametrizar quem recebe cada aviso de WhatsApp sem dar poderes de compra/recebimento.

## Decisão
`cotador` cota (RLS em 033) e recebe `COMPRADOR_COTAR`; `expedicao` recebe `EXPEDICAO_RECEBIMENTO`. Valores novos de `app_role` entram por `ALTER TYPE … ADD VALUE` isolado.

## Evidências
Commits 77eaf4e, 6232a12, b87d67a; migrações 032–034.

## Consequências
O guard de `/approval` não inclui `admin` e `expedicao` não tem tela própria; a matriz de acesso cresce por papel (`permissions.md`).
