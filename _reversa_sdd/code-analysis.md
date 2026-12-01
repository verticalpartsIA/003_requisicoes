# Análise de código — VPRequisições

> Arqueólogo · Sessão 1 · Commit `02e0eab` · Nível: Completo
> Escala: 🟢 CONFIRMADO (lido no código) · 🟡 INFERIDO · 🔴 LACUNA (não lido / requer validação)
> Cobertura desta sessão: núcleo do fluxo (criação → cotação → aprovação → compra → recebimento), gestor, SLA, links rápidos, WhatsApp, modelo de dados, RLS, formas de `module_data`. Pendências na seção 12.

---

## 1. Arquitetura de execução 🟢

Dois caminhos de acesso a dados coexistem:

| Caminho | Onde | Identidade | Proteção |
|---|---|---|---|
| **Browser + RLS** | `supabaseBrowser` em `features/*/client.ts` e nas rotas | sessão do usuário | RLS + triggers + RPCs do Postgres |
| **Server function + service-role** | `createServerFn` em `features/*/api.ts` / `server.ts` → `supabaseRest()` | service-role (bypassa RLS) | só o que o código verificar (`verifyAccessToken` + checagem de papel) |

`verifyAccessToken(token)` (`src/lib/server-auth.ts`) chama `GET {SUPABASE_URL}/auth/v1/user` e devolve o id do usuário; é a única forma confiável de saber "quem chama" numa server function. O token vai no **corpo** de POST (nunca em GET, para não vazar em URL).

`src/lib/env.ts`: `requireEnv` lança erro se faltar variável. Lê `import.meta.env` (browser) e depois `process.env` (SSR). `getOmieEnv()` exige `OMIE_APP_KEY`/`OMIE_APP_SECRET` sem valor padrão.

---

## 2. Máquina de estados da requisição 🟢

`requisitions.status` (enum `requisition_status`; `GESTOR` foi adicionado depois de 001, ver Lacuna L1):

```
            criação (M1..M6; M7 é separado)
                │
                ▼
            GESTOR ──(gestorApprove)──► ABERTO ──(cotador salva fornecedores)──► COTAÇÃO
               │                           ▲                                        │
        (gestorReject)                     │ reenvio após                 (finalizeQuotation /
               ▼                           │ devolução/reprovação           saveItemQuotes)
           REJEITADO ◄─────────────────────┘                                        ▼
               ▲      ◄── returnQuotationForInfo (de COTAÇÃO)                  APROVAÇÃO
               │      ◄── APPROVAL_REJECTED (todos os itens reprovados)             │
               │                                                       approve/decide_approval_items
               │                                                                    ▼
               │                                                                 COMPRA ◄──────────┐
               │                                        confirmPurchase(requires_receipt)           │
               │                                          ├─ false ─► CONCLUÍDO                     │
               │                                          └─ true ──► RECEBIMENTO                   │
               │                                                          │                         │
               │                                       registerReceipt(condition)                   │
               │                                          ├─ ok ──────► CONCLUÍDO                   │
               │                                          └─ damaged/mismatch ──────────────────────┘
        (RASCUNHO e CANCELADO existem no enum; uso não confirmado — L2)
```

Transições e quem as executa:

