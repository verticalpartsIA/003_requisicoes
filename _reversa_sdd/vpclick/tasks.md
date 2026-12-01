# vpclick, Tarefas de Implementação

> Sequência executável para reimplementar a unit VP Click (espelho das etapas como tarefas no gestor VP Click) a partir do legado.
> Referências: `requirements.md` (RN/RF) e `design.md` desta pasta.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.
> Tarefas marcadas **(correção)** ou **(melhoria)** não reproduzem o legado: tratam um risco registrado e dependem de decisão.

## Pré-requisitos

- [ ] Acesso ao projeto Supabase do VP Click, com a chave de serviço e as tabelas `workspaces`, `lists`, `profiles`, `tasks` (esquema **fora do repositório**: confirmar colunas `main_assignee_id`, `secondary_assignee_ids`, `list_id`, `status`, `priority`). 🔴
- [ ] Os status "PENDENTE", "EM PROGRESSO", "AGUARDANDO APROVAÇÃO", "APROVADO", "CONCLUÍDO", "REPROVADO" existindo no VP Click. 🔴
- [ ] Variáveis `VPCLICK_URL`, `VPCLICK_SERVICE_KEY`, `VPCLICK_LIST_ID`, `VPREQ_BASE_URL`, `VITE_SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`. 🟢
- [ ] Papéis `comprador`, `aprovador`, `almoxarife` com usuários e **e-mails iguais nos dois sistemas**. 🟢
- [ ] Tabelas do VPRequisições `user_roles`, `profiles` (com `approver_id`), `department_managers`, `audit_logs`. 🟢
- [ ] Telas de estágio chamando `notifyVpClickClient` (12 pontos). 🟢

## Tarefas

### Acesso a dados

- [ ] T-01, `vpRest` e `vpreqRest`: REST com chave de serviço (cabeçalhos `apikey`/`Authorization`, `Prefer: return=representation`), `GET`/`POST`/`PATCH`; sem chave ou erro devolve `null`; `204` devolve `null`.
  - Origem no legado: `src/features/vpclick/server.ts:58-110`
  - Critério de pronto: sem chave, nenhuma requisição é feita; resposta não OK devolve `null`. **Ver T-14 para o registro de falhas.**
  - Confiança: 🟢

- [ ] T-02, Configuração (`vpclickUrl`, `vpclickKey`, `vpclickListId`, `vpreqBaseUrl`, `vpreqUrl`, `vpreqKey`) com os padrões do legado.
  - Origem: `server.ts:16-21`
  - Critério de pronto: cada variável lida do ambiente com o padrão do legado. **Ver T-16 (padrões fixos).**
  - Confiança: 🟢

- [ ] T-03, `resolveListId`: workspace cujo nome (maiúsculas, sem espaços) contém `VPREQUISIC`, primeira lista, cache em memória; senão `VPCLICK_LIST_ID`.
  - Origem: `server.ts:34-54`
  - Critério de pronto: sem workspace, usa a lista configurada; segunda chamada não consulta o VP Click.
  - Confiança: 🟢

### Resolução de responsáveis

- [ ] T-04, `getUserIdsByRole`, `getEmailsByUserIds`, `getVpClickUserIdByEmail`, `getVpClickIdsForUserIds`, `getAssigneesByRole` (papel → e-mails → perfis do VP Click; e-mail sem conta é descartado).
  - Origem: `server.ts:114-152`
  - Critério de pronto: papel com 2 usuários, 1 sem conta no VP Click, devolve 1 id.
  - Confiança: 🟢

- [ ] T-05, `resolveGestorUserIds`: aprovador designado do solicitante ou, sem ele, gestores do departamento.
  - Origem: `server.ts:154-174`
  - Critério de pronto: designado tem prioridade; sem nenhum devolve lista vazia.
  - Confiança: 🟢

### Tarefas e vínculo

- [ ] T-06, `createTask` (principal + secundários, prioridade "Média", lista resolvida, status e descrição recebidos), `updateTaskStatus` (`PATCH` por id).
  - Origem: `server.ts:178-210`
  - Critério de pronto: sem responsáveis cria tarefa com `main_assignee_id = null`.
  - Confiança: 🟢

