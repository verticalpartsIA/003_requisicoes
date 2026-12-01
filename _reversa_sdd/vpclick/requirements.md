# vpclick

> Spec `requirements.md` da unit **VP Click**: espelho das etapas da requisição como tarefas no gestor de tarefas VP Click (outro projeto Supabase), para cada responsável receber a atividade (`src/features/vpclick`).
> Fontes lidas por inteiro: `src/features/vpclick/server.ts` (420 linhas) e `client.ts` (41). Conferidos por busca: pontos de chamada, `audit-actions.ts`, `logs/api.ts`, `analytics/api.ts` (tratamento de `VPCLICK_TASK_CREATED`), `README.md`, `DEPLOY_HOSTINGER.md`, `CHANGELOG.md`. Não há testes desta unit (apenas um simulado em `m1-products.test.tsx`).
> Fora do escopo (outras units): o VP Click em si (outro sistema, **fora do repositório**), os avisos por WhatsApp (`whatsapp-sla-links-rapidos`), a regra de "quem dá a ciência" (`gestor-departamento`).
> Legenda: 🟢 confirmado no código · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Visão Geral

A cada etapa concluída, a tela do usuário chama uma server function que **cria ou atualiza tarefas** no VP Click, escrevendo direto no banco de **outro projeto Supabase** (por REST com uma chave de serviço do VP Click). Cada tarefa vai para as pessoas do papel responsável pela próxima etapa (comprador, aprovador, almoxarife, gestor). O vínculo entre a requisição e a tarefa é guardado como um evento `VPCLICK_TASK_CREATED` na trilha de auditoria. Nunca lança erro ao chamador: o fluxo principal não pode quebrar por causa dessa integração. 🟢

## Responsabilidades

- Criar tarefa no VP Click para a próxima etapa (cotar, aprovar, comprar, receber, dar ciência urgente). 🟢
- Atualizar o status da tarefa da etapa anterior (concluída, aprovada, reprovada). 🟢
- Resolver os responsáveis por papel (e-mail do perfil → perfil no VP Click) e, para a ciência do gestor, o aprovador designado ou os gestores do departamento. 🟢
- Guardar o id da tarefa criada na trilha de auditoria da requisição. 🟢
- Escolher a lista (quadro) do VP Click onde criar as tarefas. 🟢

## Regras de Negócio

### Acesso e segurança

- **RN-01** — **`notifyVpClickStage` não verifica token nem papel** e usa duas chaves de serviço (a do VP Click e a do VPRequisições). Qualquer chamador que conheça a função pode **criar tarefas** no VP Click com título e descrição digitados por ele (atribuídas a compradores, aprovadores e almoxarifes) e **mudar o status de tarefas reais** (concluir, aprovar, reprovar) informando um `requisitionId` existente. 🟢 (`server.ts:284-420`) 🟡 alcance real
- **RN-02** — A função **precisa continuar aberta enquanto a página pública do link rápido** (`/aprovar/<token>`, sem login) a chamar depois de decidir; exigir login aqui quebraria o espelho nesse caso (mesmo laço da unit `whatsapp-sla-links-rapidos`). 🟢 (`aprovar.$token.tsx:74,82`)
- **RN-03** — Três **padrões fixos no código**: URL do projeto VP Click (`https://sfpnjwllcmentoocylow.supabase.co`), id da lista (`f20b0470-…-a006`) e base dos links do sistema (`https://maroon-dove-178367.hostingersite.com`); a URL do VPRequisições também tem padrão (`https://vvgcrhtmzvssfdazkkzk.supabase.co`). A **chave do VP Click é vazia por padrão**: sem ela a integração **fica desligada em silêncio**. 🟢 (`:16-21`, `:62-63`)
- **RN-04** — A integração **não usa** `supabaseRest` nem `env.ts` do projeto; tem os próprios ajudantes (`vpRest`, `vpreqRest`) que **engolem todo erro** e devolvem `null`. 🟢 (`:58-110`)
- **RN-05** — As variáveis de ambiente (`VPCLICK_URL`, `VPCLICK_SERVICE_KEY`, `VPCLICK_LIST_ID`, `VPREQ_BASE_URL`) estão listadas no README e na nota de deploy; **nenhuma é obrigatória** para o app subir. 🟢 (`README.md:273-275`; `DEPLOY_HOSTINGER.md:93`)

### Disparo por etapa

