# Inventário — VPRequisições

> Gerado pelo Scout em 2026-11-29 · Commit analisado: `02e0eab` (`main` = `origin/main` do repositório `verticalpartsIA/003_requisicoes`)
> Escala de confiança: 🟢 CONFIRMADO · 🟡 INFERIDO · 🔴 LACUNA

## 1. Visão geral 🟢

Plataforma interna de requisições/compras da VerticalParts. Uma requisição nasce num módulo **M1–M7** e percorre as etapas **V2 Cotação → V3 Aprovação → V4 Compra → V5 Recebimento**. Frontend e backend leve no mesmo projeto (TanStack Start), dados e autenticação no Supabase (Postgres + RLS + Edge Functions), integração com Omie (ERP), WhatsApp, portal central `vpsistema` (SSO, rastro de acesso, Central de Eventos) e VP Click.

| Módulo | Rota | Conteúdo |
|---|---|---|
| M1 | `products.tsx` | Produtos (Estoque Omie ou item novo) |
| M2 | `trips.tsx` | Viagens |
| M3 | `services.tsx` | Serviços |
| M4 | `maintenance.tsx` | Manutenção |
| M5 | `freight.tsx` | Frete (formulário estruturado) |
| M6 | `rental.tsx` | Locação |
| M7 | `comando.tsx` + `pedido-comando.$token.tsx` | Quadro de Comando (especificação de painel de elevador), form público por token |

Etapas: `quoting.tsx` (V2), `approval.tsx` + `aprovar.$token.tsx` (V3; link rápido por token), `purchasing.tsx` (V4), `receipt.tsx` (V5).
Transversais: `movimentacoes.tsx`, `analytics.tsx`, `logs.tsx`, `admin.tsx`, `estoque-omie.tsx`, `index.tsx` (dashboard), `login/forgot/reset-password`.

## 2. Estrutura de pastas (sem `node_modules`, `.git`, `dist`, `.reversa*`) 🟢

```
01_VP_Requisicoes/
├── src/
│   ├── routes/            # 23 rotas TanStack Router (~22,3 mil linhas) + __tests__
│   ├── features/          # 16 domínios (~9,4 mil linhas): api.ts (server fn) / client.ts (browser)
│   │   ├── admin, analytics, approvals, auth, comando, dashboard, gestor, logs,
│   │   └── omie, pdf, purchases, quotations, receipts, requisitions, vpclick, whatsapp
│   ├── components/        # access-guard, app-sidebar, tickets-table, ui/ (47 componentes shadcn/Radix)
│   ├── lib/               # approval, audit-actions, env, supabase-browser/rest, server-auth, csv, ...
│   ├── hooks/ test/ router.tsx routeTree.gen.ts (gerado) styles.css
├── database/              # 001–038 migrações SQL (39 arquivos; 004 duplicado)
├── supabase/functions/    # 4 Edge Functions: sync-omie-{purchase-history,purchase-orders,sales-velocity,stock}
├── docs/                  # estoque-omie.md, m7-quadro-comando/, reports/ (19 relatórios)
├── scripts/build.mjs      # build com backup/restore de dist/
├── server.js, boot.cjs, start.cjs   # servidor Node (Passenger/Hostinger)
├── .github/workflows/deploy.yml
├── public/                # logo-vp.png, boot-video.mp4
├── reversaclaude/         # canal de conversa entre sessões (leiame.md)
└── CHANGELOG.md, README.md, DEPLOY_HOSTINGER.md, CLAUDE.md
```

Tamanho por feature (linhas de .ts/.tsx): quotations 1650 · analytics 879 · approvals 862 · pdf 789 · comando 678 · omie 639 · whatsapp 583 · purchases 578 · vpclick 461 · logs 430 · requisitions 430 · admin 438 · receipts 383 · gestor 355 · auth 254 · dashboard 205.

## 3. Linguagens (arquivos versionados, exceto ferramentas Reversa) 🟢

| Linguagem | Arquivos |
|---|---|
| TSX | 86 |
| TypeScript | 78 |
| SQL | 39 |
| Markdown | 23 |
| JSON | 5 |
| JS/CJS/MJS | 5 |
| Outros (yml, toml, png, mp4, lockb) | 6 |

Total: ~249 arquivos versionados. Linguagem principal: **TypeScript (React 19)**.

## 4. Pontos de entrada 🟢

- App: `src/routes/__root.tsx`, `src/router.tsx`; roteamento por arquivos em `src/routes/` (`routeTree.gen.ts` é gerado — não editar).
- Servidor de produção: `server.js` (HTTP Node servindo `dist/client` + SSR de `dist/server`), fallback `boot.cjs`; `start.cjs`.
- Funções de servidor: `createServerFn` em 16 arquivos de `features/*/` (service-role, `supabaseRest()`).
- Edge Functions: `supabase/functions/sync-omie-*/index.ts`.
- Build: `scripts/build.mjs` → `vite build` (`@lovable.dev/vite-tanstack-config`).
- Deploy alternativo Cloudflare: `wrangler.jsonc` 🟡 (resquício do template Lovable; produção real é Hostinger).