| De → Para | Função | Onde roda | Regra |
|---|---|---|---|
| (novo) → `GESTOR` | `createProductRequisitionClient` (M1); rotas dos demais módulos | browser/RLS | M1 nasce `GESTOR`. Ticket `M#-000000` gerado por trigger `generate_ticket_number` |
| `GESTOR` → `ABERTO` | `gestorApprove` | server (service-role) | `assertCanDecide`: aprovador designado (`requisitions.approver_id`), ou admin, ou (sem aprovador) gestor do departamento. Grava `GESTOR_APPROVED` |
| `GESTOR` → `REJEITADO` | `gestorReject` | server | motivo 1–500 chars. `GESTOR_REJECTED` |
| `ABERTO` → `COTAÇÃO` | `saveQuotationSuppliersClient` | browser | `QUOTATION_STARTED`; se falhar ao sincronizar fornecedores, volta `quotations.status` para `pending` |
| `COTAÇÃO` → `APROVAÇÃO` | `finalizeQuotationClient` / `saveItemQuotes` | browser | vencedor precisa ter preço; calcula `approval_level` por faixa; `upsert approvals` (`onConflict requisition_id`) com `decision=pending`; grava `WINNER_SELECTED` + `APPROVAL_REQUESTED` |
| `COTAÇÃO` → `REJEITADO` | `returnQuotationForInfoClient` | browser | log `QUOTATION_RETURNED_FOR_INFO` é gravado **antes** e propaga erro (sem ele o reenvio não saberia voltar) |
| `APROVAÇÃO` → `COMPRA` | `approveRequisitionClient` / `decide_approval_items` / `quick_decide_approval` | browser / RPC | `APPROVAL_GRANTED` |
| `APROVAÇÃO` → `REJEITADO` | `rejectRequisitionClient` / RPC (todos reprovados) | idem | `APPROVAL_REJECTED` |
| `COMPRA` → `RECEBIMENTO` ou `CONCLUÍDO` | `confirmPurchaseClient` | browser | `requires_receipt` decide; `completed_at` só preenche se concluir |
| `RECEBIMENTO` → `CONCLUÍDO` ou `COMPRA` | `registerReceiptClient` | browser | `condition=ok` conclui; `damaged`/`mismatch` exige `notes` e **devolve para COMPRA** (`redirectedToPurchase`) |
| `REJEITADO` → `ABERTO` | `updateRequisition` (edição) | server | só se a última rejeição em `audit_logs` for `QUOTATION_RETURNED_FOR_INFO` ou `APPROVAL_REJECTED`; rejeição `GESTOR_REJECTED` **não** volta (fica REJEITADO) 🟢 |

Edição incrementa `edition` (1ª, 2ª edição…) e grava `REQUISITION_EDITED`. Para M1 reaberto, itens existentes são atualizados por `product_code` e voltam a `status='pending'`.

---

## 3. Alçadas de aprovação 🟢

`src/lib/approval.ts`: nível por valor total do vencedor — `≤ tier1_max` → 1; `≤ tier2_max` → 2; senão 3. Padrões `1500` e `3500`, lidos de `public.settings` (`tier1_max`, `tier2_max`, editáveis pelo admin); sem configuração cai nos padrões. Aprovador tem `user_roles.approval_tier` (1–3). `private.can_approve_level(n)`: admin ou aprovador com tier ≥ n 🟡 (corpo em 004, lido parcialmente).

**Aprovação por item** (M1 multi-itens e M2): RPC `decide_approval_items(approval_id, decisions[], notes)` — transação única, `SECURITY INVOKER`, bloqueia a linha (`FOR UPDATE`), exige: sessão, aprovação `pending`, alçada, requisição em `APROVAÇÃO`, **todos** os itens decididos sem repetição, motivo se houver reprovado. Resultado: todos reprovados → `rejected`/`REJEITADO`; senão `approved`/`COMPRA`. Aprovação parcial é possível (itens reprovados ficam `status=rejected`).

**Reabertura por correção de preço** (`correctQuotationPriceClient`, migração 025): comprador/admin pode levar aprovação `approved` → `pending`. Trigger `enforce_approvals_reopen_transition` impede alterar `decision`/`total_value`/`approval_level` de uma aprovação já decidida sem voltar a `pending` (compensa o OR entre policies permissivas do Postgres).

---

## 4. Link de aprovação rápida (sem login) 🟢

`approval_quick_links` (migrações 036/038): token aleatório de 32 bytes, **só o hash SHA-256** no banco; amarrado a 1 aprovação + 1 aprovador; uso único (`used_at`); **validade 24 h** (038; a 036 e o texto de erro original diziam 4 h). RLS ligado sem policy (só service-role). Decisão por RPC `quick_decide_approval` (`SECURITY DEFINER`, EXECUTE só para `service_role`): revalida alçada do dono do link, status da aprovação/requisição, exige motivo na reprovação. A decisão é do ticket **inteiro**; aprovação parcial exige abrir `/approval?req=…`.
Rotas: `aprovar.$token.tsx`; server fns `getQuickApproval`/`decideQuickApproval` (sem sessão, protegidas pelo token).

