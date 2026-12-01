# whatsapp-sla-links-rapidos

> Spec `requirements.md` da unit **WhatsApp, SLA e links rápidos**: avisos por etapa via Evolution API (`src/features/whatsapp`), aviso automático de requisição vencida (SLA, em SQL com `pg_cron`) e o link de aprovação rápida enviado no WhatsApp (`/aprovar/<token>`).
> Fontes lidas por inteiro: `src/features/whatsapp/{server,client,partial-approval,returned-for-info}.ts`, `src/features/approvals/{quick-link.server,quick-link}.ts`, `src/routes/aprovar.$token.tsx`, `database/028`, `035`, `036`, `038`. Conferidos por busca: pontos de chamada de `notifyWhatsappClient` e `CHANGELOG.md`. Os testes `__tests__/partial-approval.test.ts` e `returned-for-info.test.ts` existem (só a presença).
> Fora do escopo (outras units): a decisão de aprovação em si (`aprovacao`, que já descreve o link rápido do lado do V3), a Central de Eventos (`central-eventos`), o VPClick (`vpclick`), o número de WhatsApp no perfil (`administracao`).
> Legenda: 🟢 confirmado no código · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Visão Geral

Três mecanismos ligados pela mesma integração de mensagens. **(1) Avisos por etapa:** quando a requisição avança, a tela do usuário chama uma server function que descobre os destinatários (gestor, cotador, aprovador da alçada, comprador, expedição, solicitante) e manda texto pela Evolution API, registrando cada tentativa. **(2) Aviso de SLA vencido:** uma função do Postgres, agendada a cada 4 h, acha as requisições vencidas e avisa o solicitante, sem depender do app. **(3) Link de aprovação rápida:** no aviso de aprovação pendente, cada aprovador da alçada recebe um link de 24 h e uso único que abre uma página pública para aprovar ou reprovar o ticket inteiro sem login. 🟢

## Responsabilidades

- Enviar texto por WhatsApp (Evolution API) e gravar cada tentativa em `whatsapp_notification_log`. 🟢
- Resolver destinatários por papel (`cotador`, `comprador`, `expedicao`, `aprovador` por alçada), líder do solicitante (aprovador designado ou gestores do departamento) e o próprio solicitante. 🟢
- Montar mensagens por 12 etapas, incluindo aprovação parcial e devolução por falta de informação. 🟢
- Detectar requisições vencidas em SQL e avisar o solicitante no máximo uma vez a cada ~20 h por ticket e etapa. 🟢
- Emitir links de aprovação rápida com token aleatório (só o hash no banco) e decidir o ticket por função do banco. 🟢
- Servir a página pública `/aprovar/<token>` com prévia e botões Aprovar/Reprovar. 🟢

## Regras de Negócio

### Acesso e segurança

