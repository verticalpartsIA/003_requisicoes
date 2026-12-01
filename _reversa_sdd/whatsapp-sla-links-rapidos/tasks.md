# whatsapp-sla-links-rapidos, Tarefas de Implementação

> Sequência executável para reimplementar a unit WhatsApp, SLA e links rápidos (avisos por etapa, aviso de SLA em SQL e link de aprovação rápida) a partir do legado.
> Referências: `requirements.md` (RN/RF) e `design.md` desta pasta. O lado do V3 do link rápido está também na unit `aprovacao`.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.
> Tarefas marcadas **(correção)** ou **(melhoria)** não reproduzem o legado: tratam um risco registrado e dependem de decisão.

## Pré-requisitos

- [ ] Evolution API acessível, com instância e chave; variáveis `EVOLUTION_API_URL`, `EVOLUTION_APIKEY`, `EVOLUTION_INSTANCE`, `VPREQ_BASE_URL`. 🟢
- [ ] Supabase com `pg_cron` e `pg_net`; esquema `private` e função `private.has_any_role`/`has_role`. 🟢
- [ ] Tabelas `profiles` (com `whatsapp_number`, `approver_id`), `user_roles` (com `approval_tier`), `department_managers`, `settings` (`tier1_max`, `tier2_max`), `approvals`, `approval_items`, `requisition_items`, `quotation_suppliers`, `audit_logs`. 🟢
- [ ] Enums e papéis `cotador`, `comprador`, `aprovador`, `expedicao`. 🟢
- [ ] `lib/approval` (`getApprovalLevelForValue`, `DEFAULT_TIER_THRESHOLDS`), `lib/supabase-rest`, `lib/env`. 🟢
- [ ] Telas de estágio prontas para chamar `notifyWhatsappClient` (unidades dos estágios). 🟢

## Tarefas

### Banco

- [ ] T-01, Criar `whatsapp_notification_log` (estágio, requisição com `set null`, ticket, número, status entre `sent`/`error`/`skipped_no_apikey`/`skipped_no_number`, status HTTP, detalhe, data) com índices e leitura só para `admin`.
  - Origem no legado: `database/028`
  - Critério de pronto: usuário comum não lê; o servidor grava com a chave de serviço.
  - Confiança: 🟢

- [ ] T-02, Criar `sla_notifications` (chave `requisition_id` + `stage`, `last_notified_at`), leitura `admin`, sem escrita por usuário.
  - Origem: `035:29-47`
  - Critério de pronto: só a função do banco escreve.
  - Confiança: 🟢

- [ ] T-03, Criar `private.sla_active_breaches()` (etapa atual, início pelo último evento da trilha, metas 24/72/72/48/168 h, atraso entre a meta e meta + 168 h, sem aviso nas últimas 20 h) com `execute` só para `service_role`.
  - Origem: `035:51-135`
  - Critério de pronto: ticket 30 h em GESTOR entra; 300 h em COTAÇÃO não entra; ticket avisado há menos de 20 h não entra.
  - Confiança: 🟢

- [ ] T-04, Criar `private.sla_check_and_notify()` (monta a mensagem, pula sem número ou sem chave com o status certo, envia por `net.http_post`, grava no log e atualiza `sla_notifications`) e agendar `0 */4 * * *`.
  - Origem: `035:139-194`
  - Critério de pronto: os três ramos geram log; `sla_notifications` é atualizada em todos. **Credenciais e endereços não ficam no corpo da função (ver T-24).**
  - Confiança: 🟢

- [ ] T-05, Criar `approval_quick_links` (hash único, aprovação e aprovador com `cascade`, `expires_at`, `used_at`, `used_decision`) sem políticas e sem acesso a `anon`/`authenticated`.
  - Origem: `036:22-38`
  - Critério de pronto: só a chave de serviço lê e escreve.
  - Confiança: 🟢

- [ ] T-06, Criar `quick_decide_approval(p_token_hash, p_decision, p_notes)` (`SECURITY DEFINER`, `execute` só para `service_role`): bloquear link, aprovação e requisição; validar decisão, expiração, uso, estado, alçada do dono, etapa `APROVAÇÃO` e motivo na reprovação; atualizar itens, aprovação, requisição e trilha com `via = "whatsapp_quick_link"`; marcar o link como usado; devolver status, ticket e id. Mensagem de expiração com 24 h.
  - Origem: `036:40-163`, `038`
  - Critério de pronto: casos de aceitação do `requirements.md`; segunda chamada com o mesmo link falha.
  - Confiança: 🟢

### Servidor: envio e destinatários