- **RN-06** — Nove etapas aceitas: `V1`, `V2`, `V3_approved`, `V3_rejected`, `V4`, `V5`, `GESTOR_URGENT`, `GESTOR_APPROVED`, `GESTOR_REJECTED`. Entrada validada com `zod`, mas **sem tamanho máximo** em `title`, `ticketNumber` e `requesterName`; `requisitionId` é texto livre (não exige formato de uuid). 🟢 (`:262-280`)
- **RN-07** — **`V1` (requisição criada):** cria a tarefa "ticket — título", status **PENDENTE**, para **todos os usuários com papel `comprador`** (principal + secundários), com link "Cotar agora" (`/quoting`). 🟢 (`:293-307`)
- **RN-08** — **`V2` (cotação finalizada):** conclui a tarefa V1 e cria "ticket — Cotação: título", status **AGUARDANDO APROVAÇÃO**, para **todos os usuários com papel `aprovador`** (qualquer alçada), com link `/approval`. 🟢 (`:310-327`) 🟡 diferente do WhatsApp, que usa o aprovador **da alçada**
- **RN-09** — **`V3_approved`:** conclui a V2 e cria "ticket — Aprovado: título", status **APROVADO**, para os `comprador`, com link `/purchasing`. 🟢 (`:330-347`)
- **RN-10** — **`V3_rejected`:** marca a V2 como **REPROVADO**; **não cria** tarefa. 🟢 (`:350-353`)
- **RN-11** — **`V4` (compra confirmada):** conclui a V3; **só se `requiresReceipt`**, cria "ticket — Receber: título", status **EM PROGRESSO**, para `almoxarife`, com link `/receipt`, e grava como etapa **`V4`**. 🟢 (`:356-375`)
- **RN-12** — **`V5` (recebimento):** conclui a tarefa gravada como `V4`. 🟢 (`:378-381`)
- **RN-13** — **`GESTOR_URGENT`:** cria "🚨 URGENTE — ticket — título", status **AGUARDANDO APROVAÇÃO**, para o aprovador designado do solicitante (`profiles.approver_id`) ou os gestores do departamento; **sem nenhum, cai em todos os `aprovador`**. **`GESTOR_APPROVED` / `GESTOR_REJECTED`:** atualizam essa tarefa (se existir) para **APROVADO** / **REPROVADO**. 🟢 (`:386-413`)
- **RN-14** — A etapa gravada na trilha usa nomes **diferentes** dos da entrada: `V3_approved` grava **`V3`**; `V1`, `V2`, `V4` e `GESTOR_URGENT` gravam o próprio nome. `V3_rejected`, `V5`, `GESTOR_APPROVED` e `GESTOR_REJECTED` não gravam nada. 🟢
- **RN-15** — **Quem chama o quê:** as telas de módulo (M1–M6) disparam `V1` na criação; a Cotação dispara `V2`; a Aprovação dispara `V3_*`; a Compra, `V4`; o Recebimento, `V5`; a ciência do gestor dispara `GESTOR_*`; a página do link rápido dispara `V3_approved`/`V3_rejected` depois de decidir. 🟢 (busca: 12 arquivos de tela)
- **RN-16** — Sem nenhum responsável resolvido (papel sem usuários, e-mail sem perfil no VP Click), a tarefa é criada **sem responsável** (`main_assignee_id = null`, secundários vazios). 🟢 (`:185-196`)

### Resolução de responsáveis e lista

- **RN-17** — Responsáveis por papel: lê `user_roles` do VPRequisições → e-mails em `profiles` → procura **o perfil do VP Click com o mesmo e-mail** (uma consulta por e-mail, em paralelo). **E-mail sem conta no VP Click é descartado em silêncio.** A comparação é por e-mail **exato**, sem normalizar caixa. 🟢 (`:114-152`) 🟡
- **RN-18** — **Escolha da lista:** procura no VP Click o workspace cujo nome (maiúsculas, sem espaços) **contém `VPREQUISIC`**, pega a **primeira** lista dele (sem ordem definida) e guarda em memória do processo; se falhar ou não achar, usa `VPCLICK_LIST_ID` (ou o id fixo). O cache vale **até o processo reiniciar** e **não** invalida se a lista mudar. 🟢 (`:34-54`)
- **RN-19** — Tarefas criadas com prioridade fixa **"Média"**; título, descrição em texto com marcação (`**negrito**`), status em português com acento ("EM PROGRESSO", "AGUARDANDO APROVAÇÃO", "CONCLUÍDO"…). **Os valores de status precisam existir no VP Click**; o código não confere. 🟢 (`:25-32`, `:197`)
- **RN-20** — `moduleLabel` traduz `M1`–`M6` e categorias em minúsculas (`produto`, `viagem`…) por **prefixo**; **M7 e demais caem no valor cru**. 🟢 (`:244-258`)

### Vínculo e consistência

