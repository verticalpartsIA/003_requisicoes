# vpclick, Design Técnico

> Spec `design.md` da unit **VP Click**: o COMO.
> Fontes lidas por inteiro: `src/features/vpclick/server.ts` e `client.ts`. O esquema do VP Click (outro sistema) **não está no repositório**; tudo o que se sabe dele vem do que o código escreve e lê.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Interface

### Server function 🟢 (`createServerFn`, `POST`, sem verificação de sessão)

| Função | Entrada (zod) | Saída |
|--------|---------------|-------|
| `notifyVpClickStage` | `stage` (9 valores), `requisitionId` (texto), `ticketNumber`, `title`, `module`, `requesterName`, `requiresReceipt?` (padrão `false`), `requesterId?`, `requesterDepartment?` | `{ ok: true }` sempre |

### Cliente

| Símbolo | Assinatura | Observação |
|---------|-----------|------------|
| `notifyVpClickClient` | `(input: VpClickNotifyInput) → Promise<void>` | Envoltório; completa `requiresReceipt` com `false`; chamar com `void … .catch`. 🟢 |
| `VpClickStage` | união das 9 etapas | `V1`, `V2`, `V3_approved`, `V3_rejected`, `V4`, `V5`, `GESTOR_URGENT`, `GESTOR_APPROVED`, `GESTOR_REJECTED`. 🟢 |

### Funções internas 🟢

| Símbolo | Papel |
|---------|-------|
| `vpRest(path, {method, body})` | REST do VP Click com a chave de serviço dele; **sem chave devolve `null`**; erro HTTP ou de rede devolve `null`. |
| `vpreqRest(path, {method, body, headers})` | REST do VPRequisições com a chave de serviço; mesmo comportamento de `null`. |
| `resolveListId()` | Procura workspace por nome e a primeira lista; cache em variável do módulo; senão `VPCLICK_LIST_ID`/padrão. |
| `getUserIdsByRole`, `getEmailsByUserIds`, `getVpClickUserIdByEmail`, `getVpClickIdsForUserIds`, `getAssigneesByRole` | Papel → usuários → e-mails → perfis do VP Click. |
| `resolveGestorUserIds(requesterId, department)` | Aprovador designado ou gestores do departamento. |
| `createTask({title, description, status, assigneeIds})` | `POST tasks`; primeiro responsável vira principal, os demais secundários; prioridade "Média". |
| `updateTaskStatus(taskId, status)` | `PATCH tasks?id=eq.<id>`. |
| `saveTaskId(requisitionId, ticket, stage, taskId)` | `POST audit_logs` com `VPCLICK_TASK_CREATED`. |
| `getTaskId(requisitionId, stage)` | Lê os 20 eventos mais recentes de vínculo e pega o da etapa. |
| `moduleLabel(module)` | Rótulo por prefixo (M1–M6 e categorias em minúsculas). |

### Configuração 🟢

| Variável | Padrão no código | Linha |
|----------|------------------|-------|
| `VPCLICK_URL` | `https://sfpnjwllcmentoocylow.supabase.co` | `:16` |
| `VPCLICK_SERVICE_KEY` | vazio (integração desligada) | `:17` |
| `VPCLICK_LIST_ID` | `f20b0470-efe0-450d-ae2e-1d941564a006` | `:18` |
| `VPREQ_BASE_URL` | `https://maroon-dove-178367.hostingersite.com` | `:19` |
| `VITE_SUPABASE_URL` | `https://vvgcrhtmzvssfdazkkzk.supabase.co` | `:20` |
| `SUPABASE_SERVICE_ROLE_KEY` | vazio (leituras e gravação do vínculo desligadas) | `:21` |

### Tabelas tocadas 🟢

