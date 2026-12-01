# compra, Tarefas de Implementação

> Sequência executável para reimplementar a unit V4 (Compra) a partir do legado.
> Referências: `requirements.md` (RN/RF) e `design.md` desta pasta.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.
> Tarefas marcadas **(correção)** ou **(melhoria)** não reproduzem o legado: tratam um risco registrado e dependem de decisão.

## Pré-requisitos

- [ ] Tabelas `requisitions`, `approvals`, `approval_items`, `requisition_items`, `quotations`, `quotation_suppliers`, `purchases` (`requisition_id` único), `audit_logs`
- [ ] Papéis `admin` e `comprador` e as funções de papel e de visibilidade (`can_view_requisition`) (unit `autenticacao-e-papeis`)
- [ ] Trigger `audit_logs_set_actor` (`public.set_audit_actor`, migração `002`)
- [ ] Clients de notificação `vpclick` (estágio `V4`, com `requiresReceipt`) e `whatsapp` (`REQUISITANTE_COMPRADO`)
- [ ] `getM5SummaryItems` (unit `requisicoes-m5-frete`), `AccessGuard`, `useAuth`
- [ ] Unidades anteriores entregando: `aprovacao` (requisição em `COMPRA`, `approvals.decision = approved`, `approval_items`) e `cotacao` (vencedor)
- [ ] Componentes de UI: `Card`, `Badge`, `Button`, `Input`, `Select`, `Dialog`, `Checkbox`, `Label`, `Textarea`

## Tarefas

### Banco

- [ ] T-01, Tabela `purchases`: `requisition_id` `UNIQUE`, `approval_id`, `supplier_name`, `supplier_price`, `purchase_order_number`, `invoice_number`, `payment_method`, `notes`, `requires_receipt`, `purchased_at`, `buyer_id` com padrão `auth.uid()`
  - Origem no legado: `database/001_initial_schema.sql` (tabela, `:139`), `002:38-39`
  - Critério de pronto: uma segunda linha para a mesma requisição é recusada; `buyer_id` sai preenchido sem ser enviado
  - Confiança: 🟢

- [ ] T-02, Coluna `purchases.item_id`
  - Origem no legado: `database/007`
  - Critério de pronto: coluna existe e fica nula (nada a preenche; ver lacuna 8)
  - Confiança: 🟢

- [ ] T-03, Políticas de `purchases`: `SELECT` para quem enxerga a requisição (`can_view_requisition`); `INSERT` e `UPDATE` para `admin` e `comprador`
  - Origem no legado: `002:323-335`
  - Critério de pronto: `cotador` não grava compra; o requisitante lê a própria
  - Confiança: 🟢

- [ ] T-04, Política de `requisitions` `UPDATE` para `admin` e `comprador` em `ABERTO`, `COTAÇÃO`, `COMPRA` e `RECEBIMENTO`
  - Origem no legado: `002:230-240`
  - Critério de pronto: comprador move `COMPRA` para `RECEBIMENTO` ou `CONCLUÍDO`; outro papel não
  - Confiança: 🟢

### Cliente de dados

- [ ] T-05, Mapeamentos `getCategory` e `getModuleLabel` (M1 a M5; qualquer outro vira locação e "M6 — Locação")
  - Origem no legado: `src/features/purchases/client.ts:5-37`
  - Critério de pronto: M1 `produto`, M2 `viagem`, M3 `servico`, M4 `manutencao`, M5 `frete`, demais `locacao`
  - Confiança: 🟢

- [ ] T-06, `listPendingPurchasesClient`: aprovações `approved` (da mais antiga para a mais nova) → requisições em `COMPRA` → cotações e fornecedores → para M1 e M2, `approval_items` aprovados e `requisition_items`
  - Origem no legado: `client.ts:39-180`
  - Critério de pronto: ticket com 3 itens (2 aprovados) traz só os 2; requisição fora de `COMPRA` não aparece; `purchaseId` é `null`, `approvedBy` é "Aprovador"
  - Confiança: 🟢