- **RN-21** — O id da tarefa criada é gravado como linha em **`audit_logs`** (`action = VPCLICK_TASK_CREATED`, `details = {stage, vpclick_task_id}`) **com a chave de serviço**, **sem ator** (`actor_id` nulo, `actor_name` nulo). 🟢 (`:213-230`)
- **RN-22** — A busca da tarefa de uma etapa lê os **20 eventos mais recentes** `VPCLICK_TASK_CREATED` da requisição e pega o primeiro da etapa pedida. Se a criação da tarefa falhou (`null`), **nada é gravado** e as etapas seguintes **não encontram a tarefa** para atualizar: a corrente de tarefas quebra em silêncio. 🟢 (`:233-240`, `:306`)
- **RN-23** — **Não há deduplicação:** chamar a mesma etapa duas vezes cria duas tarefas (e dois eventos); a busca usa a mais recente. Reabertura de cotação, devolução e novo envio geram **novas tarefas sem fechar as antigas**. 🟢 (ausência) 🟡
- **RN-24** — Esses eventos **poluem a trilha**: `VPCLICK_TASK_CREATED` é **excluído** da timeline de logs e do feed do Analytics, mas **continua** na tabela, no PDF (sem filtro), na tela de Movimentações em detalhe, na contagem do teto de 5 000 eventos e na decisão de "requisição sem eventos". 🟢 (`logs/api.ts:369`; `analytics/api.ts:666`; `pdf/template.ts`; ver `auditoria-e-logs`)
- **RN-25** — **Sem retentativa nem fila:** falha de rede ou do VP Click perde a atualização; o próximo evento da mesma requisição não recupera o que faltou. 🟢 (ausência)
- **RN-26** — A função **sempre responde `{ ok: true }`**, inclusive quando nada foi criado (sem chave, falha de rede). Só uma exceção inesperada gera `console.warn`; falhas dos ajudantes **nem isso**. 🟢 (`:414-419`; `:76-81`)

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Criar tarefa no VP Click para a próxima etapa do fluxo | Should | Etapa concluída gera tarefa para o papel responsável, com link |
| RF-02 | Atualizar o status da tarefa da etapa anterior | Should | Etapa seguinte conclui (ou reprova) a tarefa anterior |
| RF-03 | Escalonar requisição urgente ao aprovador designado | Should | `GESTOR_URGENT` cria tarefa 🚨 para o designado ou gestores |
| RF-04 | Nunca bloquear o fluxo principal | Must | Falha do VP Click não impede cotar, aprovar, comprar nem receber |
| RF-05 | Guardar o vínculo requisição ↔ tarefa | Must | `VPCLICK_TASK_CREATED` com etapa e id da tarefa |
| RF-06 | Resolver responsáveis por papel e e-mail | Must | Usuários do papel com conta no VP Click recebem a tarefa |
| RF-07 | Escolher a lista do workspace de requisições | Should | Lista do workspace "VP REQUISICOES" (sem acento, como no código) ou a configurada |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Segurança | Função sem autenticação, com duas chaves de serviço; muda tarefas reais | `server.ts:284-420` | 🟢 |
| Segurança | Escrita em outro projeto Supabase com chave de serviço do VP Click | `:58-82` | 🟢 |
| Segurança | Padrões fixos de URL, lista e base de links no código | `:16-21` | 🟢 |
| Disponibilidade | Falhas engolidas: o fluxo principal nunca quebra, mas a integração pode ficar parada sem sinal | `:76-81`, `:414-419` | 🟢 |
| Observabilidade | Sem log persistente (diferente do WhatsApp); só `console.warn` raro | `:414-419` | 🟢 |
| Integridade | Sem deduplicação, sem retentativa, corrente quebra se uma criação falhar | `:233-240`, `:306` | 🟢 |
| Integridade | Eventos de vínculo gravados sem ator, na trilha de auditoria | `:213-230` | 🟢 |
| Desempenho | Várias chamadas HTTP sequenciais por etapa (papéis, e-mails, perfis, lista, tarefa, vínculo) | `:293-413` | 🟢 |
| Manutenibilidade | Regra de "quem dá a ciência" copiada (terceira cópia) | `:154-174` | 🟢 |
| Testabilidade | Nenhum teste da unit | — | 🟢 |

> Inferido a partir do código. Validar com quem administra o VP Click.

## Critérios de Aceitação

