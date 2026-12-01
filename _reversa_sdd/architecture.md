# Arquitetura — VPRequisições

> Arquiteto · Síntese de `inventory`, `code-analysis`, `data-dictionary`, `domain`, `state-machines`, `permissions`, `adrs/`.
> Diagramas: [`c4-context.md`](c4-context.md) · [`c4-containers.md`](c4-containers.md) · [`c4-components.md`](c4-components.md) · [`erd-complete.md`](erd-complete.md) · [`traceability/spec-impact-matrix.md`](traceability/spec-impact-matrix.md)

## 1. Resumo
Aplicação full-stack TypeScript (TanStack Start + React 19) em hospedagem Node compartilhada (Hostinger/Passenger), com Supabase como backend (Postgres com RLS, Auth, Storage, Edge Functions, `pg_cron`/`pg_net`). Uma requisição percorre GESTOR → ABERTO → COTAÇÃO → APROVAÇÃO → COMPRA → RECEBIMENTO → CONCLUÍDO. Integra Omie (ERP), WhatsApp (Evolution), portal `vpsistema` (SSO, rastro, Central de Eventos) e VP Click.

## 2. Estilos e princípios observados
| Princípio | Evidência | Conf. |
|---|---|---|
| **Dado central único** (`requisitions` + `module_data` JSONB) em vez de uma tabela por módulo | `001`, rotas | 🟢 |
| **Cliente gordo, servidor fino**: a maior parte da regra de negócio roda no browser sob RLS | `features/*/client.ts` | 🟢 |
| **Transições como efeito colateral**: cada função muda status e grava `audit_logs` | `audit-actions.ts` | 🟢 |
| **Notificação nunca derruba o fluxo** (WhatsApp, VP Click, Central de Eventos, log) | `whatsapp/server.ts` | 🟢 |
| **Tempo e SLA derivados do audit trail** | `035`, `analytics` | 🟢 |
| **Regras críticas no banco quando precisam de atomicidade** (RPC, trigger, `FOR UPDATE`) | `031`, `025`, `036` | 🟢 |
| **Tokens de uso único com hash** para ações sem login | `036`, M7 | 🟢 |

## 3. Integrações externas
| Sistema | Direção | Protocolo | Autenticação | Falha tolerada? | Onde |
|---|---|---|---|---|---|
| **Supabase Auth/PostgREST/Storage** | app ↔ | supabase-js, REST | JWT do usuário; service-role no servidor | não | `lib/supabase-*` |
| **Omie** | app→ e Edge→ | JSON/HTTPS `app.omie.com.br/api/v1/{endpoint}/` | `OMIE_APP_KEY` + `OMIE_APP_SECRET` (obrigatórias) | validação sim/ escrita não | `features/omie`, `sync-omie-*` |
| **Evolution API (WhatsApp)** | app→ e Postgres→ | `POST /message/sendText/{instância}` | header `apikey` | sim (log) | `whatsapp/server.ts`, `035`, M7 |
| **VP Click** | app→ | PostgREST do Supabase do VP Click | service key | sim | `vpclick/server.ts` |
| **Portal vpsistema – SSO** | portal→app | hash `#access_token=` (implicit) | magic link do `sso-proxy` | não | `auth-context`, `supabase-browser` |
| **Portal – rastro de acesso** | app→ | POST/`sendBeacon` p/ Edge `track-activity` | `track_key` no corpo | sim (no-op) | `lib/track-activity.ts` |
| **Central de Eventos** | Postgres→ | `eventos-ingest`, HMAC-SHA256 de `timestamp.corpo` | segredo no Vault | sim (8 retentativas) | `037` |
| **GitHub Actions → Hostinger** | CI→ | SSH :65002 | usuário/senha em secrets | — | `deploy.yml` |

Eventos de domínio **produzidos**: avisos de WhatsApp por etapa (12 estágios), tarefas VP Click por etapa, `requisicao.sla_vencida` (Central). **Consumidos**: nenhum webhook de entrada além do SSO e dos tokens públicos.

## 4. Fluxos transversais
- **Autenticação:** SSO do portal (hash) ou login próprio (`/login`, `/forgot-password`, `/reset-password`); `AuthProvider` carrega perfil e papéis; token vai ao servidor no corpo de POST.
- **Auditoria:** toda transição grava `audit_logs`; falha de gravação é tolerada na maioria dos pontos.
- **Versão:** `version.json` + `build-info.generated.ts` permitem avisar "site desatualizado"; "Atualizar agora" limpa o cache preservando o login.
- **Erros:** tela de erro genérica mostra o detalhe e recarrega sozinha em bundle desatualizado; `translate="no"` evita quebra por tradução automática do navegador.