| Sistema | Tabela | Operação |
|---------|--------|----------|
| VP Click | `workspaces`, `lists` | leitura (escolha da lista) |
| VP Click | `profiles` | leitura por e-mail |
| VP Click | `tasks` | `POST` (criar), `PATCH` (status) |
| VPRequisições | `user_roles`, `profiles`, `department_managers` | leitura |
| VPRequisições | `audit_logs` | `POST` (vínculo) e leitura (`VPCLICK_TASK_CREATED`) |

### Mapa de etapas

| Entrada | Fecha | Cria (status, responsáveis) | Grava como |
|---------|-------|----------------------------|-----------|
| `V1` | — | "ticket — título" (PENDENTE, `comprador`) | `V1` |
| `V2` | V1 → CONCLUÍDO | "… Cotação: título" (AGUARDANDO APROVAÇÃO, `aprovador`) | `V2` |
| `V3_approved` | V2 → CONCLUÍDO | "… Aprovado: título" (APROVADO, `comprador`) | `V3` |
| `V3_rejected` | V2 → REPROVADO | — | — |
| `V4` | V3 → CONCLUÍDO | se `requiresReceipt`: "… Receber: título" (EM PROGRESSO, `almoxarife`) | `V4` |
| `V5` | V4 → CONCLUÍDO | — | — |
| `GESTOR_URGENT` | — | "🚨 URGENTE — … " (AGUARDANDO APROVAÇÃO, designado/gestores/`aprovador`) | `GESTOR_URGENT` |
| `GESTOR_APPROVED` | `GESTOR_URGENT` → APROVADO | — | — |
| `GESTOR_REJECTED` | `GESTOR_URGENT` → REPROVADO | — | — |

🟢 (`server.ts:284-413`)

## Fluxo Principal

1. A tela conclui a etapa e chama `notifyVpClickClient({stage, …})` sem esperar. 🟢
2. `notifyVpClickStage` valida o corpo e escolhe o ramo da etapa. 🟢
3. Se a etapa fecha uma anterior: `getTaskId` lê os últimos 20 vínculos da requisição (VPRequisições), acha o id da tarefa da etapa e `updateTaskStatus` altera o status no VP Click. 🟢
4. Se a etapa cria tarefa: resolve os responsáveis (papel → usuários → e-mails → perfis do VP Click, uma consulta por e-mail em paralelo). 🟢
5. `createTask`: resolve a lista (cache ou busca), monta o título e a descrição com ticket, título, módulo, solicitante e o link do sistema, e faz `POST tasks`. 🟢
6. Se a criação devolve um id, `saveTaskId` grava o vínculo em `audit_logs`. 🟢
7. Qualquer exceção é capturada e vai para `console.warn`; a resposta é sempre `{ok: true}`. 🟢

## Fluxos Alternativos

- **Sem `VPCLICK_SERVICE_KEY`:** `vpRest` devolve `null` em tudo; nada é criado nem atualizado; sem aviso. 🟢
- **Sem `SUPABASE_SERVICE_ROLE_KEY`:** `vpreqRest` devolve `null`; sem responsáveis, sem vínculo e sem busca de tarefa anterior. 🟢
- **Erro HTTP do VP Click ou do VPRequisições:** devolve `null` (resposta ignorada, sem log). 🟢
- **Falha ao escolher a lista:** cai no `VPCLICK_LIST_ID` ou no id fixo. 🟢
- **Papel sem usuários, e-mail sem conta no VP Click:** tarefa sem responsável (`main_assignee_id = null`). 🟢
- **Tarefa da etapa anterior não encontrada:** o fechamento é pulado em silêncio. 🟢
- **`GESTOR_URGENT` sem designado nem gestores:** usa todos os `aprovador`. 🟢
- **`V4` sem `requiresReceipt`:** só fecha a V3, sem tarefa de recebimento. 🟢
- **Módulo desconhecido (inclusive M7):** o rótulo é o valor cru. 🟢

## Dependências

