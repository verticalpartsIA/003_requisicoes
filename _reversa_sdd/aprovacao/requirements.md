# aprovacao

> Spec `requirements.md` da unit **V3 — Aprovação por alçada** (decisão do ticket inteiro ou por item, e link de aprovação rápida por WhatsApp).
> Fontes lidas: `src/features/approvals/{client,item-decisions,quick-link,quick-link.server}.ts` e `api.ts` (`:215-298`) por inteiro, `src/routes/approval.tsx` (`:1-1240` por inteiro e o restante por amostragem de textos e botões), `src/routes/aprovar.$token.tsx` (`:1-100` e textos), `database/004`, `025`, `031`, `036`, `038`, e de `src/features/whatsapp/server.ts` o trecho `:134-139` e `:300-380`.
> **Fora desta unit:** a ciência do gestor (`GestorSection` e `AguardandoGestorSection`) mora no mesmo arquivo `approval.tsx`, mas é a unit `gestor-departamento`. Aqui só aparece o que toca a decisão por alçada.
> Legenda: 🟢 confirmado no código · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Visão Geral

V3 é a etapa em que a requisição cotada (status `APROVAÇÃO`) recebe a **decisão financeira** de quem tem alçada para o valor total. Há **três caminhos de decisão**: 🟢

1. **Ticket inteiro, pela tela (`/approval`):** aprovar ou reprovar, para requisições sem aprovação por item (M3 a M6 e M1 de um item).
2. **Por item, pela tela:** M1 com 2 ou mais itens e M2; o aprovador decide item a item (ou em lote), numa transação única no banco.
3. **Ticket inteiro, pelo link rápido do WhatsApp (`/aprovar/<token>`):** um toque no celular, sem login, uso único.

Aprovado (total ou parcial), o ticket segue para `COMPRA`; reprovado (ou todos os itens reprovados), vai a `REJEITADO`. 🟢

## Responsabilidades

- Listar as aprovações pendentes que o usuário tem alçada para decidir, com filtros e contagem por nível. 🟢
- Mostrar a requisição, o fornecedor vencedor, o critério e (em M1) o custo médio da Omie ao vivo, para embasar a decisão. 🟢
- Registrar a decisão (aprovar ou reprovar o ticket) com justificativa e auditoria. 🟢
- Registrar a decisão por item de forma atômica e permitir aprovar ou reprovar vários itens de uma vez. 🟢
- Emitir links de aprovação rápida e receber a decisão por eles. 🟢
- Avisar VP Click, WhatsApp (comprador e requisitante) e abrir o deep-link `?req=` direto na decisão. 🟢

## Regras de Negócio

### Acesso e fila

- **RN-01** — A rota `/approval` aceita `?req=<requisitionId>` e abre direto o diálogo da decisão. Se o item não estiver mais na fila, mostra "Esse item não está mais disponível — provavelmente já foi decidido." 🟢 (`approval.tsx:95-105`, `:795-817`)
- **RN-02** — Entra na página quem é `admin`, `aprovador` ou **gestor** (de departamento ou aprovador pessoal de alguém); quem não é nenhum vê "Acesso restrito". A seção "V3 — Aprovação" só aparece a `admin` e `aprovador`. **O `admin` entra** (o guard `["aprovador"]` só é montado para quem não tem acesso). 🟢 (`approval.tsx:774`, `:1085-1091`, `:1133`)
- **RN-03** — A fila traz as aprovações `decision = pending`, da mais antiga para a mais nova. O `admin` vê todas; o `aprovador` vê só as de nível **menor ou igual** ao maior `approval_tier` dos seus papéis. Aprovador sem `approval_tier` não vê nada. 🟢 (`client.ts:27-56`)
- **RN-04** — Só entram na lista as aprovações cuja requisição está em `APROVAÇÃO`; as demais são descartadas em silêncio. 🟢 (`client.ts:60-70`)
- **RN-05** — Itens por aprovação (`approval_items`) só são lidos para M1 e M2; sem itens, a aprovação segue o caminho do ticket inteiro. 🟢 (`client.ts:100-107`)
- **RN-06** — A tela mostra três cartões de contagem (níveis 1, 2 e 3) calculados sobre a fila **sem filtros**, filtros por busca (ticket, título, solicitante), módulo (M1 a M6) e alçada, e um atalho ao histórico do ticket. Os limites dos níveis vêm de `settings` (padrão 1.500 e 3.500); falha ao lê-los cai nos padrões em silêncio. 🟢 (`approval.tsx:693-705`, `:1095-1107`, `:1145-1159`)
- **RN-07** — O nível de cada aprovação é gravado na cotação (`approval_level`, pelo valor total) e **não é recalculado** na tela. 🟢 (unit `cotacao`, RN-21)