---

## 5. Notificações 🟢

**WhatsApp** (`features/whatsapp/server.ts`, `notifyWhatsappStage`): Evolution API (`EVOLUTION_API_URL`, `EVOLUTION_APIKEY`, `EVOLUTION_INSTANCE`, padrão `pv360`). Nunca lança erro para o chamador; toda tentativa vai para `whatsapp_notification_log` (`sent`/`error`/`skipped_no_apikey`/`skipped_no_number`). Estágios (enum): `LIDER_CIENCIA`, `COMPRADOR_COTAR` (papel `cotador`), `APROVACAO_PENDENTE` (aprovadores do tier calculado + link rápido), `COMPRA_APROVADA`, `REQUISITANTE_CIENCIA_OK`, `REQUISITANTE_REPROVADO_GESTOR`, `REQUISITANTE_DEVOLVIDO_INFO`, `REQUISITANTE_APROVADO_FINANCEIRO`, `REQUISITANTE_REPROVADO_FINANCEIRO`, `REQUISITANTE_APROVADO_PARCIAL`, `REQUISITANTE_COMPRADO`, `EXPEDICAO_RECEBIMENTO`. Números vêm de `profiles.whatsapp_number`.

**VP Click** (`features/vpclick/server.ts`): espelha os mesmos pontos de disparo criando/atualizando tarefas no Supabase do VP Click (status PENDENTE → EM PROGRESSO → AGUARDANDO APROVAÇÃO → APROVADO/REPROVADO → CONCLUÍDO). Também nunca lança erro.

**SLA** (migração 035): `pg_cron` a cada 4 h (`sla-breach-check-4h`) → `private.sla_check_and_notify()` → WhatsApp via `pg_net`. Metas por etapa (h): GESTOR 24 · COTAÇÃO 72 (cobre `ABERTO`+`COTAÇÃO`) · APROVAÇÃO 72 · COMPRA 48 · RECEBIMENTO 168. Só avisa se vencido há **no máximo 168 h** além da meta; no máximo 1 aviso por ticket+etapa a cada 20 h (`sla_notifications`). Início da etapa vem do último `audit_logs` relevante (`GESTOR_APPROVED`, `APPROVAL_REQUESTED`, `APPROVAL_GRANTED`, `PURCHASE_CONFIRMED`). A regra é **duplicada** em `features/analytics/api.ts::STAGE_TARGETS` (comentado como dívida).
**Central de Eventos** (037): trigger copia cada aviso para `central_eventos_outbox`; `private.central_eventos_publicar()` (pg_cron/min) assina HMAC-SHA256 e envia por `pg_net` à API `eventos-ingest`, com até 8 tentativas e espera crescente; **modo sombra**, desligada até existir o segredo no Vault.

---

## 6. Formas de `module_data` (contrato por módulo) 🟢

Fonte: `const moduleData = {` em cada rota (ver `data-dictionary.md` §3).

