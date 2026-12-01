# whatsapp-sla-links-rapidos, Design Técnico

> Spec `design.md` da unit **WhatsApp, SLA e links rápidos**: o COMO.
> Fontes lidas por inteiro: `src/features/whatsapp/*.ts`, `src/features/approvals/quick-link{,.server}.ts`, `src/routes/aprovar.$token.tsx`, `database/028`, `035`, `036`, `038`. Não lidos: `quick-link.server.test.ts`, os testes das mensagens, o conteúdo das chamadas em cada tela.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Interface

### Rota pública

| Rota | Arquivo | Acesso | Observação |
|------|---------|--------|------------|
| `/aprovar/$token` | `src/routes/aprovar.$token.tsx` | **Sem login**, validado pelo token | `noindex,nofollow`; título "Aprovação rápida \| VerticalParts". 🟢 |

### Server functions 🟢 (`createServerFn`, chave de serviço, **nenhuma verifica sessão**)

| Função | Método | Entrada (zod) | Saída | Arquivo |
|--------|--------|---------------|-------|---------|
| `notifyWhatsappStage` | POST | `stage` (12), `requisitionId` (uuid), `ticketNumber`, `title`, `module`, `requesterName`, `requesterId?` (uuid), `requesterDepartment?`, `totalValue?`, `rejectionReason?`, `rejectedItems?` (≤500 × 300), `approvedCount?`, `supplierName?` (≤200) | `{ok: true}` sempre | `whatsapp/server.ts` |
| `getQuickApproval` | GET | `token` (20–200 caracteres) | `QuickApprovalPreview` | `approvals/quick-link.ts` |
| `decideQuickApproval` | POST | `token`, `decision` (`approved`/`rejected`), `notes?` (≤1000) | `{newStatus, ticketNumber, requisitionId}` ou erro em português | `approvals/quick-link.ts` |

### Funções e módulos

| Símbolo | Assinatura | Retorno | Observação |
|---------|-----------|---------|------------|
| `notifyWhatsappClient` | `(input: WhatsappNotifyInput)` | `Promise<void>` | Envoltório da server function; chamar com `void … .catch`. 🟢 |
| `sendWhatsappText` | `(number, text, ctx)` | `void` | Só dígitos; sem chave: pula; `fetch` `POST /message/sendText/<instância>` com `apikey`. 🟢 |
| `logAttempt` | `(entry)` | `void` | Grava em `whatsapp_notification_log`; nunca lança. 🟢 |
| `sendToAll` | `(numbers, text, ctx)` | `void` | Paralelo; sem destinatário grava `skipped_no_number`. 🟢 |
| `getUserIdsByRole`, `getUserIdsByRoleAndTier` | `(role[, tier])` | `string[]` | `user_roles` (com `approval_tier`). 🟢 |
| `resolveLiderUserIds` | `(requesterId, department)` | `string[]` | `profiles.approver_id` ou `department_managers`. 🟢 |
| `getWhatsappNumbers`, `getWhatsappRecipients` | `(userIds)` | números / `{userId, number}[]` | `profiles.whatsapp_number`. 🟢 |
| `resolveRequesterName`, `resolveRequesterProfileId` | `(requisitionId)` | texto / uuid | Preenchem o que o front não enviou. 🟢 |
| `getTierThresholds` | `()` | `{tier1_max, tier2_max}` | `settings`; padrões de `DEFAULT_TIER_THRESHOLDS`. 🟢 |
| `buildPartialApprovalMessage`, `partialApprovalItemLabel` | ver arquivo | texto | Até 15 itens listados. 🟢 |
| `buildReturnedForInfoMessage` | `({ticketNumber, title, reason, baseUrl})` | texto | 🟢 |
| `createApprovalQuickLink` | `(approvalId, approverId)` | token em claro | `randomBytes(32)`, hash SHA-256, `expires_at` +24 h. 🟢 |
| `hashQuickToken` | `(token)` | hex | `node:crypto`; só servidor (arquivo `.server.ts`). 🟢 |
| `quick_decide_approval` (SQL) | `(p_token_hash, p_decision, p_notes)` | `jsonb` | `SECURITY DEFINER`; `execute` só `service_role`. 🟢 |
| `private.sla_active_breaches` (SQL) | `()` | tabela de vencidos | `SECURITY DEFINER`; `execute` só `service_role`. 🟢 |
| `private.sla_check_and_notify` (SQL) | `()` | `void` | `SECURITY DEFINER`; `execute` só `postgres`. 🟢 |

### Tabelas 🟢

| Tabela | Campos principais | Acesso |
|--------|-------------------|--------|
| `whatsapp_notification_log` | `stage`, `requisition_id` (`set null`), `ticket_number`, `recipient_number`, `status` (`sent`, `error`, `skipped_no_apikey`, `skipped_no_number`), `http_status`, `error_detail` | Leitura `admin`; escrita pela chave de serviço |
| `sla_notifications` | `(requisition_id, stage)` chave, `last_notified_at` | Leitura `admin`; escrita pela função do banco |
| `approval_quick_links` | `token_hash` único, `approval_id`, `approver_id`, `expires_at`, `used_at`, `used_decision` | Sem política (só chave de serviço) |