- [ ] T-07, Configuração e envio: `evolutionApiUrl/Key/Instance`, `vpreqBaseUrl` (sem barra final), `sendWhatsappText` (só dígitos, sem número ou sem chave pula, `POST /message/sendText/<instância>` com `apikey`, status e corpo no erro) e `logAttempt` (nunca lança).
  - Origem: `src/features/whatsapp/server.ts:27-123`
  - Critério de pronto: cada ramo grava o status correto; falha ao gravar o log só gera aviso.
  - Confiança: 🟢

- [ ] T-08, Resolução de destinatários: por papel, por papel + nível de alçada, líder (aprovador designado ou gestores do departamento), números e pares usuário→número, nome e perfil do solicitante pela requisição, limites de alçada de `settings`.
  - Origem: `server.ts:125-237`
  - Critério de pronto: líder sem aprovador designado cai nos gestores do departamento; limites ausentes usam os padrões.
  - Confiança: 🟢

- [ ] T-09, `sendToAll` (paralelo; sem destinatário grava `skipped_no_number`).
  - Origem: `server.ts:201-213`
  - Critério de pronto: falha de um número não impede os outros.
  - Confiança: 🟢

- [ ] T-10, Montadores de mensagem: aprovação parcial (até 15 itens, resumo "+N outro(s)", motivo, orientação), rótulo de item, devolução por falta de informação.
  - Origem: `partial-approval.ts`; `returned-for-info.ts`
  - Critério de pronto: os casos dos testes existentes passam.
  - Confiança: 🟢

- [ ] T-11, `notifyWhatsappStage` (`POST`, validação `zod` das 12 etapas e dos campos) com o ramo de cada etapa e os destinatários da RN-12; avisos extras ao solicitante com etapas de log próprias; nunca lança e responde `{ok: true}`.
  - Origem: `server.ts:241-453`
  - Critério de pronto: cada etapa envia ao destinatário certo; erro de resolução gera log `error`.
  - Confiança: 🟢

- [ ] T-12, Emissão do link rápido no `APROVACAO_PENDENTE`: um token por aprovador da alçada, mensagem com link rápido e link do sistema, queda para o link comum se a emissão falhar.
  - Origem: `server.ts:319-361`; `quick-link.server.ts`
  - Critério de pronto: dois aprovadores recebem tokens diferentes; sem linha em `approvals`, vai só o link do sistema.
  - Confiança: 🟢

- [ ] T-13, `createApprovalQuickLink` e `hashQuickToken` (32 bytes `base64url`, SHA-256, `QUICK_LINK_TTL_HOURS = 24`), em arquivo só de servidor.
  - Origem: `quick-link.server.ts:12-34`
  - Critério de pronto: só o hash vai ao banco; o token em claro só é devolvido a quem emitiu.
  - Confiança: 🟢

- [ ] T-14, Cliente `notifyWhatsappClient` e tipos `WhatsappStage`/`WhatsappNotifyInput`.
  - Origem: `whatsapp/client.ts`
  - Critério de pronto: assinatura compatível com as telas existentes.
  - Confiança: 🟢

### Servidor e tela: link rápido

- [ ] T-15, `getQuickApproval` (GET): validar token (20–200), ler link, aprovação, requisição, itens e fornecedores vencedores; devolver prévia ou `invalid`/`used`/`expired`/`decided`/`not_pending` com mensagens.
  - Origem: `approvals/quick-link.ts:18-121`
  - Critério de pronto: cada estado devolve a mensagem do legado.
  - Confiança: 🟢

- [ ] T-16, `decideQuickApproval` (POST): chamar o RPC com a chave de serviço, repassar a mensagem de erro do banco, devolver novo status, ticket e id.
  - Origem: `quick-link.ts:123-162`
  - Critério de pronto: erro de negócio chega em português na página.
  - Confiança: 🟢

- [ ] T-17, Página `/aprovar/$token`: prévia (nível, módulo, valor, itens, fornecedores, justificativa), Aprovar, Reprovar com motivo obrigatório, tela final, "Link indisponível", erro de carga; texto sobre decisão do ticket inteiro e atalho para o sistema; `noindex`.
  - Origem: `src/routes/aprovar.$token.tsx`
  - Critério de pronto: reprovar sem motivo mostra o erro; página não mostra botões em estados indisponíveis.
  - Confiança: 🟢

- [ ] T-18, Avisos pós-decisão na página: VPClick e WhatsApp (`COMPRA_APROVADA` e `REQUISITANTE_APROVADO_FINANCEIRO`; `REQUISITANTE_REPROVADO_FINANCEIRO` com o motivo), sem bloquear a tela.
  - Origem: `aprovar.$token.tsx:65-89`
  - Critério de pronto: falha dos avisos não altera a tela de sucesso. **Ver T-21 (mover para o servidor).**
  - Confiança: 🟢

## Tarefas de Teste