- [ ] T-07, `confirmPurchaseClient`: ler ticket e status → `upsert` em `purchases` por `requisition_id` (campos vazios viram `null`, `purchased_at = agora`) → `UPDATE` da requisição (`RECEBIMENTO` com `completed_at` nulo, ou `CONCLUÍDO` com `completed_at = agora`) → `INSERT` `PURCHASE_CONFIRMED` (falha da auditoria só gera aviso)
  - Origem no legado: `client.ts:182-244`
  - Critério de pronto: V5 marcado leva a `RECEBIMENTO`; desmarcado, a `CONCLUÍDO`; `audit_logs` traz `old_status`, `new_status` e os `details`
  - Confiança: 🟢

### Tela

- [ ] T-08, Rota `/purchasing` com `AccessGuard` (`admin`, `comprador`) e título "V4 Compra — VPRequisições"
  - Origem no legado: `src/routes/purchasing.tsx:56-64`, `:289`
  - Critério de pronto: outro papel vê "Acesso restrito"
  - Confiança: 🟢

- [ ] T-09, Configuração por categoria (`categoryConfig`): rótulo, ícone e `defaultV5` (só `produto` é `true`); rótulos de critério de vitória e cores por nível
  - Origem no legado: `purchasing.tsx:66-92`
  - Critério de pronto: M1 abre com V5 marcado; as demais, desmarcado
  - Confiança: 🟢

- [ ] T-10, Fila: carga ao obter a sessão; três cartões (Pendentes, Tendem a ir para V5, Podem encerrar em V4) sobre a lista sem filtro; busca por ticket, título ou solicitante e filtro M1 a M6 (visíveis só com a fila não vazia); estados vazios
  - Origem no legado: `purchasing.tsx:110-113`, `:274-386`
  - Critério de pronto: "Nenhuma compra aprovada pendente." sem fila; "Nenhum resultado para os filtros atuais." com filtro sem resultado
  - Confiança: 🟢

- [ ] T-11, Cartão do ticket: ticket, título, módulo, solicitante, data da aprovação, categoria, nível, atalho para `/movimentacoes?ticket=`, e o vencedor (nome, valor, critério) ou a contagem e a soma dos itens aprovados
  - Origem no legado: `purchasing.tsx:378-455`
  - Critério de pronto: M1 e M2 com itens aprovados mostram "N item(s) aprovado(s)" e a soma
  - Confiança: 🟢

- [ ] T-12, Diálogo de compra: faixa "Aprovado em V3…", observações do requisitante, resumo de M5, critério de vitória, lista de itens aprovados com total ou de fornecedores cotados com o vencedor destacado
  - Origem no legado: `purchasing.tsx:459-634`
  - Critério de pronto: os dados de fornecedor e valor não são editáveis
  - Confiança: 🟢

- [ ] T-13, Formulário: Número do Pedido (obrigatório), Número da NF, Forma de Pagamento, caixa "Encaminhar para Recebimento (V5)?", motivo (aparece com V5), observações; ao abrir e ao fechar, zerar tudo
  - Origem no legado: `purchasing.tsx:115-135`, `:636-721`
  - Critério de pronto: reabrir o mesmo ticket começa em branco, com V5 pelo padrão da categoria
  - Confiança: 🟢

- [ ] T-14, Validações no cliente, nesta ordem: vencedor (modo vencedor), pedido, motivo de V5; cada uma com mensagem e ação no banner
  - Origem no legado: `purchasing.tsx:186-214`
  - Critério de pronto: "Nenhum fornecedor vencedor definido nesta cotação.", "O campo Número do Pedido é obrigatório.", "Você marcou encaminhar para V5 mas não informou o motivo."
  - Confiança: 🟢