- **RN-01** — **`notifyWhatsappStage` não verifica token nem papel.** Qualquer chamador que conheça a função pode enviar mensagens pelo número da empresa a gestores, cotadores, compradores, aprovadores, expedição e solicitantes, com **título, solicitante e motivo digitados por ele**, e disparar a emissão de links de aprovação. 🟢 (`server.ts:241-453` sem `verifyAccessToken`) 🟡 alcance real
- **RN-02** — **Essa abertura tem um motivo de desenho:** a página pública `/aprovar/<token>` (sem sessão) chama `notifyWhatsappClient` e `notifyVpClickClient` depois de decidir. Exigir login nessas funções, como em outras features, **quebraria os avisos do fluxo do link rápido**; a correção precisa autorizar por outro meio (por exemplo, o próprio token ou o evento na trilha). 🟢 (`aprovar.$token.tsx:65-89`)
- **RN-03** — A **chave da Evolution** vem de `EVOLUTION_APIKEY`; sem ela o envio é pulado e registrado `skipped_no_apikey`. A **URL padrão** é `http://72.61.48.156:8080` (IP fixo, **HTTP sem TLS**) e a instância padrão `pv360`; a **base dos links** padrão é `https://maroon-dove-178367.hostingersite.com`. Nenhum é obrigatório no ambiente (diferente de `env.ts`). 🟢 (`server.ts:27-41`)
- **RN-04** — No SQL do aviso de SLA, **URL, chave e instância da Evolution estão dentro da função**, com `evo_apikey := ''` e o comentário "PREENCHER antes de aplicar em produção"; a base dos links é **`https://vprequisicoes.vpsistema.com`**, **diferente** da base do app (RN-03). Com a chave vazia, o aviso de SLA **só registra `skipped_no_apikey`** e **marca o ticket como notificado**. O estado real em produção (chave preenchida à mão?) **não está no repositório**. 🟢 (`035:147-176`) 🔴 situação em produção
- **RN-05** — Link rápido: token de 32 bytes aleatórios (`base64url`), **só o hash SHA-256** fica na tabela; uma tabela sem política de acesso (só a chave de serviço lê e escreve); a decisão roda em função `SECURITY DEFINER` com `execute` só para a chave de serviço. Cada link é de **uma aprovação e um aprovador**; **uso único**; expira conforme `expires_at` gravado na emissão (hoje **24 h**; antes 4 h). 🟢 (`036:1-37`, `:162-163`; `quick-link.server.ts:12-34`; `038`)
- **RN-06** — Quem tem o link **aprova ou reprova dinheiro sem login**, e o texto da mensagem (com o token em claro) fica no histórico do WhatsApp do aprovador e nos logs da Evolution. 🟢 🟡 risco de vazamento do link
- **RN-07** — A decisão revalida a **alçada do dono do link** na hora (admin, ou `aprovador` com `approval_tier ≥ nível da aprovação`), a etapa da requisição (`APROVAÇÃO`) e que a aprovação está `pending`. Reprovar exige motivo. 🟢 (`036:76-110`)
- **RN-08** — A função de decisão **não bloqueia** o mesmo aprovador de aprovar uma requisição que **ele mesmo solicitou** (a checagem de autoaprovação do fluxo logado, se existir, não está aqui). 🟢 (ausência em `036:40-160`) 🟡 comparar com a unit `aprovacao`
- **RN-09** — A tabela `whatsapp_notification_log` é lida só por `admin` (RLS) e gravada pelo servidor com chave de serviço; `requisition_id` com `on delete set null`. `sla_notifications` é lida só por `admin` e escrita só pela função do banco. 🟢 (`028:28-38`; `035:36-47`)

### Avisos por etapa

- **RN-10** — São **12 etapas** aceitas (`stage`): `LIDER_CIENCIA`, `COMPRADOR_COTAR`, `APROVACAO_PENDENTE`, `COMPRA_APROVADA`, `REQUISITANTE_CIENCIA_OK`, `REQUISITANTE_REPROVADO_GESTOR`, `REQUISITANTE_DEVOLVIDO_INFO`, `REQUISITANTE_APROVADO_FINANCEIRO`, `REQUISITANTE_REPROVADO_FINANCEIRO`, `REQUISITANTE_APROVADO_PARCIAL`, `REQUISITANTE_COMPRADO`, `EXPEDICAO_RECEBIMENTO`. Entrada validada por `zod`: `requisitionId` e `requesterId` como uuid, `title` e `requesterName` sem limite de tamanho, `rejectedItems` até 500 itens de 300 caracteres, `supplierName` até 200. 🟢 (`server.ts:241-268`)
- **RN-11** — A função **nunca lança** ao chamador: erro ao resolver destinatários ou enviar vira log e a resposta é sempre `{ ok: true }`. O cliente documenta chamar com `void … .catch`. 🟢 (`server.ts:438-452`; `client.ts:1-6`)
- **RN-12** — **Destinatários por etapa** (🟢 `:292-436`):
  - `LIDER_CIENCIA` → aprovador designado do solicitante (`profiles.approver_id`) ou, sem ele, **todos** os gestores do departamento (`department_managers`); mais uma confirmação ao próprio solicitante se ele não for um dos destinatários.
  - `COMPRADOR_COTAR` → papel **`cotador`** (o nome da etapa diz "comprador").
  - `APROVACAO_PENDENTE` → papel `aprovador` **da alçada** do valor (`getApprovalLevelForValue` com os limites de `settings`, padrões do código se ausentes), cada um com seu link rápido; mais aviso "cotada, aguardando aprovação" ao solicitante.
  - `COMPRA_APROVADA` → papel `comprador`.
  - `REQUISITANTE_*` → o solicitante (`requesterId`, ou o perfil gravado na requisição quando o front não o envia).
  - `EXPEDICAO_RECEBIMENTO` → papel `expedicao`; mais aviso ao solicitante.