- **VP Click** (projeto Supabase `sfpnjwllcmentoocylow`), por REST com chave de serviço; tabelas `workspaces`, `lists`, `profiles`, `tasks`. 🟢
- **VPRequisições** por REST direto (não usa `lib/supabase-rest`). 🟢
- `@tanstack/react-start`, `zod`; `fetch` global. 🟢
- Consumidores: 12 telas (`products`, `trips`, `services`, `maintenance`, `freight`, `rental` para `V1`; `quoting` para `V2`; `approval` e `aprovar.$token` para `V3_*` e `GESTOR_*`; `purchasing` para `V4`; `receipt` para `V5`). 🟢
- Compartilha o laço de abertura com `whatsapp/server.ts` (que importa o cliente do VP Click) e com a página pública do link rápido. 🟢

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Integração como efeito colateral que nunca lança nem bloqueia o fluxo | `server.ts:7-8`, `:414-419` | 🟢 |
| Escrita direta no banco do VP Click por REST com chave de serviço (sem API própria) | `:58-82` | 🟢 |
| Vínculo requisição ↔ tarefa guardado na trilha de auditoria do próprio sistema | `:212-240` | 🟢 |
| Responsáveis resolvidos por e-mail entre dois sistemas | `:122-146` | 🟢 |
| Uma tarefa por etapa, fechando a anterior | `:293-381` | 🟢 |
| Lista escolhida por nome de workspace, com cache em memória e padrão fixo | `:34-54` | 🟢 |
| Escalonamento urgente com queda para todos os aprovadores | `:386-404` | 🟢 |
| Ajudantes próprios de REST em vez dos da base (`supabaseRest`, `env.ts`) | `:58-110` | 🟢 |
| Padrões de URL, lista e base de links no código | `:16-21` | 🟢 |
| Regra de "quem dá a ciência" copiada de `features/gestor/api.ts` | `:154-157` | 🟢 |
| Etapas gravadas com nomes próprios (`V3` para `V3_approved`) | `:346`, `:373` | 🟢 |

## Estado Interno

- **Memória do processo:** `_cachedListId` (id da lista), sem invalidação nem expiração. Com várias instâncias, cada uma tem o seu. 🟢
- **Banco do VPRequisições:** vínculos como linhas de `audit_logs`. 🟢
- **Banco do VP Click:** tarefas e seus status. 🟢
- **Nenhum estado de tela** (a unit só tem o envoltório de cliente). 🟢

## Observabilidade

- Um `console.warn("[vpclick]", etapa, ticket, mensagem)` para exceção inesperada; ajudantes REST **não registram** nada. 🟢
- A trilha de auditoria registra a **criação** de tarefa (com ator nulo), não a atualização de status nem as falhas. 🟢
- Sem métrica, alerta ou painel; sem como saber se a integração está parada. 🟢

## Riscos e Lacunas

- 🔴 Função aberta, com duas chaves de serviço; altera tarefas reais; a abertura é mantida pela página pública do link rápido.
- 🔴 Falha invisível: `null` em tudo, resposta sempre `ok`.
- 🔴 Chave de serviço do VP Click com escopo total sobre outro projeto.
- 🟡 Corrente quebrável (tarefa não criada → etapa seguinte não acha); sem deduplicação nem retentativa; reabertura gera tarefas novas.
- 🟡 Vínculos sem ator em `audit_logs` (entram no teto de 5 000 eventos do Monitor; aparecem no PDF).
- 🟡 Cache de lista até reiniciar; escolha da primeira lista sem ordem; padrões fixos.
- 🟡 `V2` avisa todos os aprovadores (sem alçada); `V1` usa `comprador` (WhatsApp usa `cotador`).
- 🟡 Várias chamadas HTTP em série por etapa (papéis, e-mails, perfis, lista, tarefa, vínculo); sem lote.
- 🔴 Esquema do VP Click, estado real da integração em produção e existência dos status ("EM PROGRESSO", "AGUARDANDO APROVAÇÃO", "CONCLUÍDO"…) não verificados.