- [ ] T-15, Consolidação: fornecedor = nomes distintos unidos por vírgula e valor = soma dos itens aprovados (modo por itens); ou nome e preço do vencedor; observações com `Motivo V5: <texto>` ao final quando V5
  - Origem no legado: `purchasing.tsx:216-239`
  - Critério de pronto: 2 itens de fornecedores A e B, R$ 100 e R$ 50, gravam "A, B" e 150
  - Confiança: 🟢

- [ ] T-16, Pós-gravação: `toast`, VP Click `V4` e WhatsApp `REQUISITANTE_COMPRADO` sem esperar (falha só `console.warn`), fechar o diálogo, recarregar a fila e invalidar a rota
  - Origem no legado: `purchasing.tsx:241-266`
  - Critério de pronto: a notificação com falha não impede o sucesso; o ticket sai da fila
  - Confiança: 🟢

- [ ] T-17, Tradução de erros (`extractError`): `42501`/"permission"/"policy"; `23505`/"unique"/"duplicate"; `23503`/"foreign key"; outro com o texto; desconhecido
  - Origem no legado: `purchasing.tsx:137-175`
  - Critério de pronto: cada código mostra a mensagem e a ação da RN-18
  - Confiança: 🟢

### Notificações

- [ ] T-18, VP Click `V4`: concluir a tarefa de V3 e, se `requiresReceipt`, criar a tarefa "Receber: <título>" para os almoxarifes com link `/receipt`
  - Origem no legado: `src/features/vpclick/server.ts:355-376`
  - Critério de pronto: sem recebimento, nenhuma tarefa nova
  - Confiança: 🟡 (lido por trecho; unit `vpclick`)

- [ ] T-19, WhatsApp `REQUISITANTE_COMPRADO` ("Sua requisição … foi comprada! 🛒")
  - Origem no legado: `src/features/whatsapp/server.ts` (estágio `REQUISITANTE_COMPRADO`)
  - Critério de pronto: o requisitante recebe a mensagem; os almoxarifes **não** recebem WhatsApp nesta etapa (RN-22)
  - Confiança: 🟡

### Testes

- [ ] T-20, Testes de `getCategory` e `getModuleLabel` (mapeamento e o caso padrão)
  - Origem no legado: não existe (lacuna 14)
  - Critério de pronto: cobre M1 a M6 e um código desconhecido
  - Confiança: 🔴

- [ ] T-21, Testes de `confirmPurchaseClient` com `supabaseBrowser` simulado: destino por `requiresReceipt`, `completed_at`, campos vazios como `null`, auditoria, falha da auditoria sem lançar, `upsert` por `requisition_id`
  - Origem no legado: não existe
  - Critério de pronto: cada ramo da T-07 verificado
  - Confiança: 🔴

- [ ] T-22, Testes da rota `/purchasing` com Testing Library: validações (T-14), consolidação (T-15), tradução de erros (T-17), V5 por categoria, filtros e contagens
  - Origem no legado: não existe
  - Critério de pronto: os cenários Gherkin do `requirements.md` passam
  - Confiança: 🔴

### Correções e melhorias (dependem de decisão)

- [ ] T-23 **(correção)**, Tornar a gravação atômica: uma função SQL (`SECURITY INVOKER`, como `decide_approval_items`) que valide o estado, grave `purchases`, mude a requisição e registre a auditoria numa transação, conferindo as linhas afetadas
  - Origem no legado: risco do `design.md` (três escritas sem transação)
  - Critério de pronto: falha em qualquer passo desfaz os anteriores; `UPDATE` bloqueado por RLS vira erro
  - Confiança: 🔴

- [ ] T-24 **(correção)**, Restringir ou remover as server functions `confirmPurchase` e `listPendingPurchases` (sem chamador, service role, sem sessão), ou exigir sessão e papel
  - Origem no legado: `api.ts:205-334`
  - Critério de pronto: chamada sem papel de `comprador` ou `admin` é recusada
  - Confiança: 🔴