- **M1 Produtos**: `items[]` (product_code, product_name, quantity, description, technical_specs, brand_preference, model_reference, reference_links[≤5], online_purchase_suggestion, photo_path, stock_snapshot{físico, reservado, disponível, mínimo, máximo}), `delivery_location`, `request_kind` (`consumo`|`revenda`|`estoque`), `revenda`, `pedido_venda_numero`, `pedido_venda_vendedor`. Itens vão também para `requisition_items`.
- **M2 Viagens**: travelers[], origem/destino, datas, `transport_mode`, voo (classe/horário/bagagem), hotel (noites), carro local (diárias), `purposes[]` (OBRA exige `project_number`), `short_notice_justification`.
- **M3 Serviços**: `service_type`, `scope_of_work`, `deliverables`, `execution_location`, `measurement_criteria`, `pre_negotiated_price`, `milestones`.
- **M4 Manutenção**: `equipment_name`, `equipment_tag`, `sector`, `maintenance_type`, `machine_down`.
- **M5 Frete**: endereços, veículo, obra (`project_number`, cliente, supervisor), carga (`elevator_items[]`, peso, dimensões, frágil, valor declarado, seguro), recebedor, descarga (local/data/horário/restrições), autorização de prefeitura, fotos.
- **M6 Locação**: `categories[]`, `specs`, `quantity`, obra, ART (`needs_art`, `art_status`, `needs_security_induction`, `client_norm_path`), `start_date`/`end_date`/`rental_days`, `delivery_location`, `long_rental`.
- **M7 Quadro de Comando**: tabelas próprias; `respostas` JSONB por seção (`comerciais, motor, encoder, botoeira, porta_cabina, porta_pavimento, distancias, observacoes`).

⚠️ O PDF tem blocos manuais por módulo (M1/M2/M5/M6); M3/M4 caem num dump genérico (`Object.entries`) — ver L7.

---

## 7. Perfis e permissões (RBAC) 🟢/🟡

Papéis (`app_role`): `admin`, `solicitante`, `comprador`, `aprovador`, `almoxarife` (001) + `cotador` (032) + `expedicao` (034). Sidebar e `AccessGuard` (front):

| Rota | Papéis permitidos |
|---|---|
| `/approval` | `aprovador` (⚠️ admin não incluso no guard; ver L5) |
| `/purchasing` | `admin`, `comprador` |
| `/quoting` | `admin`, `comprador`, `cotador` |
| `/receipt` | `admin`, `almoxarife` |

RLS (002/033): `requisitions` visível a dono (`created_by`/`requester_profile_id`) ou papéis `admin/comprador/cotador/aprovador/almoxarife`; atualizações por papel (`owner`, `comprador`, `aprovador`, `almoxarife`); `quotations`/`quotation_suppliers` geridos por `admin/comprador/cotador`; `approvals` insert por comprador, update pelo aprovador com alçada; `purchases` por comprador; `receipts` por almoxarife; `settings` leitura autenticada, escrita só admin. ⚠️ A migração 001 criou policies `*_authenticated_all` (`using (true)`); 002 as substitui — confirmar no banco real (L3).

`AccessGuard` é só UX: a segurança real depende de RLS (caminho browser) ou de checagem manual (server fns).

---

## 8. Integração Omie 🟢/🟡

`features/omie/api.ts` chama `https://app.omie.com.br/api/v1/{endpoint}/` com retry. Operações: `ConsultarProduto`, `ListarPosEstoque` (físico/reservado/mínimo; paginado, trava `MAX_PAGINAS=100`), custo médio (`cmc`; Omie não distingue "sem custo" de 0 → tratado como `null`), `criarRequisicaoCompraOmie` (**escrita** no ERP). Cache/sugestão de compra: tabelas `omie_*`, 4 Edge Functions e 4 jobs `pg_cron` (013/014/019/022). 🔴 Edge Functions e lógica de sugestão de lote (020/021) não lidas nesta sessão.

---

## 9. M7 — Quadro de Comando 🟡

Fluxo: usuário interno cria `comando_pedidos` (token + `numero_documento` gerados no banco) → envia link por WhatsApp (`enviarWhatsAppComando`) → cliente abre `/pedido-comando/$token` (sem login), preenche seções, anexa arquivos → `respondido`. Status: `rascunho → enviado → visualizado → respondido`, com `reaberto_*`. Link expira em 7 dias (`COMANDO_LINK_EXPIRATION_DAYS`). Auditoria em `comando_auditoria` (evento, IP, user-agent). Todas as server fns de M7 são sem sessão por desenho; a proteção é o token. 🔴 Validação de token/expiração/limites de upload não lida em detalhe (L8).

---