### Configuração

| Variável | Padrão no código | Onde |
|----------|------------------|------|
| `EVOLUTION_API_URL` | `http://72.61.48.156:8080` | `server.ts:27` |
| `EVOLUTION_APIKEY` | vazio (pula o envio) | `server.ts:30` |
| `EVOLUTION_INSTANCE` | `pv360` | `server.ts:33` |
| `VPREQ_BASE_URL` | `https://maroon-dove-178367.hostingersite.com` | `server.ts:36` |
| URL, chave, instância e base do SLA | fixas **dentro da função SQL** (`evo_apikey := ''`; base `https://vprequisicoes.vpsistema.com`) | `035:147-150` |

## Fluxo Principal

### A. Aviso por etapa (ex.: aprovação pendente)
1. A tela de estágio conclui a ação e chama `notifyWhatsappClient({stage, …})` sem esperar (`void`). 🟢
2. `notifyWhatsappStage` valida o corpo, completa o nome do solicitante se vier vazio e, conforme a etapa, resolve destinatários (papel, alçada, líder, solicitante). 🟢
3. Para `APROVACAO_PENDENTE`: calcula a alçada pelo valor e pelos limites de `settings`, lista os `aprovador` do nível, busca a linha de `approvals` da requisição e, **por aprovador**, emite um link rápido e monta a mensagem (link rápido + link do sistema). 🟢
4. `sendWhatsappText` envia por `fetch` à Evolution e `logAttempt` grava o resultado. 🟢
5. Para o solicitante, envia o aviso de confirmação com etapa de log própria. 🟢
6. Qualquer exceção vira `console.warn` e um registro `error`; a resposta é `{ok: true}`. 🟢

### B. Decisão pelo link rápido
1. O aprovador toca no link `/aprovar/<token>`; a página chama `getQuickApproval`. 🟢
2. O servidor calcula o hash, lê o link, a aprovação, a requisição, os itens e os fornecedores vencedores; devolve a prévia ou um status de indisponibilidade. 🟢
3. O aprovador toca em Aprovar, ou em Reprovar (campo de motivo obrigatório) e confirma. 🟢
4. `decideQuickApproval` chama o RPC `quick_decide_approval` com a chave de serviço. 🟢
5. A função do banco bloqueia link, aprovação e requisição, valida expiração, uso, estado, alçada e etapa, atualiza itens, aprovação, requisição, grava a trilha e marca o link como usado, em **uma transação**. 🟢
6. A página mostra "Aprovado" ou "Reprovado" e **do navegador** dispara VPClick e WhatsApp (`COMPRA_APROVADA`, `REQUISITANTE_APROVADO_FINANCEIRO` ou `REQUISITANTE_REPROVADO_FINANCEIRO`). 🟢

### C. Aviso de SLA
1. `pg_cron` roda `sla_check_and_notify()` de 4 em 4 h. 🟢
2. `sla_active_breaches()` calcula a etapa atual e o início por requisição aberta, compara com a meta (24/72/72/48/168 h) e filtra: vencido, atraso até meta + 168 h, sem aviso nos últimos 20 h. 🟢
3. Para cada vencido: monta a mensagem; se não há número, grava `skipped_no_number`; se `evo_apikey` é vazio, `skipped_no_apikey`; senão `net.http_post` à Evolution e grava `sent`. 🟢
4. Em todos os casos faz `upsert` em `sla_notifications` com `now()`. 🟢

## Fluxos Alternativos

- **Sem `EVOLUTION_APIKEY`:** `skipped_no_apikey` no log; o fluxo segue. 🟢
- **Número vazio ou sem destinatário:** `skipped_no_number`. 🟢
- **Evolution responde erro HTTP:** `error` com status e até 500 caracteres do corpo. 🟢
- **Falha de rede:** `error` com a mensagem. 🟢
- **Falha ao gravar o log:** `console.warn`, nunca derruba o envio. 🟢
- **Falha ao emitir o link rápido:** mensagem com o link comum do sistema (pede login). 🟢
- **Aprovação sem linha em `approvals`:** envia só o link do sistema. 🟢
- **Link inválido, usado, expirado, decidido ou requisição fora de `APROVAÇÃO`:** prévia com mensagem; a decisão recusa com o texto do banco. 🟢
- **Aprovador sem alçada na hora:** erro "Você não tem alçada para aprovar o nível N." 🟢
- **Reprovar sem motivo:** bloqueado na página e no banco. 🟢
- **Falha de carga da página:** "Não foi possível carregar a requisição. Tente novamente." 🟢
- **Falha dos avisos após a decisão:** `console.warn`; a tela já mostrou o sucesso. 🟢
- **SLA sem chave:** o ticket é marcado como notificado mesmo assim. 🟢

## Dependências