- [ ] T-25 **(correção)**, Gravar o número do pedido com `trim` e tratar a falha da recarga fora do `try` da gravação (compra feita não vira banner de erro)
  - Origem no legado: `purchasing.tsx:199`, `:231`, `:265-269`
  - Critério de pronto: pedido " PC-1 " grava "PC-1"; erro de recarga não mostra erro de compra
  - Confiança: 🟡

- [ ] T-26 **(correção)**, Ler e tratar o erro das consultas de `approval_items` e `requisition_items` na fila
  - Origem no legado: `client.ts:99-116`
  - Critério de pronto: falha de leitura mostra aviso em vez de esconder os itens
  - Confiança: 🟡

- [ ] T-27 **(melhoria)**, Pré-carregar pedido, NF e pagamento já gravados quando a requisição volta a `COMPRA`, e registrar a regravação distinguindo-a da primeira compra
  - Origem no legado: RN-17, lacuna 2
  - Critério de pronto: o diálogo abre com os dados anteriores; a auditoria diferencia compra e recompra
  - Confiança: 🔴

- [ ] T-28 **(melhoria)**, Campos próprios para motivo de V5 e valor da NF; comparar o valor da compra com `approvals.total_value`
  - Origem no legado: lacunas 4, 5 e 13
  - Critério de pronto: motivo estruturado visível no Recebimento; diferença de valor sinalizada
  - Confiança: 🔴

- [ ] T-29 **(melhoria)**, Filtrar `COMPRA` e paginar a fila no servidor (hoje todas as aprovações `approved` entram na consulta e os IDs vão na URL)
  - Origem no legado: `client.ts:40-62`
  - Critério de pronto: a fila não cresce com o histórico de aprovações
  - Confiança: 🟡

## Ordem sugerida

1. Banco: T-01 a T-04.
2. Cliente de dados: T-05 a T-07.
3. Tela: T-08 a T-17.
4. Notificações: T-18 e T-19.
5. Testes: T-20 a T-22.
6. Correções e melhorias, só depois das decisões das lacunas do `requirements.md`: T-23 a T-29.

## Decisões pendentes que bloqueiam tarefas

| Lacuna (`requirements.md`) | Tarefas afetadas |
|----------------------------|------------------|
| 1, 6: número do pedido como texto livre; um só pedido por compra fracionada | T-07, T-15 |
| 2: recompra sobrescreve | T-27 |
| 3: sem transação | T-23 |
| 4, 5: valor aprovado versus pago | T-28 |
| 9, 10: aviso aos almoxarifes e política de V5 | T-09, T-18 |
| 11: server functions sem sessão | T-24 |
| 12: segregação de funções (cotar, aprovar e comprar) | T-03, T-04 |

## Decisões da Revisão (2026-11-29)

> Tarefas decididas na Revisão (`questions.md`). Não reproduzem o legado: tratam riscos confirmados pelo usuário.

- [ ] TR-01 **(correção, P1)** — Verificar token e papel (`comprador`, `admin`) em `listPendingPurchases` e `confirmPurchase`.
  - Origem: decisão do usuário em `questions.md` (P1); ver `requirements.md` desta pasta.
  - Critério de pronto: comportamento novo coberto por teste; sem regressão nos critérios de aceitação existentes.
  - Confiança: 🟢 (decisão do usuário)
- [ ] TR-02 **(correção, P6)** — Guardar histórico de compras por requisição (nova ocorrência a cada repetição) em vez do `upsert` por `requisition_id`; o diálogo reaberto deve mostrar a ocorrência anterior.
  - Origem: decisão do usuário em `questions.md` (P6); ver `requirements.md` desta pasta.
  - Critério de pronto: comportamento novo coberto por teste; sem regressão nos critérios de aceitação existentes.
  - Confiança: 🟢 (decisão do usuário)