### Decisão do ticket inteiro (sem itens)

- **RN-08** — O diálogo mostra nível, justificativa do requisitante, resumo de M5 (se M5), critério de vitória e fornecedores com o vencedor, e o campo "Justificativa". 🟢 (`approval.tsx:1310-1760`)
- **RN-09** — **Reprovar exige justificativa** (só na tela: "Informe uma justificativa para reprovar a requisição."). **Aprovar não exige.** 🟢 (`approval.tsx:863-869`)
- **RN-10** — Aprovar: `approvals` recebe `decision = approved`, `justification`, `decided_at` e `approver_id`; a requisição vai a `COMPRA`; grava `APPROVAL_GRANTED` com a justificativa. Reprovar: `decision = rejected`, requisição `REJEITADO`, `APPROVAL_REJECTED`. A falha da auditoria só gera `console.warn`; as outras falhas lançam. 🟢 (`client.ts:140-228`)
- **RN-11** — Aprovar e reprovar são **duas escritas separadas** (aprovação e requisição), sem transação e sem conferir quantas linhas mudaram. 🟢 (`client.ts:152-168`)
- **RN-12** — Depois de aprovar: VP Click `V3_approved`, WhatsApp `COMPRA_APROVADA` (compradores) e `REQUISITANTE_APROVADO_FINANCEIRO`. Depois de reprovar: VP Click `V3_rejected` e WhatsApp `REQUISITANTE_REPROVADO_FINANCEIRO` com o motivo. Falha de aviso só gera `console.warn`. 🟢 (`approval.tsx:819-903`)

### Decisão por item (M1 com 2+ itens e M2)

- **RN-13** — Cada item recebe **Aprovar** ou **Reprovar**; "Confirmar" só habilita com **todos** decididos e, se há reprovado, com a justificativa preenchida ("Informe o motivo da reprovação — ele é enviado ao requisitante."). 🟢 (`approval.tsx:905-921`, `:1043`)
- **RN-14** — Decisão em lote: "Aprovar todos" e "Reprovar todos" (ou "…do filtro"), e "Aprovar"/"Reprovar" sobre os itens marcados; um filtro por fornecedor restringe o lote. Uma confirmação mostra contagem e valor aprovado e reprovado e avisa "Todos os itens reprovados — a requisição será encerrada." 🟢 (`approval.tsx:1029-1075`, `:1420-1665`; `item-decisions.ts`)
- **RN-15** — A gravação é a função `decide_approval_items(approval_id, decisions, notes)`, **numa transação única**, `SECURITY INVOKER` (as políticas continuam valendo). Ela: 🟢 (`031`)
  - exige sessão ("Sessão expirada — entre novamente.");
  - trava a aprovação e a requisição (`FOR UPDATE`);
  - recusa se a aprovação já foi decidida ("…por outra pessoa — atualize a página.");
  - recusa se o usuário não tem alçada para o nível ("Você não tem alçada para aprovar o nível N.");
  - recusa se a requisição não está mais em `APROVAÇÃO`;
  - exige uma decisão válida por item, sem repetição, **cobrindo todos os itens** ("Decida todos os N itens antes de confirmar.");
  - exige o motivo se houver item reprovado;
  - se **todos** os itens forem reprovados: aprovação `rejected`, requisição `REJEITADO`, `APPROVAL_REJECTED`; caso contrário (aprovado total ou parcial): aprovação `approved`, requisição `COMPRA`, `APPROVAL_GRANTED`;
  - grava a decisão, a observação e `decided_at` em cada `approval_items`, e o status do `requisition_items` (`approved` ou `rejected`);
  - confere o número de linhas afetadas (falha com "Sem permissão para…" quando a política bloqueia).