- **RN-13** — O **admin não é destinatário por ser admin**: só quem tem o papel específico (e, na alçada, o nível) recebe. Um admin que também aprova só recebe se tiver `aprovador` com o nível certo. 🟢 (`getUserIdsByRoleAndTier`, `:134-139`)
- **RN-14** — A alçada vem de `settings.tier1_max`/`tier2_max` lidos aqui (**cópia** da regra de `administracao`/`cotacao`); valores ausentes caem nos padrões do código. 🟢 (`:228-237`) 🟡 terceira cópia da regra de alçada
- **RN-15** — Mensagem: texto simples em português com `*negrito*` do WhatsApp, ticket, título, solicitante e um link (`/approval?req=<id>`, `/quoting`, `/purchasing`, `/movimentacoes`). O título, o motivo e os nomes vão **sem escape nem limite**, inclusive links e quebras de linha digitados pelo usuário. 🟢 (`:295-434`)
- **RN-16** — **Aprovação parcial** lista até **15** itens reprovados e resume o resto ("+N outro(s)"), com total, motivo e orientação para nova requisição; **devolução por falta de informação** orienta corrigir e reenviar, com link para Movimentações. Ambas têm teste. 🟢 (`partial-approval.ts`; `returned-for-info.ts`)
- **RN-17** — Os avisos extras ao solicitante têm etapas de log próprias (`REQUISITANTE_CRIADA`, `REQUISITANTE_COTADO`, `REQUISITANTE_RECEBIDO`) que **não** estão entre as 12 etapas de entrada. 🟢
- **RN-18** — Os envios aos vários destinatários rodam **em paralelo** (`Promise.all`); a falha de um não impede os outros; cada tentativa é gravada. Sem destinatário com WhatsApp, grava `skipped_no_number` com número vazio. 🟢 (`:201-213`)
- **RN-19** — **Nenhuma deduplicação nem limite de frequência:** cada chamada manda a mensagem de novo (reabrir, reenviar, repetir a ação duplicam os avisos). 🟢 (ausência) 🟡
- **RN-20** — O número de telefone vira só dígitos; **não** adiciona código do país: vale o que estiver no perfil. 🟢 (`:79`) 🟡 depende da validação em `administracao`
- **RN-21** — Os avisos dependem de **o navegador chamar** a função depois da ação (a tela dispara `notifyWhatsappClient`); se o usuário fechar a página, perder a conexão ou o fluxo não chamar, **o aviso não sai**. Só o aviso de SLA é independente do app. 🟢 (`client.ts`; chamadas em 10 telas) 🟡
- **RN-22** — As etapas chamadas em telas incluem as 12 acima mais etapas de **VPClick** (`GESTOR_APPROVED`, `GESTOR_REJECTED`, `GESTOR_URGENT`), que pertencem a outra integração. 🟢 (busca)

### Aviso de SLA vencido

- **RN-23** — `pg_cron` a cada 4 horas (`0 */4 * * *`, em UTC) chama `private.sla_check_and_notify()`. 🟢 (`035:190-194`)
- **RN-24** — Detecção em SQL (`private.sla_active_breaches`): etapa atual por status (`GESTOR`, `ABERTO`/`COTAÇÃO` → `COTAÇÃO`, `APROVAÇÃO`, `COMPRA`, `RECEBIMENTO`); início da etapa pelo **último** evento de trilha correspondente (`GESTOR_APPROVED`, `APPROVAL_REQUESTED`, `APPROVAL_GRANTED`, `PURCHASE_CONFIRMED`) ou a criação; metas 24/72/72/48/168 h (**cópia** das metas do Analytics). 🟢 (`:67-109`)
- **RN-25** — **Elegibilidade:** atraso entre a meta e meta + **168 h** (7 dias); fora dessa faixa (atraso maior) **nunca avisa**, decisão explícita registrada ao ligar o recurso (25 tickets vencidos, alguns com mais de 1000 h). 🟢 (`:22-27`, `:124-125`)
- **RN-26** — **Frequência:** no máximo 1 aviso por ticket e etapa a cada **20 h**; ao mudar de etapa conta como novo ciclo. Marca `sla_notifications` **mesmo que o envio tenha sido pulado** (sem número ou sem chave). 🟢 (`:126-131`, `:178-180`)
- **RN-27** — **Destinatário:** só o **solicitante** (`requester_profile_id` → `profiles.whatsapp_number`); gestores, comprador e aprovador **não** são avisados do atraso. 🟢 (`:111-122`)
- **RN-28** — A mensagem cita ticket, etapa, título, horas na etapa, meta e um link para a raiz do sistema. O envio é por `net.http_post` (**assíncrono**): o log grava `sent` **sem saber** se a Evolution aceitou. 🟢 (`:157-176`)
- **RN-29** — O SLA do **Monitor** (`auditoria-e-logs`) usa o **primeiro** evento de cada ação e `>`/`>=` mistos; o do **SQL** usa o **último** evento e `>=`. Os dois **podem discordar** sobre o que está vencido. 🟡 (`logs/api.ts:243-265` × `035:92-105`)
- **RN-30** — Uma cópia do envio do SLA vai também à **Central de Eventos** em modo sombra (`requisicao.sla_vencida`); fica na unit `central-eventos`. 🟢 (`CHANGELOG.md:21`)