- **Evolution API** (WhatsApp) por HTTP; `net.http_post` (`pg_net`) no SQL; `pg_cron`. 🟢
- `@/lib/supabase-rest` (leituras e gravação do log, chave de serviço), `@/lib/env` (`getSupabaseEnv`). 🟢
- `@/lib/approval` (`getApprovalLevelForValue`, `DEFAULT_TIER_THRESHOLDS`): alçada. 🟢
- `node:crypto` (token e hash), em arquivo só de servidor. 🟢
- Tabelas: `user_roles` (com `approval_tier`), `profiles` (`approver_id`, `whatsapp_number`), `department_managers`, `requisitions`, `approvals`, `approval_items`, `requisition_items`, `quotation_suppliers`, `settings`, `audit_logs`. 🟢
- Funções do banco: `private.has_any_role` (RLS dos logs). 🟢
- `@/features/vpclick/client` (`notifyVpClickClient`): chamado pela página do link. 🟢
- Consumidores: `approval.tsx` (12 chamadas), `quoting.tsx` (5), `aprovar.$token.tsx` (3), `requisitions/client.ts`, `purchasing`, `receipt`, `products`, `trips`, `services`, `maintenance`, `freight`, `rental` (1 cada). 🟢

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Aviso é efeito colateral: nunca lança, nunca bloqueia | `server.ts:9`, `:438-452` | 🟢 |
| Log persistente de toda tentativa, porque o `console` do servidor era inacessível | `028:1-9` | 🟢 |
| SLA em SQL com `pg_cron`, para não depender do app | `server.ts:11-14`; `035` | 🟢 |
| Detecção de SLA com metas **copiadas** do Analytics (cópia declarada) | `035:4-8` | 🟢 |
| Janela de 7 dias além da meta para não avisar "coisa de meses atrás" | `035:22-27` | 🟢 |
| Frequência de ~20 h para tolerar o jitter do cron de 4 h | `035:10-14` | 🟢 |
| Link de aprovação: token aleatório com só o hash no banco, uso único, expiração, amarrado a aprovação e aprovador, decisão em função `SECURITY DEFINER` | `036:7-16` | 🟢 |
| Decisão do ticket inteiro; parcial só pelo sistema logado | `036:18-20`; `aprovar.$token.tsx:221-229` | 🟢 |
| Prazo de 24 h gravado na emissão; a migração 038 só mudou a mensagem | `038:6-11` | 🟢 |
| Falha ao emitir o link cai para o link comum, sem perder o aviso | `server.ts:335-347` | 🟢 |
| A página pública dispara os avisos pós-decisão do navegador | `aprovar.$token.tsx:65-89` | 🟢 |
| Alçada do aprovador revalidada no banco, sem depender de `auth.uid()` | `036:85-100` | 🟢 |
| Mensagens como funções puras testáveis (parcial, devolução) | `partial-approval.ts`; `returned-for-info.ts` | 🟢 |
| Valores padrão de ambiente no código (URL, instância, base) | `server.ts:27-41` | 🟢 |

## Estado Interno

- **Servidor (app):** nenhum; cada chamada resolve destinatários e envia. 🟢
- **Banco:** `whatsapp_notification_log` (histórico), `sla_notifications` (último aviso por ticket e etapa), `approval_quick_links` (ciclo de vida do link: criado, usado, expirado). 🟢
- **Página do link:** `preview`, `loadError`, `rejecting`, `notes`, `saving`, `error`, `done`; nada persiste no navegador. 🟢
- **Agendador:** `pg_cron` guarda o agendamento `sla-breach-check-4h`. 🟢

## Observabilidade

- Toda tentativa de envio do app e do SLA grava em `whatsapp_notification_log` (somente `admin` lê). 🟢
- `console.warn` no servidor para falha de envio, de log, de emissão de link e de resolução de destinatários; `console.warn` no navegador para falha de aviso pós-decisão. 🟢
- A trilha de auditoria marca a decisão por link com `details.via = "whatsapp_quick_link"`. 🟢
- Sem métrica de entrega (a Evolution só confirma o aceite, e o SLA nem isso); sem alerta de "envios parados"; sem tela para ver o log. 🟡

## Riscos e Lacunas

- 🔴 Função de avisos sem autenticação, e a página pública depende dessa abertura.
- 🔴 Chave da Evolution vazia no SQL do SLA; estado em produção desconhecido; o ticket é marcado como notificado mesmo sem envio.
- 🔴 URL em HTTP sem TLS, IP e instância fixos; bases de URL diferentes entre app e SQL.
- 🟡 Avisos pós-decisão (link rápido) saem do navegador e se perdem se a página fechar.
- 🟡 Autoaprovação pelo link; links antigos coexistem; sem limite de tentativas na prévia.
- 🟡 Conteúdo digitado sem escape ou limite nas mensagens; telefone sem código do país.
- 🟡 Cópias das metas (SLA), dos limites de alçada e do "24 horas"; definição de vencido divergente entre Monitor e SQL.
- 🟡 Envio do SLA assíncrono (`sent` sem confirmação); só o solicitante é avisado.
- 🔴 `quick-link.server.test.ts`, testes de mensagens e as chamadas por tela não foram lidos; `quick_decide_approval` e o SQL do SLA sem teste visível.