## 10. Achados relevantes (candidatos a ADR / issue) 🟢

1. **Server functions sem autenticação que escrevem com service-role.** Das 40 `createServerFn`, 24 não verificam sessão (e `getAnalytics`/`getApprovalsByLevel` verificam sessão mas não papel). Estão **em uso** pelo app: `updateRequisition` (edita qualquer requisição por id, sem checar dono/papel/status), `saveQuotationSuppliers`, `saveQuotationProposals`, `finalizeQuotation` (rota `/quoting`), `criarRequisicaoCompraOmie` e as demais `omie/*` (escrita/consulta no ERP), `notifyWhatsappStage`, `notifyVpClickStage`. As de `approvals/api.ts`, `purchases/api.ts`, `receipts/api.ts`, `dashboard/api.ts`, `requisitions/api.ts::{list,create}ProductRequisition(s)` e `listQuotationQueue`/`returnQuotationForInfo` **não são importadas por nenhuma tela** (código morto; o app usa os `client.ts` com RLS). Contraste: `deleteRequisition`, `admin/server.ts`, `gestor/api.ts`, `analytics`, `logs` verificam token. (Relatório de 2026-09-18 trata de escalonamento de privilégio em server fn de admin; este padrão aparenta ser o mesmo risco nas demais — validar.)
2. **Fluxo multi-passo no browser sem transação**: `finalizeQuotationClient`, `confirmPurchaseClient`, `registerReceiptClient` fazem vários `UPDATE/INSERT` separados; falha no meio deixa estado parcial (o log de auditoria é só `console.warn`). A exceção é `decide_approval_items` (RPC atômica) e `quick_decide_approval`.
3. **`audit_logs` como máquina de estado**: a volta de `REJEITADO` para `ABERTO` depende do último log; se o log faltar, o ticket fica preso (por isso `returnQuotationForInfoClient` propaga erro).
4. **Segredos e hosts embutidos como padrão**: IP da Evolution API (`72.61.48.156:8080`), URL base `maroon-dove-178367.hostingersite.com`, URL e `list_id` do Supabase do VP Click e URL do Supabase de produção como fallback em `vpclick/server.ts`. A migração 035 deixa `evo_apikey` vazio "para preencher antes de aplicar" (ou seja, a chave pode ter sido colocada direto na função no banco — verificar sem expor o valor).
5. **Relé de WhatsApp aberto**: `enviarWhatsAppComando` (M7) envia qualquer texto a qualquer número, sem sessão, pelo número da empresa; a chave da Evolution tem valor padrão fraco no código.
6. **Regra duplicada**: SLA em SQL (035) × `STAGE_TARGETS` (analytics); rótulos de ação centralizados em `audit-actions.ts`, mas PDF tem blocos por módulo.
7. **Chave antiga do Omie no histórico do git** (CHANGELOG #128): foi removida do código, mas segue no histórico; a rotação no Omie é uma ação pendente do time.

---

## 11. Estruturas de dados chave

Ver `data-dictionary.md`.

## 12. Aprofundamento (sessão 1b) 🟢

### 12.1 Administração (`features/admin`, `routes/admin.tsx`)
- **Papéis e alçadas** são gravados pelo **browser** (RLS) em `user_roles` (`saveAdminUserRolesClient`): exige ≥1 papel ativo; admin não remove o próprio papel `admin`; todo `aprovador` precisa de `approval_tier`; `approval_tier` é zerado para os demais papéis. Quem pode escrever é decidido pela policy `user_roles_manage_admin` (002).
- **Ações que exigem service-role** (`admin/server.ts`, com `verifyAccessToken` + `assertIsAdmin`): `setUserActive` (ban de 87600 h no GoTrue + `profiles.active`; não inativa a si mesmo) e `deleteUserAccount` (limpa `profiles.approver_id` e `department_managers` do alvo e apaga a conta; não exclui a si mesmo).
- Departamento por usuário (`setUserDepartmentClient`) e gestores por departamento (`department_managers`) também pelo browser.

### 12.2 Movimentações (`routes/movimentacoes.tsx`, 2422 linhas)
Lista/monitor de todos os tickets com filtros (módulo, etapa, SLA, atalhos Todos/Abertos/Cotação/Aprovação/Concluído), busca, deep-links `?ticket=` e `?module=`, painel lateral com as etapas **V1–V5** lidas ao vivo de `requisitions`, `quotations`, `approvals`, `purchases`, `receipts`, `audit_logs`, e exportação PDF/CSV/JSON. Ações no painel: **editar/reenviar** ticket REJEITADO (mostra motivo e quem recusou: último evento entre `GESTOR_REJECTED`, `QUOTATION_RETURNED_FOR_INFO`, `APPROVAL_REJECTED`), **duplicar** e **excluir** (botão só para `admin`; a exclusão real é server fn com checagem). Status do SLA: `ok` / `warning` / `breach` (aviso a partir de 75 % da meta, segundo `analytics`).

### 12.3 Analytics (`features/analytics/api.ts`)
`getAnalytics` e `getApprovalsByLevel` verificam o token, **mas não checam papel**: qualquer usuário autenticado recebe dados da empresa inteira (service-role). Períodos 30d/3m/6m/12m com comparação opcional. Tempo por etapa vem do **audit trail** (`GESTOR_APPROVED`, `APPROVAL_REQUESTED`, `APPROVAL_GRANTED|REJECTED`, `PURCHASE_CONFIRMED`, `RECEIPT_REGISTERED`); estágio atual via `currentStageInfo`; "em risco" = decorrido > 75 % da meta; `STAGE_TARGETS` (24/72/72/48/168 h) duplica o SQL de SLA. "Aprovações por nível": decisão mais recente por requisição no período, datas em horário de Brasília, consulta limitada a 10 000 linhas (`limit=10000`, sem paginação — 🟡 risco de truncar).

### 12.4 Cotação — multi-vencedor, correção de preço, itens
- **`saveM1ItemBidsClient`** (M1 multi-itens): propostas por item de vários fornecedores (até 3 por item, 🟡 limite imposto na UI); apaga propostas que sumiram do envio, `upsert` de todas (`id` sempre presente para não quebrar o PostgREST), `is_winner` marca a escolhida; total = soma dos **vencedores**; `approvals` por `upsert`; `approval_items` só dos vencedores (`onConflict approval_id,item_id`; colunas `item_type`, `supplier_name`, `price`, `decision`); itens vencedores → `requisition_items.status='quoted'`; requisição → APROVAÇÃO.
- **`saveItemQuotes`** (M2 voo/hotel/carro/produto, 1 fornecedor por item, ação `M2_QUOTE_COMPLETED`): mesmo desenho.
- **`correctQuotationPriceClient`**: só com requisição em COMPRA e aprovação `approved`; exige motivo e preços > 0; recalcula total e nível; reabre a aprovação para `pending` (`QUOTATION_PRICE_CORRECTED`).

### 12.5 PDF (`features/pdf/template.ts`, 606 linhas) 🟢
Blocos dedicados para **M1, M2, M5, M6**; **M3 e M4 caem no `Object.entries(moduleData)`** (campos crus). Existe um `actionLabel` local em `template.ts:8`, apesar de o CLAUDE.md dizer que o mapa foi unificado em `audit-actions.ts` — confirmar se é só um wrapper (🟡). M5 lê também `additional_equipment`, campo que não aparece na lista de `moduleData` lida em `freight.tsx` (🟡).

### 12.6 M7 — Quadro de Comando (`features/comando/api.ts`) 🟢
Token (≥10 chars) busca `comando_pedidos`; `rascunho` bloqueia; **expira** por `expires_at`; primeiro acesso muda `enviado → visualizado` e grava auditoria (IP/UA); `respondido` é imutável (reabertura é ação interna). Anexos: ≤ 10 MB, em base64, para o bucket `comando-anexos` (**o bucket não é criado em `database/`** — 🔴), caminho `<token>/<timestamp>_<nome sanitizado>`, sem lista de tipos permitidos; `removerAnexoPublico` não confere expiração. **`enviarWhatsAppComando` não exige sessão nem valida destinatário**: aceita qualquer telefone e qualquer texto (até 4000 chars) e envia pelo WhatsApp da empresa; a chave da Evolution tem um **valor padrão fraco embutido no código**.

### 12.7 Omie — sugestão de compra 🟢/🟡
- `omie_purchase_lot_config`: lote mínimo/múltiplo **só vale depois de `confirmado=true`** pelo comprador; a sugestão (021) só aparece quando a **mesma quantidade surge em ≥2 pedidos** (moda com frequência ≥2; só 19 % dos produtos).
- Cobertura alvo = **90 dias + lead time do fornecedor** (só com curva A/B/C e média de vendas > 0); tudo arredondado **para cima** (`ceil`).
- Edge Functions (Deno) `sync-omie-*` (948 linhas): paginam o Omie **sequencialmente** (o Omie recusa chamadas concorrentes do mesmo método), orçamento de ~100 s por invocação, encadeiam-se via `EdgeRuntime.waitUntil`, ciclo "órfão" após 30 min; cursores em `omie_sync_cursor`/`omie_velocity_cursor`.
- Agenda (`pg_cron` → `pg_net` → Edge): estoque seg–sex, de hora em hora, 11–21 UTC; velocidade de vendas diária 12:00 UTC; pedidos de compra diário 12:30 UTC; histórico semanal, domingo 06:00 UTC.
- ⚠️ Os 4 agendamentos têm um **JWT de papel `anon`** embutido na migração (chave pública por desenho; validade até 2036). Qualquer pessoa com a chave anon pública pode, em tese, disparar a sincronização (🟡 verificar se as funções validam algo além do JWT).

### 12.8 Sessão e rastro de acesso 🟢/🟡
`auth-context.tsx`: só marca o usuário como carregado depois de buscar perfil e papéis; eventos `SIGNED_IN`/`TOKEN_REFRESHED` do mesmo usuário apenas atualizam a sessão (evita desmontar o app ao voltar para a aba). Detecta sessão de recuperação (`type=recovery`). `track-activity.ts` envia `enter`/`exit` (`sendBeacon` na saída) para a Edge Function do portal `vpsistema`, autenticado por `VITE_TRACK_ACTIVITY_KEY` **no corpo**; sem a variável vira no-op. 🔴 O SSO descrito em `docs/reports/2026-09-16-sso-portal-vpsistema.md` ainda não foi lido.

---

## 13. Pendências restantes do Arqueólogo

| ID | Item | Status |
|---|---|---|
| L1 | Migração que adicionou `GESTOR` ao enum `requisition_status` (ausente em `database/`; 016 já o usa) | 🔴 |
| L2 | Uso real de `RASCUNHO` e `CANCELADO` | 🔴 |
| L3 | RLS efetivo em produção (001 × 002 × 005) — validar via MCP Supabase | 🔴 |
| L4 | `private.can_approve_level` e trigger `stamp_requisition_approver` (corpos) | 🟡 |
| L5 | `/approval` com guard só `aprovador` (admin entra?) | 🟡 |
| L8 | Bucket `comando-anexos`: criação, política, público/privado | 🔴 |
| L10 | Corpo completo das 4 Edge Functions e das views/funções de sugestão (014/017/020/021) | 🟡 |
| L11 | SSO com o portal `vpsistema` — **resolvido** (ADR-009: `sso-proxy` + fluxo implícito; projetos Supabase distintos) | 🟢 |
| L12 | `server.js`, `boot.cjs`, `scripts/build.mjs` em detalhe | 🟡 |
| L13 | Rotas de formulário (`trips`, `freight`, `rental`, `products`): validações, uploads (`travel-docs`) | 🟡 |
| L14 | `routes/estoque-omie.tsx`, `index.tsx`, `logs.tsx`, `features/logs/api.ts` | 🟡 |