- [ ] TT-01, Mensagens: aprovação parcial e devolução (existentes). 🟢
- [ ] TT-02, `sendWhatsappText`: sem número, sem chave, HTTP erro, rede, sucesso. 🟡 (não existe no legado)
- [ ] TT-03, Destinatários: por papel, por alçada, líder com e sem aprovador designado. 🟡
- [ ] TT-04, `notifyWhatsappStage`: cada uma das 12 etapas; nunca lança. 🟡
- [ ] TT-05, Emissão do link: um por aprovador, queda para o link comum. 🟡
- [ ] TT-06, `quick_decide_approval`: aprovar, reprovar sem motivo, expirado, usado, alçada insuficiente, requisição fora da etapa, concorrência. 🟡
- [ ] TT-07, SQL do SLA: faixa 0–168 h, janela de 20 h, mudança de etapa, sem número, sem chave. 🟡
- [ ] TT-08, Página do link: prévia, estados de indisponibilidade, reprovação, avisos pós-decisão. 🟡

## Correções e melhorias (dependem de decisão)

- [ ] T-19 **(correção, prioritária)**, **Autenticar `notifyWhatsappStage`**: exigir `verifyAccessToken` + papel esperado por etapa nas telas logadas; para a página do link, autorizar pelo **token do link** (ou mover os avisos pós-decisão para dentro de `decideQuickApproval`, ver T-21). Limitar tamanho e tirar controle de quebras e links do texto digitado.
  - Origem: RN-01, RN-02, RN-15; `server.ts:270`; `aprovar.$token.tsx:73-89`
  - Critério de pronto: chamada sem sessão nem token é recusada; avisos do fluxo do link continuam saindo.
  - Confiança: 🟡 · decisão: quais papéis podem disparar cada etapa. **Fazer junto com T-21.**

- [ ] T-20 **(correção, prioritária)**, **Confirmar e consertar o SLA em produção**: verificar no banco se `sla_check_and_notify` tem a chave; passar URL, chave, instância e base para segredos (Vault/tabela protegida) e **não marcar o ticket como notificado quando o envio foi pulado** (`skipped_*`).
  - Origem: RN-04, RN-26; `035:147-180`
  - Critério de pronto: sem chave o ticket continua elegível; nenhum segredo no SQL versionado.
  - Confiança: 🟡 · decisão: onde guardar o segredo. Precisa do estado real do banco (`sb_execute_sql`).

- [ ] T-21 **(correção)**, Mover os avisos pós-decisão do link rápido para o **servidor** (dentro de `decideQuickApproval`, depois do RPC), para não se perderem se a página fechar e para não exigir endpoint aberto.
  - Origem: RN-38; `aprovar.$token.tsx:65-89`
  - Critério de pronto: fechar a página logo após o toque ainda envia os avisos; a página deixa de chamar `notifyWhatsappClient`.
  - Confiança: 🟡

- [ ] T-22 **(correção)**, Impedir **autoaprovação** pelo link (comparar o aprovador do link com o solicitante da requisição) e **invalidar links anteriores** do mesmo aprovador e aprovação ao emitir um novo.
  - Origem: RN-08, RN-32; `036:40-160`; `quick-link.server.ts:19-34`
  - Critério de pronto: solicitante não aprova o próprio ticket pelo link; só o link mais novo vale.
  - Confiança: 🟡 · decisão: se o fluxo logado já bloqueia autoaprovação (ver `aprovacao`) e o mesmo critério.

- [ ] T-23 **(correção)**, Tornar os avisos independentes do navegador: fila/outbox no banco (ou gatilho na trilha) com reenvio e deduplicação, no lugar da chamada pela tela.
  - Origem: RN-19, RN-21; `client.ts`; chamadas por tela
  - Critério de pronto: fechar a página não perde o aviso; mesma etapa e ticket não duplica em curto prazo.
  - Confiança: 🟡 · decisão de arquitetura; relacionar com `central-eventos` (outbox já existe, migração 037).

- [ ] T-24 **(correção)**, Remover padrões fixos: tornar `EVOLUTION_API_URL`, `EVOLUTION_APIKEY`, `EVOLUTION_INSTANCE`, `VPREQ_BASE_URL` obrigatórios (falha clara, como `env.ts`), usar **HTTPS**, e unificar a base de links entre app e SQL.
  - Origem: RN-03, RN-04; `server.ts:27-41`; `035:147-150`
  - Critério de pronto: sem variável, o app não sobe/avisa; links do app e do SLA apontam para o mesmo endereço.
  - Confiança: 🟡 · decisão: se a Evolution tem TLS.