- [ ] T-07, `saveTaskId` (grava `VPCLICK_TASK_CREATED` com `{stage, vpclick_task_id}` em `audit_logs`) e `getTaskId` (20 eventos mais recentes da requisição, primeiro da etapa).
  - Origem: `server.ts:212-240`
  - Critério de pronto: vínculo recuperável por etapa; etapa inexistente devolve `null`.
  - Confiança: 🟢

- [ ] T-08, `moduleLabel` (M1–M6 e categorias minúsculas, por prefixo; resto cru) e constante `STATUS`.
  - Origem: `server.ts:25-32`, `:244-258`
  - Critério de pronto: "M1 — Produtos" vira "Produto"; "M7" fica "M7".
  - Confiança: 🟢

### Server function e cliente

- [ ] T-09, `notifyVpClickStage` (`POST`, `zod`): ramos `V1`, `V2`, `V3_approved`, `V3_rejected`, `V4` (com `requiresReceipt`), `V5`, `GESTOR_URGENT`, `GESTOR_APPROVED`, `GESTOR_REJECTED`, conforme o mapa de etapas do `design.md`; textos, status, responsáveis e links do legado; nunca lança; responde `{ok: true}`.
  - Origem: `server.ts:262-420`
  - Critério de pronto: cada etapa cria/fecha o que o mapa diz; vínculo gravado nas etapas que gravam; exceção vira `console.warn`.
  - Confiança: 🟢

- [ ] T-10, Envoltório `notifyVpClickClient` e tipos `VpClickStage`/`VpClickNotifyInput`.
  - Origem: `src/features/vpclick/client.ts`
  - Critério de pronto: assinatura compatível com as 12 telas; `requiresReceipt` padrão `false`.
  - Confiança: 🟢

- [ ] T-11, Pontos de chamada nas telas: `V1` na criação (M1–M6), `V2` na cotação, `V3_*` na aprovação e no link rápido, `V4` na compra (com `requiresReceipt`), `V5` no recebimento, `GESTOR_URGENT` na criação urgente, `GESTOR_APPROVED/REJECTED` na ciência.
  - Origem: busca nas 12 telas
  - Critério de pronto: cada ponto chama com `void … .catch(console.warn)`.
  - Confiança: 🟡 (por busca)

## Tarefas de Teste

- [ ] TT-01, `moduleLabel` e `STATUS` (valores exatos). 🟡 (não existe no legado)
- [ ] TT-02, `vpRest`/`vpreqRest` com `fetch` simulado: sem chave, erro HTTP, rede, 204. 🟡
- [ ] TT-03, `resolveListId`: workspace achado, não achado, cache. 🟡
- [ ] TT-04, Responsáveis: papel com e sem conta no VP Click; designado, gestores e queda para aprovadores. 🟡
- [ ] TT-05, `notifyVpClickStage`: cada uma das 9 etapas com cliente simulado; tarefa anterior ausente; falha de criação não grava vínculo; nunca lança. 🟡
- [ ] TT-06, Cadeia completa V1 → V2 → V3 → V4 → V5 (e a reprovação): status finais corretos. 🟡
- [ ] TT-07, Deduplicação e reabertura (após T-17). 🟡

## Correções e melhorias (dependem de decisão)

- [ ] T-12 **(correção, prioritária)**, **Autenticar `notifyVpClickStage`**: exigir `verifyAccessToken` e papel nas telas logadas; para a página do link rápido, autorizar pelo **token do link** ou mover o disparo para dentro de `decideQuickApproval` no servidor (mesma solução de `whatsapp-sla-links-rapidos` T-19/T-21); validar que `requisitionId` é uuid e que existe, e limitar o tamanho de `title`, `ticketNumber` e `requesterName`; ler `title`, `ticketNumber` e `requesterName` **da requisição** em vez de aceitar do chamador.
  - Origem: RN-01, RN-02, RN-06; `server.ts:262-290`; `aprovar.$token.tsx:74,82`
  - Critério de pronto: chamada sem sessão nem token é recusada; o fluxo do link rápido continua espelhando; texto da tarefa vem do banco.
  - Confiança: 🟡 · decisão: papéis por etapa. **Fazer junto com a mudança equivalente do WhatsApp.**

