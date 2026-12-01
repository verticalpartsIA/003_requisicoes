# C4 — Nível 3: Componentes

> Dois containers detalhados: a SPA/servidor Node (código TypeScript) e o Postgres (funções e jobs).

## 1. SPA + servidor Node (`src/`)

```mermaid
flowchart TB
  subgraph Routes["src/routes (23 rotas)"]
    R1[M1–M6: products, trips, services, maintenance, freight, rental]
    R2[quoting V2 · approval V3 · purchasing V4 · receipt V5]
    R3[movimentacoes · logs (Monitor SLA) · analytics · admin · estoque-omie · index]
    R4[comando + pedido-comando/$token · aprovar/$token]
    R5[login · forgot/reset-password · __root]
  end
  subgraph Features["src/features (cliente: client.ts · servidor: api.ts/server.ts)"]
    F1[requisitions]
    F2[quotations]
    F3[approvals + quick-link]
    F4[purchases]
    F5[receipts]
    F6[gestor]
    F7[admin]
    F8[analytics · logs · dashboard]
    F9[omie]
    F10[whatsapp · vpclick]
    F11[comando + pdf-template]
    F12[pdf]
    F13[auth-context]
  end
  subgraph Lib["src/lib"]
    L1[supabase-browser · supabase-rest · server-auth · auth-token-client]
    L2[env · approval · audit-actions · requisitions · number · csv · html-entities]
    L3[track-activity · version-check · m5-freight-summary]
  end
  subgraph UI["src/components"]
    C1[access-guard · app-sidebar · tickets-table]
    C2[ui/ — 47 componentes shadcn]
  end

  R1 --> F1
  R2 --> F2 & F3 & F4 & F5
  R3 --> F6 & F7 & F8 & F9 & F12
  R4 --> F3 & F11
  F1 & F2 & F3 & F4 & F5 & F6 & F7 & F8 --> L1
  F2 & F3 --> L2
  F1 & F2 & F3 & F4 & F5 --> F10
  F12 --> L2
  R5 --> F13 --> L1
  Routes --> UI
```

| Componente | Responsabilidade | Dependências-chave |
|---|---|---|
| `routes/<módulo>.tsx` | Wizard de criação/edição; define a forma de `module_data` | `requisitions/client`, `omie/client`, `whatsapp/client`, `pdf` |
| `features/requisitions` | `updateRequisition` (reabertura/edição), `deleteRequisition`, `createProductRequisitionClient` | `supabase-rest`, `server-auth` |
| `features/quotations` (1650 linhas) | Fornecedores, propostas, vencedor, multi-vencedor M1, itens M2, correção de preço | `lib/approval`, `settings` |
| `features/approvals` | Aprovação total/por item, RPC atômica, link rápido | `decide_approval_items`, `quick_decide_approval` |
| `features/purchases` / `receipts` | Compra (V4) e recebimento (V5, parcial por item) | `audit_logs` |
| `features/gestor` | Fila e decisão de ciência | `verifyAccessToken`, `department_managers` |
| `features/admin` | Papéis, alçadas, departamentos, inativar/excluir | `user_roles`, GoTrue admin |
| `features/analytics` / `logs` | Indicadores, SLA, timeline | `audit_logs`, `STAGE_TARGETS` |
| `features/omie` | Consulta e escrita no ERP; estoque ativo | `lib/env` (`getOmieEnv`) |
| `features/whatsapp` | Avisos por etapa + log | Evolution, `profiles.whatsapp_number` |
| `features/vpclick` | Espelho de tarefas por etapa | Supabase do VP Click |
| `features/comando` | M7: formulário público, anexos, PDF próprio | Storage `comando-anexos` |
| `features/pdf` | HTML por módulo → PDF no navegador | `audit-actions`, Storage |
| `features/auth` | Sessão, papéis, SSO por hash | `supabase-browser` |
| `lib/audit-actions` | Fonte única de rótulos/etapas de auditoria | usado por logs, movimentações, PDF |

Padrão recorrente (🟢): `client.ts` (browser/RLS) + `api.ts` (server fn) por feature. O app usa quase só os `client.ts`; boa parte dos `api.ts` de approvals/purchases/receipts/dashboard é código sem chamador.

## 2. Postgres (funções, triggers e jobs)

```mermaid
flowchart LR
  subgraph Triggers
    T1[generate_ticket_number]
    T2[stamp_requisition_approver]
    T3[set_audit_actor]
    T4[enforce_approvals_reopen_transition]
    T5[set_updated_at x7]
    T6[handle_new_user]
    T7[central_outbox_sla]
  end
  subgraph Funcoes["Funções / RPC"]
    P1[decide_approval_items — INVOKER]
    P2[quick_decide_approval — DEFINER, só service_role]
    P3[private.has_role · has_any_role · can_approve_level · can_view_requisition]
    P4[private.sla_active_breaches · sla_check_and_notify]
    P5[private.central_eventos_publicar · conferir]
    P6[gerar_token_comando · gerar_numero_documento_comando]
  end
  subgraph Jobs["pg_cron"]
    J1[sla-breach-check-4h]
    J2[central_eventos_publicar — 1 min]
    J3[sync-omie-stock — hora cheia 11–21 UTC seg–sex]
    J4[sync-omie-sales-velocity — diário]
    J5[sync-omie-purchase-orders — diário]
    J6[sync-omie-purchase-history — semanal]
  end
  J1 --> P4
  J2 --> P5
  T7 --> P5
  J3 & J4 & J5 & J6 -->|net.http_post| Edge[Edge Functions sync-omie-*]
```

## 3. Edge Functions `sync-omie-*` (Deno) 🟡
Mesma estrutura: `omiePost` com retry para "requisição concorrente", cursor persistido (`omie_sync_cursor`/`omie_velocity_cursor`), staging, orçamento de tempo e reencadeamento por `EdgeRuntime.waitUntil`. Corpo detalhado das quatro: 🔴 L10.