- [ ] T-25 **(correção)**, Unificar regras duplicadas: metas de SLA (Analytics, Monitor, SQL), limites de alçada (`cotação`, `administração`, `whatsapp`) e prazo "24 horas" (SQL, TypeScript, textos); definir uma só definição de "vencido" (primeiro ou último evento).
  - Origem: RN-14, RN-24, RN-29, RN-39; `035:67-73`; `server.ts:228-237`; `quick-link.server.ts:12`
  - Critério de pronto: uma fonte por regra, com teste de paridade; Monitor e SQL concordam sobre o que está vencido.
  - Confiança: 🟡 · decisão de negócio sobre "vencido" (ver `auditoria-e-logs` T-25).

- [ ] T-26 **(melhoria)**, Avisar também o **responsável** pela etapa vencida (gestor, cotador, comprador, aprovador) e revisar o teto de 7 dias além da meta (por exemplo, escalonar em vez de silenciar).
  - Origem: RN-25, RN-27; `035:111-131`
  - Critério de pronto: responsável recebe aviso de atraso; política para atraso maior que 7 dias definida.
  - Confiança: 🔴 · decisão de negócio.

- [ ] T-27 **(melhoria)**, Confirmar o resultado do envio do SLA (ler a resposta de `pg_net`/tabela de respostas) e gravar `sent` só quando a Evolution aceitar; normalizar telefone com código do país.
  - Origem: RN-20, RN-28; `035:169-176`; `server.ts:79`
  - Critério de pronto: `sent` reflete aceite real; número sem DDI é corrigido ou rejeitado.
  - Confiança: 🟡

- [ ] T-28 **(melhoria)**, Corrigir o nome da etapa `COMPRADOR_COTAR` (envia ao papel `cotador`), validar os tipos de `stage` num só lugar (cliente e servidor compartilham a lista) e documentar as etapas de log extras.
  - Origem: RN-10, RN-12, RN-17; `server.ts:241-254`, `:312-318`; `client.ts:10-22`
  - Critério de pronto: lista única de etapas; nome coerente com o destinatário.
  - Confiança: 🟢

- [ ] T-29 **(melhoria)**, Tela de administração do log de avisos (filtros por etapa, ticket, status; reenvio) e alerta quando muitos envios falham ou são pulados.
  - Origem: `design.md` (Observabilidade)
  - Critério de pronto: `admin` vê o log e é avisado de sequência de falhas.
  - Confiança: 🔴 · decisão de produto.

## Ordem sugerida

1. Banco T-01 a T-06 (T-04 só depois de decidir T-20/T-24).
2. Servidor T-07 a T-14, depois T-15 a T-18 (link rápido).
3. Testes junto de cada bloco; TT-06 e TT-07 exigem banco de teste.
4. Correções: **T-19 e T-21 juntas** (autenticação depende de mover os avisos), **T-20** (precisa do estado real do banco) e **T-22**. T-24 antes de T-20 se os segredos vão para o banco. T-23 só depois de definir com `central-eventos`.
5. T-25 a T-29 por último.

## Decisões pendentes que bloqueiam tarefas

| Decisão | Bloqueia | Quem decide |
|---------|----------|-------------|
| Papéis que podem disparar cada etapa; autorizar a página pública pelo token | T-19, T-21 | Arquitetura / segurança |
| Onde guardar o segredo da Evolution no banco; estado real da função em produção | T-20, T-24 | Infraestrutura |
| Autoaprovação pelo link e invalidação de links antigos | T-22 | Negócio |
| Fila de avisos (reaproveitar a Central de Eventos?) | T-23 | Arquitetura |
| Definição única de "vencido" e política de atraso maior que 7 dias | T-25, T-26 | Negócio |
| A Evolution tem HTTPS? | T-24 | Infraestrutura |

## Lacunas Pendentes (🔴)

- Estado real de `sla_check_and_notify` e do agendamento em produção (chave preenchida ou não). Bloqueia T-20.
- Conteúdo das chamadas de aviso em cada tela (principalmente `approval.tsx`, 12 chamadas). Afeta T-19 e T-23.
- `quick-link.server.test.ts` e os testes de mensagens (só a presença confirmada). Afeta TT-01 e TT-05.
- Regra de autoaprovação do fluxo logado (unit `aprovacao`) para alinhar T-22.
- Destino dos avisos de VPClick (outra unit) no fluxo do link rápido. Afeta T-21.

## Decisões da Revisão (2026-11-29)

> Tarefas decididas na Revisão (`questions.md`). Não reproduzem o legado: tratam riscos confirmados pelo usuário.

- [ ] TR-01 **(correção, P1)** — Verificar token em `notifyWhatsappStage` e mover o disparo dos avisos da decisão pelo link rápido para o servidor (a página pública não tem sessão).
  - Origem: decisão do usuário em `questions.md` (P1); ver `requirements.md` desta pasta.
  - Critério de pronto: comportamento novo coberto por teste; sem regressão nos critérios de aceitação existentes.
  - Confiança: 🟢 (decisão do usuário)
