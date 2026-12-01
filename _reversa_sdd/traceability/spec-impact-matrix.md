# Spec Impact Matrix — VPRequisições

> Arquiteto · Lê-se por linha: **se eu mudar a linha, o que preciso rever nas colunas**.
> ● impacto direto (quebra se não for atualizado) · ○ impacto indireto (conferir) · — nenhum
> Fonte: grep de imports, `CLAUDE.md`, comentários "duplicado em…" e CHANGELOG. 🟢 confirmado · 🟡 inferido.

## 1. Componentes que mudam em conjunto (acoplamento declarado)

| Se mudar… | …revise obrigatoriamente | Por quê | Conf. |
|---|---|---|---|
| `module_data` de M1/M2/M5/M6 (rota) | `features/pdf/template.ts` (bloco do módulo), `routes/movimentacoes.tsx` (`ModuleDataSection`), tela de cotação/aprovação/compra (M5: `m5-freight-summary`), `gestor/api.ts` (M1 `items`), testes `pdf/__tests__/template.test.ts` | PDF e painéis têm blocos manuais; já houve PDF do M2 vazio (#81) | 🟢 |
| `module_data` de M3/M4 | `pdf/template.ts` (cai no dump genérico) | sem bloco dedicado | 🟢 |
| Faixas de alçada (`tier1_max/tier2_max`) | `lib/approval.ts`, `finalizeQuotation*`, `saveM1ItemBidsClient`, `saveItemQuotes`, `correctQuotationPriceClient`, SQL `can_approve_level`, `quick_decide_approval`, `settings`, painel admin, `analytics/approvals-by-level` | regra em TS e em SQL | 🟢 |
| Metas de SLA por etapa | `035_sla_breach_notifications.sql`, `analytics/api.ts::STAGE_TARGETS`, badges em `movimentacoes`/`logs` | duplicadas (comentado no SQL) | 🟢 |
| Códigos de ação de `audit_logs` | `lib/audit-actions.ts`, `pdf/template.ts::actionLabel`, `movimentacoes::mapActionToDescription`, `analytics::stageInstances`, `035` (`GESTOR_APPROVED`, `APPROVAL_REQUESTED`, `APPROVAL_GRANTED`, `PURCHASE_CONFIRMED`), `updateRequisition` (3 ações de recusa) | tempos, SLA e reabertura leem ações por nome | 🟢 |
| Valor/ordem de `requisition_status` | enum SQL, `lib/requisitions.ts` (`STATUS_LABELS`, `OPEN_STATUSES`), RLS por status, `035`, filtros de `movimentacoes`, WhatsApp, VP Click | status é usado como string em muitos pontos | 🟢 |
| Papel novo em `app_role` | `ALTER TYPE` isolado, `AccessGuard` por rota, sidebar, `auth-context` (`AppRole`), RLS (`has_any_role`), `admin.tsx`, WhatsApp (`getUserIdsByRole`) | cotador/expedição exigiram tudo isso | 🟢 |
| Estágios de WhatsApp | `notifySchema` (zod), `notifyWhatsappStage`, gatilhos nas rotas, `whatsapp_notification_log`, SLA em SQL, M7 | enum fechado em zod | 🟢 |
| Pontos de disparo de notificação | `vpclick/server.ts` **e** `whatsapp/server.ts` ("mesmos pontos de disparo") | espelham-se | 🟢 |
| `decide_approval_items` / `quick_decide_approval` | `approvals/client.ts`, `quick-link.server.ts`, `aprovar.$token.tsx`, `approval.tsx`, testes `quick-link.server`, `item-decisions` | duas decisões com regras iguais | 🟢 |
| `lib/env.ts` | `.env.example`, `DEPLOY_HOSTINGER.md`, secrets das Edge Functions, `deploy.yml`, painel Hostinger | variável ausente derruba o boot | 🟢 |
| `flowType`/`supabase-browser.ts` | SSO do portal (`sso-proxy`) | PKCE quebra o hash `#access_token` | 🟢 |
| `scripts/build.mjs` | `deploy.yml`, painel Hostinger, `version.json`/`build-info.generated.ts`, `version-check.ts` | pipelines concorrentes | 🟢 |

## 2. Matriz feature × feature (quem depende de quem)

Linhas: feature alterada · Colunas: feature potencialmente afetada.
Legenda das colunas: **Req**=requisicoes (M1–M6) · **Cot**=cotação · **Apr**=aprovação · **Cmp**=compra · **Rec**=recebimento · **Ges**=gestor · **Adm**=admin · **Ana**=analytics · **Log**=auditoria/logs/movimentações · **Omi**=Omie · **Wpp**=WhatsApp/SLA · **Pdf**=PDF · **M7** · **Aut**=auth/papéis

| Alterada ↓ / Afetada → | Req | Cot | Apr | Cmp | Rec | Ges | Adm | Ana | Log | Omi | Wpp | Pdf | M7 | Aut |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| **Req** (`module_data`, status) | — | ● | ○ | ○ | ○ | ● | — | ○ | ● | ○ | ○ | ● | — | — |
| **Cot** | ○ | — | ● | ○ | — | — | ○ | ● | ● | ○ | ● | ● | — | ○ |
| **Apr** | — | ● | — | ● | — | — | ● | ● | ● | ○ | ● | ● | — | ● |
| **Cmp** | — | — | ○ | — | ● | — | — | ● | ● | — | ● | ● | — | ○ |
| **Rec** | ○ | — | — | ● | — | — | — | ● | ● | — | ● | ● | — | ○ |
| **Ges** | ● | ● | — | — | — | — | ● | ● | ● | — | ● | — | — | ● |
| **Adm** (papéis, alçadas, depto) | ○ | ● | ● | ● | ● | ● | — | ○ | — | — | ● | — | — | ● |
| **Ana** | — | — | — | — | — | — | — | — | ○ | — | — | — | — | ● |
| **Log / audit-actions** | ○ | ○ | ○ | ○ | ○ | ○ | — | ● | — | — | ● | ● | — | — |
| **Omi** | ● | ○ | ● | — | — | — | — | — | ○ | — | — | — | — | — |
| **Wpp / SLA** | — | — | ○ | — | ○ | ○ | ○ | ● | ○ | — | — | — | ● | — |
| **Pdf** | — | — | — | — | — | — | — | — | ● | — | — | — | ● | — |
| **M7** | — | — | — | — | — | — | — | — | — | — | ● | ● | — | — |
| **Aut / papéis** | ○ | ● | ● | ● | ● | ● | ● | ● | ● | ○ | ● | ○ | ○ | — |

## 3. Banco → código (impacto de uma migração)

| Objeto SQL | Código que o consome | Ao alterar |
|---|---|---|
| `requisitions.status` (enum) | `lib/requisitions.ts`, `features/*`, RLS, `035` | enum, rótulos, filtros e SLA |
| `approvals` (+ trigger 025) | `approvals/client`, `quotations/client`, `quick-link`, `analytics` | correção de preço e reabertura |
| `approval_items`, `requisition_items` | `decide_approval_items`, cotação, compra, recebimento por item | RPC e telas V3–V5 |
| `settings` | `getTierThresholds`, `admin.tsx` | alçadas |
| `profiles.approver_id`, `department_managers` | trigger de carimbo, `gestor/api`, `admin` | quem dá ciência |
| `audit_logs` | quase tudo (ver §1) | contrato de ações |
| `comando_*` | `features/comando`, `pedido-comando.$token`, PDF do M7 | M7 |
| `omie_*` | `estoque-omie.tsx`, Edge Functions, `pg_cron` | sugestão de compra |
| `whatsapp_notification_log`, `sla_notifications`, `central_eventos_outbox` | WhatsApp, SLA, Central | observabilidade |

## 4. Cobertura de testes por componente impactado

| Componente | Testes existentes | Risco se mudar |
|---|---|---|
| Aprovação por item / link rápido / parcial | `item-decisions`, `quick-link.server`, `partial-approval` | baixo |
| Analytics por nível | `approvals-by-level` | baixo |
| PDF | `template.test.ts` | médio (só alguns módulos) |
| Auth | `auth-context.test.tsx` | médio |
| Env, número, CSV, versão | `env`, `number`, `csv-and-entities`, `version-check` | baixo |
| Rotas M1, módulos, workflows | `m1-products`, `modules`, `workflows` (testam estruturas e utilitários, 🟡 não o fluxo real) | médio |
| **Cotação, Compra, Recebimento, Gestor, Admin, Movimentações, M7, WhatsApp server, Omie** | **nenhum teste dedicado** | **alto** |
| RPCs, triggers, RLS, SLA em SQL | nenhum (sem testes de banco) | **alto** |