- [ ] T-13 **(correção, prioritária)**, **Avaliar a chave de serviço do VP Click**: trocar por uma chave de escopo mínimo (função do banco que só cria e atualiza tarefas da lista de requisições), guardar como segredo e planejar rotação.
  - Origem: RN-01; `server.ts:58-82`
  - Critério de pronto: a chave usada não permite ler nem alterar outras tabelas do VP Click.
  - Confiança: 🔴 · decisão: depende de quem administra o VP Click (outro projeto).

- [ ] T-14 **(correção)**, **Tornar falhas visíveis**: registrar em log persistente (como `whatsapp_notification_log`) cada tentativa — etapa, requisição, ação (criar/atualizar), resultado e erro —; devolver ao chamador algo diferente de `ok` quando a integração está desligada (sem chave) e alertar `admin` após falhas seguidas.
  - Origem: RN-04, RN-25, RN-26; `server.ts:58-110`, `:414-419`
  - Critério de pronto: sem chave, falha de rede e erro HTTP aparecem no log; integração parada gera aviso.
  - Confiança: 🟢

- [ ] T-15 **(correção)**, **Não perder a corrente**: quando a criação falhar, repetir (com espera) e, na etapa seguinte, **criar a tarefa que faltou** (reconciliação) em vez de pular o fechamento; tratar `getTaskId` que não acha a tarefa como evento a registrar.
  - Origem: RN-22, RN-25; `server.ts:233-240`, `:306`
  - Critério de pronto: falha temporária do VP Click não deixa o quadro com tarefas órfãs ou faltando.
  - Confiança: 🟡

- [ ] T-16 **(correção)**, **Remover padrões fixos** (URL do VP Click, id da lista, base de links, URL do VPRequisições): obrigatórios no ambiente com falha clara (como `env.ts`), usar a base de links única do sistema e `lib/supabase-rest`/`env.ts` em vez de ajudantes próprios.
  - Origem: RN-03, RN-04, RN-05; `server.ts:16-21`, `:58-110`
  - Critério de pronto: sem variável o app avisa; links apontam para o mesmo endereço dos demais avisos.
  - Confiança: 🟡

- [ ] T-17 **(correção)**, **Deduplicar e fechar tarefas antigas**: tarefa por (requisição, etapa) única (reutilizar ou fechar a anterior ao criar nova); tratar devolução, reabertura de cotação e novo envio fechando as tarefas pendentes.
  - Origem: RN-23; `server.ts:293-413`
  - Critério de pronto: reabrir a cotação não deixa duas tarefas ativas da mesma etapa.
  - Confiança: 🟡 · decisão: o que fazer com as tarefas antigas (fechar como CONCLUÍDO, REPROVADO ou excluir).

- [ ] T-18 **(correção)**, **Gravar o vínculo fora da trilha de auditoria** (tabela própria `vpclick_tasks` com requisição, etapa, id da tarefa, data) e **parar de escrever eventos sem ator em `audit_logs`**; migrar os `VPCLICK_TASK_CREATED` existentes.
  - Origem: RN-21, RN-24; `server.ts:212-240`; `logs/api.ts:369`; `analytics/api.ts:666`
  - Critério de pronto: nenhum `VPCLICK_TASK_CREATED` novo na trilha; filtros de Monitor/PDF deixam de ser necessários.
  - Confiança: 🟡 · decisão: migração dos dados e retirada dos filtros em `auditoria-e-logs`/`analytics`.

- [ ] T-19 **(melhoria)**, **Alinhar os responsáveis com o WhatsApp**: `V2` só para os aprovadores da alçada do valor; `V1` para o papel que realmente cota (`cotador` ou `comprador`, conforme decisão); lista única de "quem recebe cada etapa" compartilhada entre as duas integrações.
  - Origem: RN-07, RN-08; `server.ts:294`, `:314`; `whatsapp/server.ts:312-323`
  - Critério de pronto: mesma regra de destinatário nas duas integrações, com teste de paridade.
  - Confiança: 🟡 · decisão de negócio (`cotador` x `comprador`).