### Link rápido e página `/aprovar/<token>`

- **RN-31** — Só é emitido no `APROVACAO_PENDENTE`, **um link por aprovador** da alçada, quando existe linha em `approvals` da requisição (`limit=1`, sem ordenação); se não der para emitir (erro), cai no link normal do sistema e **o aviso sai mesmo assim**. 🟢 (`server.ts:324-349`) 🟡 requisição com várias linhas em `approvals`
- **RN-32** — Cada nova emissão **não invalida** links anteriores do mesmo aprovador e aprovação: vários links ativos coexistem até usados ou expirados. 🟢 (`quick-link.server.ts:19-34` só insere) 🟡
- **RN-33** — A **prévia** (`getQuickApproval`, GET, **sem login**) devolve: validade, ticket, título, módulo, solicitante, justificativa, valor total, nível, quantidade de itens e fornecedores vencedores (nome e preço). Responde `invalid`, `used`, `expired`, `decided` e `not_pending` com mensagem em português. A prévia **não** confere a alçada do dono do link (quem decide é a função). 🟢 (`quick-link.ts:44-121`)
- **RN-34** — O token tem de 20 a 200 caracteres; **não há limite de tentativas** por endereço nem registro de acessos; a segurança está na aleatoriedade (256 bits). 🟢 (`:42`) 🟡
- **RN-35** — A decisão (`decideQuickApproval`, POST) chama `quick_decide_approval` por HTTP direto com a **chave de serviço**, repassa a mensagem de erro em português do banco e devolve novo status, ticket e id. 🟢 (`:129-162`)
- **RN-36** — A decisão é **atômica no banco** (uma função que bloqueia link, aprovação e requisição, atualiza itens, aprovação, requisição, trilha e o link). Aprovar leva a `COMPRA`; reprovar a `REJEITADO`. Os itens (`approval_items`) recebem a **mesma decisão em bloco**; não há aprovação parcial aqui, e a página orienta usar o sistema para isso. 🟢 (`036:112-152`; `aprovar.$token.tsx:221-229`)
- **RN-37** — A trilha registra `APPROVAL_GRANTED` ou `APPROVAL_REJECTED` com ator = dono do link e `details.via = "whatsapp_quick_link"`. 🟢 (`036:137-148`)
- **RN-38** — Depois de decidir, **a página** (não o servidor) dispara os avisos: VPClick e WhatsApp (`COMPRA_APROVADA` e `REQUISITANTE_APROVADO_FINANCEIRO` na aprovação; `REQUISITANTE_REPROVADO_FINANCEIRO` com o motivo na reprovação), todos sem bloquear a tela. Se a página fechar logo após o clique, **os avisos podem não sair**. 🟢 (`aprovar.$token.tsx:65-89`) 🟡
- **RN-39** — O texto "Link válido até …" usa a data do banco no fuso do navegador; o servidor escreve "24 horas" nas mensagens de erro (texto fixo no SQL e no TypeScript, ao lado de `QUICK_LINK_TTL_HOURS`). 🟢 (`038:46`; `quick-link.ts:57`) 🟡 três lugares com o mesmo número
- **RN-40** — A página é `noindex,nofollow`, sem login, e o link "abra no sistema" leva a `/approval?req=` (que exige login). 🟢 (`aprovar.$token.tsx:20-28`, `:222-229`)

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Avisar por WhatsApp em cada etapa do fluxo | Must | Cada etapa envia o texto aos destinatários certos e grava o log |
| RF-02 | Nunca bloquear o fluxo por falha de aviso | Must | Erro vira log; a função responde `ok` |
| RF-03 | Avisar o aprovador da alçada com link rápido | Must | Cada aprovador recebe link próprio; sem link, recebe o do sistema |
| RF-04 | Decidir pelo link sem login, ticket inteiro | Must | Aprovar leva a `COMPRA`, reprovar a `REJEITADO`; link morre |
| RF-05 | Avisar o solicitante de requisição vencida | Should | 1 aviso a cada ~20 h por ticket e etapa, até 7 dias além da meta |
| RF-06 | Registrar toda tentativa de envio | Must | Linha em `whatsapp_notification_log` com status e erro |
| RF-07 | Mensagens específicas para aprovação parcial e devolução | Should | Lista de itens (até 15) e orientação de correção |
| RF-08 | Mostrar prévia do ticket na página do link | Must | Valor, itens, fornecedores e justificativa; mensagens claras para link inválido, usado, expirado |
| RF-09 | Confirmar ao solicitante em criação, cotação e recebimento | Could | Aviso extra com etapa própria no log |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Segurança | Server function de avisos **sem autenticação** (e a página pública depende disso) | `server.ts:270`; `aprovar.$token.tsx:73-89` | 🟢 |
| Segurança | Token de 256 bits, só o hash no banco, uso único, expiração, função da decisão só para a chave de serviço | `036`; `quick-link.server.ts` | 🟢 |
| Segurança | Conteúdo digitado vai nas mensagens sem escape ou limite | `server.ts:295-434` | 🟢 |
| Segurança | Evolution por HTTP sem TLS e URL/instância/base padrão fixas; chave vazia no SQL | `server.ts:27-41`; `035:147-150` | 🟢 |
| Disponibilidade | Falha de aviso nunca derruba o fluxo; SLA roda sem o app | `server.ts:438-452`; `035` | 🟢 |
| Disponibilidade | Avisos dependem de o navegador chamar a função | `client.ts`; telas | 🟢 |
| Observabilidade | Log persistente de toda tentativa (sucesso, erro, pulado) | `028`; `server.ts:43-72` | 🟢 |
| Observabilidade | `sent` do SLA não confirma a entrega (envio assíncrono) | `035:169-176` | 🟢 |
| Integridade | Decisão do link atômica, com trilha | `036:40-160` | 🟢 |
| Performance | Envios em paralelo; consultas simples por destinatário | `server.ts:212` | 🟢 |
| Testabilidade | Só as mensagens de aprovação parcial e devolução têm teste; envio, destinatários, SLA e função de decisão sem teste | `__tests__/`; `quick-link.server.test.ts` (só o hash/emissão, não lido) | 🟡 |