- **RN-16** — A mesma observação (a justificativa) é gravada em **todos** os itens, inclusive nos aprovados. 🟢 (`031`, `UPDATE approval_items … notes = v_notes`)
- **RN-17** — A função **não recalcula** `approvals.total_value` nem `approval_level` depois de itens reprovados: o total continua sendo o da cotação. 🟢 (`031`)
- **RN-18** — Aprovação parcial: VP Click `V3_approved`; WhatsApp `COMPRA_APROVADA` (compradores); ao requisitante, `REQUISITANTE_APROVADO_PARCIAL` com a lista de itens reprovados (rótulo por código, descrição, quantidade e fornecedor), a quantidade aprovada e o motivo. Tudo reprovado: `V3_rejected` e `REQUISITANTE_REPROVADO_FINANCEIRO`. 🟢 (`approval.tsx:938-1012`)
- **RN-19** — **Custo Omie ao vivo (só M1):** ao abrir uma requisição M1, a tela busca o custo médio de cada código de produto e mostra "Custo médio", "Sem histórico de compra na Omie" ou "Produto não encontrado no Omie"; é só informativo e não bloqueia a decisão. 🟢 (`approval.tsx:722-755`, render `:1355-1395`)
- **RN-20** — Os itens de M1 mostrados para comparação com a Omie vêm de `module_data.items` (sempre presente), não de `requisition_items`. 🟢 (`client.ts:164-176`)

### Link de aprovação rápida (`/aprovar/<token>`)