## 5. Dívidas técnicas
Severidade: 🔴 alta · 🟠 média · 🟡 baixa.

| # | Dívida | Sev. | Evidência |
|---|---|---|---|
| D1 | **24 de 40 server functions sem autenticação** com service-role; 12 delas com chamador real (`updateRequisition`, cotação, Omie, notificações) | 🔴 | `permissions.md` §4 |
| D2 | **Relé de WhatsApp aberto** no M7 (qualquer texto/número) e chave Evolution com padrão fraco no código | 🔴 | `comando/api.ts` |
| D3 | **`audit_logs` com INSERT aberto** a qualquer autenticado, mas usado como fonte de estado/SLA | 🔴 | `005`, ADR-008 |
| D4 | **Schema do repositório ≠ produção** (enum `GESTOR`, policy `rejected→pending`, bucket `comando-anexos`, dois `004_*`) | 🔴 | ADR-016 |
| D5 | **Gravações multi-passo no browser sem transação** (fechar cotação, compra, recebimento, correção de preço); log só `warn` | 🟠 | `quotations/client.ts` etc. |
| D6 | **Valores padrão embutidos**: IP da Evolution, URLs de Hostinger/Supabase, `list_id` do VP Click | 🟠 | `whatsapp/server.ts`, `vpclick/server.ts` |
| D7 | **Regra de SLA duplicada** (SQL × `STAGE_TARGETS`) e **alçada duplicada** (TS × SQL) | 🟠 | `035`, `analytics/api.ts`, `approval.ts`, `036` |
| D8 | **PDF com blocos manuais por módulo**; M3/M4 caem em dump genérico; `actionLabel` local duplicado | 🟠 | `pdf/template.ts` |
| D9 | **Código morto** em `approvals/api.ts`, `purchases/api.ts`, `receipts/api.ts`, `dashboard/api.ts`, `requisitions/api.ts::{list,create}ProductRequisition(s)` (superfície sem chamador, mas exposta) | 🟠 | grep de uso |
| D10 | **Rotas gigantes** (`movimentacoes` 2422, `analytics` 1898, `freight` 1781, `approval` 1770, `quoting` 1763 linhas) com pouco teste; 21 arquivos de teste no total | 🟠 | `inventory.md` §8 |
| D11 | **Analytics sem checagem de papel**; consultas com `limit=10000` sem paginação | 🟠 | `analytics/api.ts` |
| D12 | **Chave anon do Supabase embutida** nos 4 agendamentos Omie; chave Omie antiga permanece no histórico do Git (rotação pendente) | 🟠 | `013…022`, CHANGELOG #128 |
| D13 | **Resquícios do template Lovable/Cloudflare** (`wrangler.jsonc`, `@cloudflare/vite-plugin`, `bun.lockb`) e nome de pacote genérico `tanstack_start_ts` | 🟡 | `package.json` |
| D14 | **Dois pipelines de deploy concorrentes** (Actions por SSH e painel Hostinger) | 🟠 | ADR-015 |
| D15 | **`RASCUNHO` e `CANCELADO` sem fluxo**; migrações sem ferramenta (arquivos numerados soltos, não `supabase/migrations`) | 🟡 | `001`, ADR-016 |
| D16 | **Vulnerabilidades de dependência** reportadas pelo `npm audit` (não detalhadas aqui) | 🟡 | `npm install` |

## 6. Pontos fortes
- Auditoria completa por transição e rótulos centralizados; timeline e PDF a partir dos mesmos logs.
- Segurança bem feita nos pontos críticos de dinheiro: link rápido (hash, uso único, TTL, alçada revalidada), RPC atômica, trigger anti-adulteração de aprovação decidida.
- Documentação operacional rica (CHANGELOG + 19 relatórios de incidente com causa raiz).
- Build resiliente (backup/restore de `dist/`), aviso de versão, tela de erro informativa.
- Regras de negócio com testes unitários onde foram extraídas (`approvals-by-level`, `item-decisions`, `quick-link.server`, `partial-approval`, `returned-for-info`, `number`, `csv-and-entities`).

## 7. Lacunas 🔴
L1 (enum `GESTOR`), L3 (RLS real), L8 (bucket do M7), L10 (corpo das Edge Functions), L13/L14 (formulários e telas restantes), uso de `RASCUNHO`/`CANCELADO`, aprovador substituto, e alçada para requisição sem valor.