> Inferido a partir do código. Validar com a operação e com quem administra a Evolution e o Supabase.

## Critérios de Aceitação

```gherkin
Dado uma requisição de R$ 40.000 que o cotador conclui, com 2 aprovadores da alçada correspondente
Quando a etapa APROVACAO_PENDENTE é disparada
Então cada aprovador recebe uma mensagem com seu link /aprovar/<token> próprio e o link do sistema
  E o solicitante recebe "cotada e aguardando aprovação"

Dado um link rápido válido de um aprovador com alçada
Quando ele toca em Aprovar
Então a requisição vai para COMPRA, a trilha registra "whatsapp_quick_link" e o link não funciona de novo

Dado um link usado, expirado ou de uma aprovação já decidida
Quando a página abre
Então mostra "Link indisponível" com a mensagem correspondente

Dado que a Evolution está fora do ar
Quando uma etapa dispara o aviso
Então o fluxo segue normalmente e o log grava "error" com o status HTTP ou a mensagem

Dado uma requisição 30 horas na etapa GESTOR (meta 24 h) e sem aviso nas últimas 20 h
Quando o cron de 4 h roda
Então o solicitante recebe o aviso e o ticket é marcado como notificado

Dado uma requisição 300 horas na etapa COTAÇÃO (meta 72 h)
Quando o cron roda
Então nenhum aviso sai (atraso maior que meta + 168 h)

Dado um chamador sem login
Quando chama notifyWhatsappStage com texto livre
Então hoje a mensagem é enviada   # comportamento atual, ver lacuna 1
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Aviso por etapa com log | Must | Move o fluxo entre papéis |
| Link rápido de aprovação | Must | Pedido do aprovador que vive em reunião |
| Aviso ao aprovador da alçada correta | Must | Sem ele a aprovação para |
| Aviso de SLA vencido | Should | Cobrança automática do solicitante |
| Mensagens específicas (parcial, devolução) | Should | Evita ticket parado sem explicação |
| Confirmações extras ao solicitante | Could | Conveniência |

> Prioridade inferida pelo uso nas telas de estágio.

## Lacunas e Riscos

1. 🔴 **Função de avisos sem autenticação**: qualquer um envia mensagens pelo número da empresa, com texto livre, e dispara emissão de links. Corrigir exige outra forma de autorizar a página pública.
2. 🔴 **Aviso de SLA com chave vazia no SQL**: o repositório marca "PREENCHER"; se a produção não tiver sido ajustada, os avisos só são "pulados" e os tickets marcados como notificados. Estado real desconhecido.
3. 🔴 **Credenciais e endereços fixos no código/SQL** (IP em HTTP sem TLS, instância, bases de URL diferentes entre app e SQL).
4. 🟡 **Avisos dependem do navegador**: perder a conexão ou fechar a página após a ação cancela o aviso; sem fila nem reenvio.
5. 🟡 **Autoaprovação possível pelo link** (a função não compara aprovador e solicitante) e links antigos continuam válidos quando outro é emitido.
6. 🟡 **Três cópias das regras** (metas de SLA, limites de alçada, "24 horas") e **definição de vencido diferente** entre Monitor e SQL.
7. 🟡 **Sem deduplicação** dos avisos; `sent` do SLA não confirma entrega; telefone sem código do país.
8. 🟡 **Conteúdo sem escape ou limite** (título, motivo, nome) nas mensagens.
9. 🟡 **Nenhum aviso de atraso ao responsável** (gestor, cotador, comprador, aprovador), só ao solicitante; atraso maior que 7 dias nunca avisa.
10. 🟡 **Nome `COMPRADOR_COTAR` envia ao papel `cotador`**; um usuário sem esse papel não recebe.
11. 🔴 **Testes**: só as duas montagens de mensagem têm; `quick-link.server.test.ts` não foi aberto; a função de decisão e o SLA em SQL não têm teste.
12. 🔴 **Cobertura**: a unit `aprovacao` cobre o lado do V3 do link; a emissão de links só no `APROVACAO_PENDENTE`; o conteúdo exato das chamadas em cada tela (`approval.tsx` com 12 chamadas) não foi lido aqui.

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `src/features/whatsapp/server.ts` | `notifyWhatsappStage`, `sendWhatsappText`, `logAttempt`, resolução de destinatários, `getTierThresholds` | 🟢 |
| `src/features/whatsapp/client.ts` | `notifyWhatsappClient`, `WhatsappStage`, `WhatsappNotifyInput` | 🟢 |
| `src/features/whatsapp/partial-approval.ts` | `buildPartialApprovalMessage`, `partialApprovalItemLabel` | 🟢 |
| `src/features/whatsapp/returned-for-info.ts` | `buildReturnedForInfoMessage` | 🟢 |
| `src/features/approvals/quick-link.server.ts` | `createApprovalQuickLink`, `hashQuickToken`, `QUICK_LINK_TTL_HOURS` | 🟢 |
| `src/features/approvals/quick-link.ts` | `getQuickApproval`, `decideQuickApproval` | 🟢 |
| `src/routes/aprovar.$token.tsx` | `AprovarRapidoPage`, `Notice` | 🟢 |
| `database/028_whatsapp_notification_log.sql` | tabela e RLS | 🟢 |
| `database/035_sla_breach_notifications.sql` | `sla_notifications`, `sla_active_breaches`, `sla_check_and_notify`, cron | 🟢 |
| `database/036`, `038` | `approval_quick_links`, `quick_decide_approval` | 🟢 |
| `src/features/whatsapp/__tests__/*.test.ts`; `approvals/__tests__/quick-link.server.test.ts` | testes de mensagens e emissão | 🟡 só a presença |

## Decisões da Revisão (2026-11-29)

> Respostas do usuário à Revisão (`questions.md`). Registradas aqui; o código não foi alterado.

- **P1 — Corrigir.** `notifyWhatsappStage` deve verificar token; a página pública do link rápido (sem sessão) precisa de outro caminho para disparar os avisos (por exemplo, no servidor, dentro da decisão).
- **P3 — Corrigir (parcial) + 🔴.** Destinatários do link rápido ampliados para alçada maior ou igual e `admin`; autoaprovação pelo link segue 🔴.
- **P11 — Corrigir.** Aviso `EXPEDICAO_RECEBIMENTO` varia com a conformidade; almoxarifes avisados ao entrar em `RECEBIMENTO`.
- **P15 — Investigar.** Chave padrão do gateway e envio do aviso de SLA: **🔴 em investigação** (conferir a chave em produção e o log `whatsapp_notification_log`).