```gherkin
Dado uma requisição M1 criada, com 2 usuários de papel comprador que têm conta no VP Click
Quando a tela dispara a etapa V1
Então é criada a tarefa "M1-… — título", status PENDENTE, com os dois como responsáveis
  E um evento VPCLICK_TASK_CREATED (etapa V1) é gravado na trilha

Dado a tarefa V1 existente
Quando a cotação é finalizada (V2)
Então a V1 vira CONCLUÍDO e é criada a tarefa de aprovação para todos os aprovadores

Dado uma aprovação reprovada (V3_rejected)
Quando a etapa é disparada
Então a tarefa da cotação (V2) vira REPROVADO e nenhuma tarefa nova é criada

Dado uma requisição urgente sem aprovador designado nem gestor do departamento
Quando GESTOR_URGENT é disparado
Então a tarefa vai para todos os aprovadores

Dado que a chave do VP Click não está configurada
Quando qualquer etapa é disparada
Então nada é criado, nenhum erro aparece e a função responde ok   # comportamento atual, ver lacuna 3

Dado um chamador sem login
Quando chama notifyVpClickStage com um requisitionId real e a etapa V3_rejected
Então hoje a tarefa V2 real é marcada REPROVADO   # comportamento atual, ver lacuna 1
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Não bloquear o fluxo principal | Must | A integração é efeito colateral |
| Vínculo requisição ↔ tarefa | Must | Sem ele não há como atualizar a tarefa seguinte |
| Tarefa por etapa | Should | Entrega o valor da integração ao gestor de tarefas |
| Atualização do status anterior | Should | Mantém o quadro correto |
| Escalonamento urgente | Should | Evita atraso na ciência |

> Prioridade inferida pelo desenho (efeito colateral) e pelo uso em 12 telas.

## Lacunas e Riscos

1. 🔴 **Função sem autenticação**, com chaves de serviço de dois projetos: qualquer um cria tarefas no VP Click ou muda o status de tarefas reais; depende da mesma abertura da página pública do link rápido.
2. 🔴 **Chave de serviço do VP Click** com poder total sobre outro projeto; escopo e rotação desconhecidos.
3. 🔴 **Falha invisível:** sem chave, sem lista, sem e-mail correspondente ou com VP Click fora do ar, nada é criado e ninguém é avisado; o status devolvido é sempre `ok`.
4. 🟡 **Corrente quebrável:** se uma tarefa não for criada, as etapas seguintes não acham a anterior; reabertura e reenvio criam tarefas novas sem fechar as antigas.
5. 🟡 **Eventos sem ator na trilha de auditoria** (e dentro do teto de 5 000 eventos do Monitor/Movimentações); aparecem no PDF.
6. 🟡 **Aprovação sem alçada:** `V2` avisa **todos** os aprovadores, não só os da alçada do valor (o WhatsApp usa a alçada); `V1` usa `comprador` enquanto o WhatsApp usa `cotador`.
7. 🟡 **Padrões fixos** (URL, lista, base de links) e cache de lista até reiniciar; escolha da "primeira lista" sem ordem.
8. 🟡 **Entrada sem limite de tamanho** e `requisitionId` sem formato de uuid.
9. 🟡 **Status em texto** com acento precisam existir no VP Click; sem verificação.
10. 🔴 **Cobertura:** o VP Click é outro sistema (esquema das tabelas `workspaces`, `lists`, `tasks`, `profiles` não está no repositório); não há testes; o estado real em produção (chave configurada? tarefas sendo criadas?) é desconhecido. A unit está marcada como `partial` no mapeamento.

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `src/features/vpclick/server.ts` | `notifyVpClickStage` (nove etapas), `vpRest`, `vpreqRest`, `resolveListId`, `createTask`, `updateTaskStatus`, `saveTaskId`, `getTaskId`, `getAssigneesByRole`, `getVpClickIdsForUserIds`, `resolveGestorUserIds`, `moduleLabel`, `STATUS` | 🟢 |
| `src/features/vpclick/client.ts` | `notifyVpClickClient`, `VpClickStage`, `VpClickNotifyInput` | 🟢 |
| `src/lib/audit-actions.ts` | `VPCLICK_TASK_CREATED` (rótulo, sem etapa) | 🟢 |
| `src/features/logs/api.ts`, `analytics/api.ts` | filtro de `VPCLICK_TASK_CREATED` | 🟢 |
| `src/routes/*.tsx` (12 telas) | pontos de chamada de `notifyVpClickClient` | 🟡 por busca |

## Decisões da Revisão (2026-11-29)

> Respostas do usuário à Revisão (`questions.md`). Registradas aqui; o código não foi alterado.

- **P1 — Corrigir.** `notifyVpClickStage` deve verificar token e papel.
- **P8 — Corrigir.** `GESTOR_URGENT` passa a ser disparado também por M3 e M4 quando a urgência for `URGENT`.