- **RN-21** — O link é emitido quando o estágio `APROVACAO_PENDENTE` é notificado: um token para **cada aprovador** que recebe a mensagem; se a emissão falhar, a mensagem sai com o link normal do sistema (`/approval?req=`). 🟢 (`whatsapp/server.ts:318-348`)
- **RN-22** — **Quem recebe:** os aprovadores com `approval_tier` **exatamente igual** ao nível do valor (`approval_tier=eq.<nível>`); aprovadores de tier maior (que também teriam alçada) e `admin` **não** recebem a mensagem. 🟢 (`whatsapp/server.ts:134-139`, `:318-320`)
- **RN-23** — O token tem 32 bytes aleatórios (base64url); só o **hash SHA-256** vai ao banco; vale **24 horas** (definido na emissão), é de **uso único** e amarrado a uma aprovação e a um aprovador. Links emitidos antes da migração `038` mantêm o prazo de 4 horas. 🟢 (`quick-link.server.ts`, `036`, `038`)
- **RN-24** — A página mostra, sem login, o nível, o valor total, o título, o módulo, a justificativa do solicitante e os fornecedores vencedores; o link **não decide itens individuais**: decide o ticket **inteiro** (aprovar tudo ou reprovar tudo), e aponta para `/approval?req=` para a decisão parcial. 🟢 (`quick-link.ts:36-110`, `aprovar.$token.tsx`, cabeçalho da `036`)
- **RN-25** — Estados da prévia: `invalid` ("Link inválido."), `used` ("Este link já foi usado."), `expired` ("Este link expirou (validade de 24 horas). Abra o sistema para decidir."), `decided` ("Esta aprovação já foi decidida."), `not_pending` ("A requisição não está mais aguardando aprovação."), `ok`. Abrir o link **não o consome**. 🟢 (`quick-link.ts:48-94`)
- **RN-26** — A decisão chama a função `quick_decide_approval` (`SECURITY DEFINER`, só `service_role`): trava o link e a aprovação; recusa link usado, expirado ou aprovação decidida; **revalida a alçada do dono do link** (admin, ou aprovador com `approval_tier` maior ou igual ao nível); exige a requisição em `APROVAÇÃO`; reprovar exige motivo; decide **todos** os itens (se houver) com a mesma decisão; grava `approvals`, status da requisição (`COMPRA` ou `REJEITADO`) e a auditoria `APPROVAL_GRANTED`/`APPROVAL_REJECTED` com `actor_id` e nome do aprovador e `via: whatsapp_quick_link`; marca o link como usado. 🟢 (`036`, `038`)
- **RN-27** — A decisão pelo link **não recalcula** o total e não faz decisão parcial; num ticket com itens aprova ou reprova todos de uma vez. 🟢 (`036`)
- **RN-28** — Na página, reprovar exige o motivo (até 1000 caracteres); depois da decisão a própria página dispara os mesmos avisos do fluxo logado (VP Click e WhatsApp), sem bloquear. 🟢 (`aprovar.$token.tsx:55-100`, `:168-169`)
- **RN-29** — O erro de negócio da função volta em português e aparece como está na página. 🟢 (`quick-link.ts:130-155`)

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Listar as aprovações pendentes que o usuário pode decidir | Must | RN-01 a RN-07 |
| RF-02 | Aprovar ou reprovar o ticket inteiro com justificativa e auditoria | Must | RN-08 a RN-12 |
| RF-03 | Decidir por item, em lote e de forma atômica | Must | RN-13 a RN-18 |
| RF-04 | Avançar a requisição para `COMPRA` ou `REJEITADO` | Must | RN-10, RN-15 |
| RF-05 | Notificar compradores e requisitante | Should | RN-12, RN-18 |
| RF-06 | Mostrar o custo Omie de M1 | Could | RN-19 |
| RF-07 | Emitir e aceitar o link de aprovação rápida | Should | RN-21 a RN-29 |
| RF-08 | Abrir a decisão por deep-link `?req=` | Should | RN-01 |
| RF-09 | Restringir a decisão pela alçada do aprovador | Must | RN-03, RN-15, RN-26; políticas do banco |
| RF-10 | Mostrar o resumo de M5 e a justificativa do requisitante | Should | RN-08 |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Segurança | A alçada é imposta no banco: `approvals_update_aprovador` (`decision = pending` e `can_approve_level`), onde o `admin` aprova qualquer nível e o `aprovador` o nível menor ou igual ao seu `approval_tier` | `database/004:25-37` | 🟢 |
| Segurança | Aprovação decidida só pode voltar a `pending`: política `approvals_reopen_comprador` e trigger `enforce_approvals_reopen_transition` | `database/025` | 🟢 |
| Segurança | O link rápido: token de 256 bits, só o hash no banco, uso único, 24 h, amarrado a aprovação e aprovador, tabela sem política (só service role), função decisória só para `service_role` | `036`, `quick-link.server.ts` | 🟢 |
| Segurança | **O ticket inteiro decidido pelo link rápido não exige login**: quem tiver a mensagem do WhatsApp aprova dinheiro; o único freio é o token, o prazo e o uso único | `036` (cabeçalho) | 🟢 |
| Segurança | `getQuickApproval` e `decideQuickApproval` não limitam tentativas nem registram IP | `quick-link.ts:36-155` | 🟢 |
| Segurança | **`approveRequisition` e `rejectRequisition` (server functions, service role) não verificam sessão nem papel e não gravam `approver_id`**; a rota não as importa (só os tipos) | `approvals/api.ts:220-298`, `approval.tsx:64` | 🟢 |
| Integridade | O caminho do ticket inteiro faz 3 escritas (aprovação, requisição, auditoria) **sem transação** e sem conferir linhas afetadas; um `UPDATE` bloqueado por RLS não dá erro | `client.ts:140-228` | 🟢 |
| Integridade | O caminho por item e o do link rápido são transacionais (`decide_approval_items`, `quick_decide_approval`), com `FOR UPDATE` contra decisão dupla | `031`, `036` | 🟢 |
| Integridade | O caminho do ticket inteiro **não confere** se a aprovação ainda está `pending` no momento da escrita: dois aprovadores simultâneos, o segundo cai na política de `pending` e o `UPDATE` afeta zero linhas, sem erro, enquanto a requisição é gravada de qualquer forma | `client.ts:152-168`, `004` | 🟡 (inferido; não executado) |
| Integridade | O RPC por item usa a identidade de quem chama (`auth.uid()`); o link rápido usa a do dono do link | `031`, `036` | 🟢 |
| Auditoria | `actor_id` e `actor_name` são preenchidos por trigger no caminho por item; no link rápido são gravados explicitamente; no caminho do ticket inteiro dependem do trigger `audit_logs_set_actor` | `031` (comentário), `036` | 🟡 (o trigger citado não foi lido) |
| Resiliência | Notificações fire-and-forget | `approval.tsx:827-851` | 🟢 |
| Desempenho | A fila faz consultas em cascata (aprovações, requisições, cotações, fornecedores, itens); sem paginação | `client.ts:27-230` | 🟢 |
| Usabilidade | Aprovação em lote, filtro por fornecedor, confirmação com resumo, deep-link e página mínima de um toque para celular | `approval.tsx`, `aprovar.$token.tsx` | 🟢 |

