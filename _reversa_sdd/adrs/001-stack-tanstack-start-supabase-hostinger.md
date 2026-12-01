# ADR-001 — Stack: TanStack Start + Supabase, servido por Node/Passenger na Hostinger

- **Status:** Aceita
- **Data aproximada:** 2026-05-01 (reconstruída pelo histórico do Git)
- **Confiança:** 🟢
- **Natureza:** ADR retroativo — decisão inferida do código, dos commits e dos relatórios; não há registro original da decisão.

## Contexto
O projeto nasceu como template Lovable (`@lovable.dev/vite-tanstack-config`, `wrangler.jsonc`) e foi levado à Hospedagem compartilhada da Hostinger.

## Decisão
Frontend e funções de servidor no mesmo app TanStack Start (React 19); dados, auth e storage no Supabase; `server.js` (HTTP Node) serve `dist/client` e o SSR de `dist/server`; `boot.cjs`/`start.cjs` compatibilizam com o Phusion Passenger (ESM).

## Evidências
Commits 13d85a2 (integração Supabase + servidor Node), 9a75145 (`start.cjs` para Passenger), 25fc67e (diagnóstico do 503), d1b5658 (memória do build), ddaad9b/bb285ae (env no browser).

## Consequências
O app roda em ambiente Node compartilhado, com limites de processo; `wrangler.jsonc` e `bun.lockb` são resquícios. O build compete por recursos (ver ADR-015).
