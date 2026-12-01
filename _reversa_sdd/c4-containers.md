# C4 — Nível 2: Containers

```mermaid
C4Container
  title VPRequisições — Containers

  Person(user, "Usuários internos")
  Person(cli, "Cliente final (M7)")

  System_Boundary(app, "VPRequisições (Hostinger, Node 22 / Passenger)") {
    Container(spa, "SPA React 19", "TanStack Router + Tailwind 4 + shadcn/Radix", "Wizards M1–M7, V2–V5, admin, analytics")
    Container(ssr, "Servidor Node", "server.js (SSR) + createServerFn", "Funções de servidor com service-role; integra Omie, WhatsApp, VP Click")
    Container(pdf, "Gerador de PDF", "html2canvas-pro + jsPDF (no navegador)", "Renderiza HTML por módulo e envia ao Storage")
  }

  System_Boundary(sb, "Supabase (projeto do VPRequisições)") {
    ContainerDb(db, "Postgres + RLS", "SQL 001–038", "requisitions, quotations, approvals, purchases, receipts, audit_logs, comando_*, omie_*")
    Container(auth, "GoTrue (Auth)", "JWT", "Usuários, sessão, magic link do SSO")
    Container(stor, "Storage", "S3-like", "travel-docs, requisition-pdfs, comando-anexos, fotos")
    Container(edge, "Edge Functions (Deno)", "sync-omie-stock / purchase-orders / purchase-history / sales-velocity", "Sincronização do Omie por páginas")
    Container(cron, "pg_cron + pg_net + Vault", "Postgres", "SLA a cada 4 h, sync Omie, publicação na Central de Eventos")
  }

  System_Ext(omie, "Omie ERP")
  System_Ext(evo, "Evolution API (WhatsApp)")
  System_Ext(portal, "Portal vpsistema (Supabase próprio)")
  System_Ext(vpc, "VP Click (Supabase próprio)")

  Rel(user, spa, "HTTPS")
  Rel(cli, spa, "HTTPS /pedido-comando/$token")
  Rel(spa, db, "supabaseBrowser (RLS), RPC decide_approval_items", "PostgREST")
  Rel(spa, auth, "login, refresh, getUser", "GoTrue")
  Rel(spa, stor, "upload/leitura", "Storage API")
  Rel(spa, ssr, "createServerFn (POST/GET)", "HTTP")
  Rel(spa, pdf, "chama")
  Rel(pdf, stor, "grava PDF", "requisition-pdfs")
  Rel(ssr, db, "supabaseRest (service-role)", "PostgREST")
  Rel(ssr, auth, "verifyAccessToken; admin ban/delete", "GoTrue admin")
  Rel(ssr, omie, "ConsultarProduto, ListarPosEstoque, IncluirReq (produtos/requisicaocompra)", "JSON")
  Rel(ssr, evo, "sendText", "REST")
  Rel(ssr, vpc, "tarefas", "PostgREST")
  Rel(ssr, stor, "anexos M7", "service-role")
  Rel(cron, edge, "net.http_post (Bearer anon)")
  Rel(edge, omie, "sequencial, retry")
  Rel(edge, db, "cache, cursores, staging", "service-role")
  Rel(cron, evo, "aviso de SLA", "net.http_post")
  Rel(cron, portal, "eventos HMAC", "eventos-ingest")
  Rel(portal, spa, "#access_token (SSO)")
```

## Decisões por container
| Container | Tecnologia | Observação |
|---|---|---|
| SPA | React 19, TanStack Router (arquivos em `src/routes`) | `routeTree.gen.ts` gerado |
| Servidor Node | `server.js` ESM; fallback `boot.cjs`/`start.cjs` | `GOMAXPROCS` e memória limitados no build |
| Postgres | Supabase; esquemas `public` e `private` (funções `SECURITY DEFINER`) | RLS em todas as tabelas conhecidas |
| Edge | Deno; `EdgeRuntime.waitUntil` encadeia invocações | orçamento ~100 s |
| PDF | no navegador | M7 com template próprio |
| Auth | GoTrue, `flowType: implicit` | projetos Supabase **distintos** do portal e do VP Click |

## Três projetos Supabase 🟢
VPRequisições (`vvgcrhtm…`, padrão de URL em `vpclick/server.ts`), VP Click (`sfpnjwll…`) e portal (`ubdkoqxf…`, `track-activity`). Identificados por prefixo; sem confirmar qual é qual além do que o código declara. 🟡