- [ ] T-20 **(melhoria)**, **Cache de lista e e-mails**: expirar o cache de `resolveListId` (por tempo) e escolher a lista por nome/identificador estável em vez da "primeira"; normalizar e-mails (caixa, espaços) na comparação entre sistemas; buscar perfis do VP Click em uma só consulta (`in.(…)`).
  - Origem: RN-17, RN-18; `server.ts:34-54`, `:133-146`
  - Critério de pronto: troca de lista é percebida sem reiniciar; menos chamadas por etapa.
  - Confiança: 🟡

- [ ] T-21 **(melhoria)**, **Verificar os status e o esquema do VP Click** na inicialização (ou em teste de contrato): conferir que os seis status existem e que as colunas usadas existem; falhar de forma clara se mudarem.
  - Origem: RN-19; `server.ts:25-32`
  - Critério de pronto: mudança de nome de status no VP Click é detectada.
  - Confiança: 🔴 · depende de acesso ao VP Click.

- [ ] T-22 **(melhoria)**, **Reavaliar a necessidade da integração**: decidir se o espelho continua útil (a Central de Eventos, migração 037, e o WhatsApp cobrem avisos) e, se não, desligar; se sim, tirar o acoplamento síncrono das telas (fila/outbox, ver `whatsapp-sla-links-rapidos` T-23 e `central-eventos`).
  - Origem: `design.md` (Dependências); unit `central-eventos`
  - Critério de pronto: decisão registrada; integração mantida de forma assíncrona ou removida.
  - Confiança: 🔴 · decisão de produto.

## Ordem sugerida

1. T-01 a T-03 (acesso e configuração), depois T-04 e T-05.
2. T-06 a T-08, depois T-09 e T-10; T-11 só confere os pontos de chamada.
3. Testes TT-01 a TT-06 junto de cada bloco (todos com `fetch` simulado).
4. Correções: **T-12 primeiro, junto com a autenticação do WhatsApp** (mesma decisão para a página pública). Depois T-14 (visibilidade) e T-15 (corrente), porque mostram o que realmente está falhando em produção. T-13 depende do dono do VP Click.
5. T-16 a T-21 em seguida; T-18 só depois de decidir a migração dos eventos existentes.
6. T-22 antes de investir em melhorias grandes.

## Decisões pendentes que bloqueiam tarefas

| Decisão | Bloqueia | Quem decide |
|---------|----------|-------------|
| Papéis por etapa; autorizar a página pública pelo token ou mover o disparo ao servidor | T-12 | Arquitetura / segurança |
| Escopo e rotação da chave do VP Click | T-13 | Quem administra o VP Click |
| Destino das tarefas antigas em devolução e reabertura | T-17 | Negócio |
| Migração dos eventos `VPCLICK_TASK_CREATED` existentes | T-18 | Arquitetura |
| `cotador` x `comprador` e regra de alçada nas tarefas | T-19 | Negócio |
| Manter ou desligar o espelho | T-22 | Produto |

## Lacunas Pendentes (🔴)

- Esquema real do VP Click (`workspaces`, `lists`, `profiles`, `tasks`) e existência dos seis status. Bloqueiam T-01 (confiança), T-06 e T-21.
- Estado atual em produção: chave configurada? tarefas sendo criadas? quantas falham? Afeta a prioridade de T-14 e T-22.
- Conteúdo exato das chamadas nas 12 telas (o que cada uma envia). Afeta T-11 e T-12.
- Esquema e uso dos eventos `VPCLICK_TASK_CREATED` já gravados (quantos, quais etapas). Bloqueia T-18.
- Relação com a Central de Eventos (migração 037) para decidir o destino da integração. Bloqueia T-22.

## Decisões da Revisão (2026-11-29)

> Tarefas decididas na Revisão (`questions.md`). Não reproduzem o legado: tratam riscos confirmados pelo usuário.

- [ ] TR-01 **(correção, P1)** — Verificar token em `notifyVpClickStage`.
  - Origem: decisão do usuário em `questions.md` (P1); ver `requirements.md` desta pasta.
  - Critério de pronto: comportamento novo coberto por teste; sem regressão nos critérios de aceitação existentes.
  - Confiança: 🟢 (decisão do usuário)