## 5. Configuração e variáveis de ambiente 🟢

`.env.example` (só nomes): `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY`, `PORT`, `HOST`, `APP_ORIGIN`, `DEFAULT_REQUESTER_NAME/EMAIL/DEPARTMENT`, `VITE_TRACK_ACTIVITY_KEY`. Além delas o código/CHANGELOG exige `OMIE_APP_KEY` e `OMIE_APP_SECRET` (obrigatórias desde #128; também secrets das Edge Functions). 🟡 outras variáveis (WhatsApp, VP Click, Central de Eventos) serão confirmadas pelo Arqueólogo.

Outros: `tsconfig.json`, `tsr.config.json`, `eslint.config.js`, `components.json` (shadcn), `vitest.config.ts`, `bunfig.toml`.

## 6. CI/CD e infraestrutura 🟢

- `.github/workflows/deploy.yml`: em push na `main`, SSH na Hostinger (porta 65002), `git reset --hard origin/main`, `npm ci`, `npm run build`, valida `require('./server.js')` como o Passenger, aplica fallback `boot.cjs`, imprime diagnósticos (`hbuilds/current`, logs, nomes de variáveis).
- Segundo pipeline independente: painel Node.js da Hostinger (webhook próprio) → `hbuilds/versions/<uuid>/`, servido pelo Passenger. Competem por recursos (ver `docs/reports/2026-08-18-deploy-outage-esbuild-envvars.md`).
- Sem Dockerfile/docker-compose. Sem ambiente de staging evidente 🟡.

## 7. Banco de dados (superficial — detalhe fica para o Data Master) 🟢

Migrações em `database/` (não em `supabase/migrations/`), numeradas 001–038; há dois arquivos `004_*` (`004_approval_tiers_and_admin.sql` e `004_user_roles_tier_settings.sql`) 🟢.

Tabelas encontradas: `profiles`, `user_roles`, `requisitions`, `requisition_items`, `quotations`, `quotation_suppliers`, `approvals`, `approval_items`, `purchases`, `receipts`, `audit_logs`, `settings`, `department_managers`, `omie_stock_cache`, `omie_sync_cursor`, `omie_products_staging`, `omie_sales_velocity`, `omie_velocity_cursor`, `omie_velocity_staging`, `omie_purchase_orders`, `omie_purchase_pending`, `omie_purchase_lot_config`, `comando_pedidos`, `comando_anexos`, `comando_auditoria`, `whatsapp_notification_log`, `sla_notifications`, `approval_quick_links`, `central_eventos_outbox`.

Buckets de storage: `travel-docs` (008), `requisition-pdfs` (012). Jobs `pg_cron` (019, 022, 035, 037) e `pg_net`/Vault (037). Papéis adicionais: `cotador` (032–033), `expedicao` (034).

🔴 LACUNA: não há `supabase/migrations/` nem `config.toml`; o estado real do banco de produção só é confirmável via MCP Supabase.

## 8. Testes 🟢

- Vitest 4 + jsdom + Testing Library; setup em `src/test/`.
- 21 arquivos de teste, em `__tests__/` ao lado do código: rotas (analytics, index, logs, m1-products, modules, workflows), features (analytics, approvals, auth, logs, pdf, whatsapp), lib (csv/entities, env, number, version-check), componentes (sidebar, tickets-table), router-error.
- Cobertura estimada: baixa a média; as rotas grandes (`movimentacoes`, `freight`, `approval`, `quoting`, `trips`) não têm teste dedicado 🟡. Sem relatório de cobertura configurado.

## 9. Documentação existente 🟢

`README.md`, `CHANGELOG.md` (histórico detalhado, fonte rica de regras de negócio), `DEPLOY_HOSTINGER.md`, `docs/estoque-omie.md`, `docs/m7-quadro-comando/` (formulário HTML de referência), 19 relatórios em `docs/reports/` (incidentes, SSO, escalonamento de privilégio em server fn, WhatsApp/links rápidos, multi-vencedor M1, etc.).

## 10. Observações para os próximos agentes

1. `module_data` (JSONB) em `requisitions` é a fonte da forma de cada módulo; o contrato real está em cada `src/routes/<módulo>.tsx` (`const moduleData = {`).
2. `src/features/pdf/template.ts` tem blocos manuais por módulo (M1/M2/M5/M6) que podem divergir das rotas.
3. `src/lib/audit-actions.ts` é a fonte única dos códigos de ação de auditoria.
4. Existem dois padrões de acesso a dados (browser+RLS vs. server fn service-role): a matriz de permissões deve cobrir ambos.
5. Fluxos assíncronos relevantes: SLA (035), links rápidos (036/038), Central de Eventos (037), sync Omie (cron).
6. Segurança: histórico do git contém chaves antigas do Omie (CHANGELOG #128) — apontar no relatório de lacunas, sem reproduzir valores.
