# ADR-015 — Build resiliente: backup/restore de `dist/` e limites de paralelismo

- **Status:** Aceita
- **Data aproximada:** 2026-08-18 (reconstruída pelo histórico do Git)
- **Confiança:** 🟢
- **Natureza:** ADR retroativo — decisão inferida do código, dos commits e dos relatórios; não há registro original da decisão.

## Contexto
Dois pipelines (GitHub Actions por SSH e painel Node.js da Hostinger) competem pelos mesmos limites; um build falho derrubou a produção em 18/08.

## Decisão
`scripts/build.mjs` carrega o `.env` da Hostinger, grava `build-info`/`version.json`, limita `GOMAXPROCS`/memória e restaura `dist/` se o build falhar; o workflow valida `require('./server.js')` como o Passenger e aplica fallback `boot.cjs`.

## Evidências
Commits 6dd442c, dba0fe0, c304333, d1b5658; relatório 2026-08-18-deploy-outage.

## Consequências
Variáveis ausentes derrubam o boot (`requireEnv` lança). `OMIE_*` passaram a ser obrigatórias (#128).