> Inferido a partir do código. Validar com a diretoria, o financeiro e a segurança da informação.

## Critérios de Aceitação

```gherkin
Cenário: Fila por alçada
  Dado um aprovador com approval_tier 2
  E aprovações pendentes de níveis 1, 2 e 3
  Quando abre "/approval"
  Então vê as de nível 1 e 2 e não vê a de nível 3

Cenário: Admin vê tudo
  Dado um usuário admin
  Quando abre "/approval"
  Então vê as aprovações de todos os níveis

Cenário: Aprovador sem tier
  Dado um aprovador com approval_tier vazio
  Quando abre "/approval"
  Então não vê nenhuma aprovação

Cenário: Aprovar o ticket inteiro
  Dado uma aprovação pendente de um M3 e a justificativa em branco
  Quando o aprovador clica em "Aprovar"
  Então a aprovação fica "approved" com approver_id e a requisição vai a "COMPRA"
  E é gravado "APPROVAL_GRANTED"
  E o comprador e o requisitante são avisados

Cenário: Reprovar sem justificativa
  Dado uma aprovação pendente e a justificativa em branco
  Quando o aprovador clica em "Reprovar"
  Então vê "Informe uma justificativa para reprovar a requisição." e nada é gravado

Cenário: Decidir por item com itens pendentes
  Dado um M1 com 3 itens e 2 decididos
  Quando o aprovador tenta confirmar
  Então "Confirmar" está desabilitado

Cenário: Reprovar um item sem motivo
  Dado um item reprovado e a justificativa em branco
  Quando o aprovador tenta confirmar
  Então vê "Informe o motivo da reprovação — ele é enviado ao requisitante."

Cenário: Aprovação parcial
  Dado um M1 com 3 itens, 2 aprovados e 1 reprovado, com motivo
  Quando o aprovador confirma
  Então a aprovação fica "approved" e a requisição vai a "COMPRA"
  E o item reprovado fica "rejected" e os demais "approved"
  E o requisitante recebe "REQUISITANTE_APROVADO_PARCIAL" com o item reprovado e o motivo

Cenário: Todos os itens reprovados
  Dado todos os itens reprovados, com motivo
  Quando o aprovador confirma
  Então a aprovação fica "rejected" e a requisição vai a "REJEITADO"

Cenário: Aprovar todos
  Dado 20 itens de dois fornecedores e o filtro "ABC Ltda"
  Quando o aprovador clica em "Aprovar todos do filtro"
  Então só os itens de "ABC Ltda" ficam aprovados

Cenário: Decisão duplicada
  Dado uma aprovação já decidida por outra pessoa
  Quando o aprovador confirma os itens
  Então vê "Esta aprovação já foi decidida por outra pessoa — atualize a página."

Cenário: Sem alçada
  Dado um aprovador de nível 1 e uma aprovação de nível 3
  Quando o RPC é chamado
  Então vê "Você não tem alçada para aprovar o nível 3."

Cenário: Link rápido, aprovar
  Dado um link válido de uma aprovação pendente de nível 2 de um aprovador com tier 2
  Quando ele toca "Aprovar"
  Então a aprovação fica "approved", a requisição vai a "COMPRA" e o link morre
  E a auditoria registra via "whatsapp_quick_link"

Cenário: Link rápido, reprovar sem motivo
  Dado um link válido
  Quando o aprovador toca "Reprovar" com o motivo em branco
  Então vê "Informe o motivo da reprovação — ele é enviado ao requisitante."

Cenário: Link usado ou vencido
  Dado um link já usado ou com mais de 24 horas
  Quando abre a página
  Então vê "Este link já foi usado." ou "Este link expirou (validade de 24 horas)…"

Cenário: Link depois da decisão pelo sistema
  Dado um link válido e a aprovação já decidida no sistema
  Quando abre a página
  Então vê "Esta aprovação já foi decidida."

Cenário: Deep-link
  Dado "/approval?req=<id>" de uma aprovação pendente
  Quando o aprovador abre
  Então o diálogo da decisão abre direto
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Fila por alçada e decisão do ticket inteiro | Must | Caminho de M3 a M6 e de M1 simples |
| Decisão por item atômica | Must | Caminho de M2 e de M1 com vários itens |
| Alçada imposta no banco | Must | Regra financeira sem fallback |
| Auditoria da decisão | Must | Rastro do ciclo |
| Notificações | Should | Não bloqueiam |
| Link rápido | Should | Pedido do diretor; nenhum dos 37 primeiros links foi usado antes de ampliar o prazo, segundo a migração `038` |
| Aprovação em lote | Should | Reduz cliques em tickets de até 29 itens |
| Custo Omie | Could | Apoio à decisão |
| Server functions `approveRequisition` e `rejectRequisition` | Won't | Sem chamador |

> Prioridade inferida por posição no fluxo e por regras explícitas no código. 🟡

## Lacunas (🔴) para validação humana

1. **Link rápido a quem tem tier maior:** só quem tem `approval_tier` igual ao nível recebe a mensagem (RN-22). Um aprovador de tier 3 (que poderia aprovar nível 1 e 2) e o `admin` ficam sem aviso. Intencional?
2. **Link rápido e dinheiro sem login:** quem tem a mensagem aprova o ticket inteiro; não há segundo fator nem limite de valor. Há um teto de valor para o link? Há bloqueio por tentativas?
3. **Decisão parcial só pela tela:** o link decide o ticket inteiro, inclusive com itens (RN-27). O aprovador sabe que está aprovando todos os itens?
4. **Total não recalculado depois de reprovar itens (RN-17):** `approvals.total_value` e `approval_level` ficam com o valor original; relatórios e a Compra que leiam o total veem o valor cheio. Quem consome o valor aprovado?
5. **Mesma observação em todos os itens (RN-16).**
6. **Ticket inteiro sem transação (RN-11):** falha entre a aprovação e a requisição deixa a aprovação `approved` com a requisição ainda em `APROVAÇÃO`; a fila a esconde (porque `decision` não é mais `pending`) e a requisição não aparece em nenhuma tela de ação.
7. **Decisão simultânea no caminho do ticket inteiro:** o segundo aprovador pode gravar a requisição mesmo sem conseguir gravar a aprovação (RN-11 e a linha de integridade).
8. **Server functions `approveRequisition` e `rejectRequisition`:** sem sessão, sem `approver_id`, sem chamador. Remover? (O `code-analysis.md` L147 já as lista como código morto.)
9. **Aprovador sem tier:** nasce vendo nada, sem aviso na tela (RN-03). O admin cadastra o tier ao dar o papel (unit `administracao`)?
10. **Prazo do link:** links anteriores à migração `038` mantêm 4 horas; a mensagem de erro agora diz 24. Há algum link antigo ainda pendente?
11. **Nível 2 e padrões:** os rótulos dos níveis usam `settings` e caem nos padrões em silêncio se a leitura falhar (RN-06); a alçada gravada foi calculada com os limites do momento da cotação.
12. **Aprovador também gestor ou cotador:** um usuário com vários papéis pode aprovar o que ele mesmo cotou? Nenhuma regra de segregação de funções foi encontrada.
13. **Segregação:** o solicitante pode aprovar a própria requisição se tiver a alçada? Nenhuma checagem foi encontrada.
14. **Trigger de ator (`audit_logs_set_actor`):** lido na migração `002`; preenche `actor_id` e `actor_name` quando nulos, também no caminho do ticket inteiro. Resolvida.
15. **Testes:** há testes só de `item-decisions` e do hash do link; nada de `client.ts`, da rota ou das funções SQL.
16. **Cobertura:** não li `approval.tsx:1240-1770` por inteiro (li textos e botões), `aprovar.$token.tsx:100-264` por inteiro, nem as funções `getUserIdsByRole*` além de `getUserIdsByRoleAndTier`.

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `src/features/approvals/client.ts` | `listPendingApprovalsClient`, `approveRequisitionClient`, `rejectRequisitionClient`, `decideItemsClient` | 🟢 |
| `src/features/approvals/item-decisions.ts` | `applyDecision`, `summarizeDecisions`, `distinctSuppliers` | 🟢 |
| `src/features/approvals/quick-link.ts` | `getQuickApproval`, `decideQuickApproval`, `QuickApprovalPreview` | 🟢 |
| `src/features/approvals/quick-link.server.ts` | `hashQuickToken`, `createApprovalQuickLink`, `QUICK_LINK_TTL_HOURS` | 🟢 |
| `src/features/approvals/api.ts` | `listPendingApprovals`, `approveRequisition`, `rejectRequisition`, tipos `ApprovalRequestItem`, `ApprovalTravelItem` | 🟡 (lido `:215-298`) |
| `src/routes/approval.tsx` | `ApprovalPage`, `openApproval`, `handleApprove`, `handleReject`, `handleM2Decide`, `decideInBulk`, efeito do custo Omie | 🟡 (`:1240-1770` por amostragem) |
| `src/routes/aprovar.$token.tsx` | página do link rápido, `decide` | 🟡 |
| `src/features/whatsapp/server.ts` | `APROVACAO_PENDENTE`, `getUserIdsByRoleAndTier` | 🟡 (lido `:134-139`, `:300-380`) |
| `database/004_approval_tiers_and_admin.sql` | `can_approve_level`, `approvals_update_aprovador` | 🟢 |
| `database/025_reopen_quotation_correction.sql` | reabertura e trigger | 🟢 |
| `database/031_decide_approval_items_atomic.sql` | `decide_approval_items` | 🟢 |
| `database/036_approval_quick_links.sql`, `038_quick_link_24h.sql` | `approval_quick_links`, `quick_decide_approval` | 🟢 |
| `src/features/approvals/__tests__/` | `item-decisions.test.ts`, `quick-link.server.test.ts` | 🟢 |

## Decisões da Revisão (2026-11-29)

> Respostas do usuário à Revisão (`questions.md`). Registradas aqui; o código não foi alterado.

- **P1 — Corrigir.** `listPendingApprovals`, `approveRequisition` e `rejectRequisition` devem verificar token e papel/alçada de quem decide.
- **P3 — Corrigir (parcial) + 🔴.** O link rápido passa a ser enviado também a aprovadores com alçada **maior** que o nível e ao `admin`. **Autoaprovação pelo link segue 🔴** (sem decisão).
- **P5 — Intencional.** A aprovação do ticket inteiro continua em duas gravações sem transação (risco aceito).
