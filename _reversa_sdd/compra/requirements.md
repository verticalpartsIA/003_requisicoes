# compra

> Spec `requirements.md` da unit **V4 — Compra** (registro da compra aprovada: pedido, nota, pagamento e encaminhamento ao Recebimento).
> Fontes lidas: `src/features/purchases/client.ts` (244 linhas, por inteiro), `src/routes/purchasing.tsx` (771 linhas, por inteiro), `src/features/purchases/api.ts` (`:1-60` por tipos e `:205-334` por amostragem), `database/001` (tabela `purchases`), `002` (políticas e `buyer_id`), `007` (coluna `item_id`), e de `whatsapp/server.ts` e `vpclick/server.ts` os trechos de `REQUISITANTE_COMPRADO`, `EXPEDICAO_RECEBIMENTO` e `V4`.
> Legenda: 🟢 confirmado no código · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Visão Geral

V4 é a etapa em que o comprador (ou o `admin`) **executa a compra** de uma requisição aprovada em V3 (status `COMPRA`): informa o número do pedido de compra, a nota fiscal e a forma de pagamento, e decide se a entrega precisa passar pelo **Recebimento (V5)**. O sistema grava um registro em `purchases` e leva a requisição a `RECEBIMENTO` (se exigir conferência) ou direto a `CONCLUÍDO`. 🟢

Os dados de fornecedor e valor **não são digitados**: vêm do que foi aprovado ("Os dados abaixo devem seguir o aprovado sem alterações"). 🟢 A tela não integra com a Omie: o número do pedido é texto livre. 🟢

## Responsabilidades

- Listar as compras aprovadas ainda não executadas (requisição em `COMPRA` com aprovação `approved`), com busca e filtro por módulo. 🟢
- Mostrar o que foi aprovado: fornecedor vencedor e valor, ou os itens aprovados (M1 com 2+ itens e M2), mais o resumo de M5 e as observações do requisitante. 🟢
- Registrar a compra (pedido, nota, pagamento, observações) e consolidar fornecedor e valor. 🟢
- Decidir entre encerrar em V4 ou encaminhar a V5, com motivo. 🟢
- Gravar a auditoria `PURCHASE_CONFIRMED` e avisar VP Click (`V4`) e o requisitante por WhatsApp. 🟢
- Restringir o acesso a `admin` e `comprador`. 🟢

## Regras de Negócio

### Fila

- **RN-01** — A fila traz as aprovações `decision = approved` (da mais antiga decisão para a mais nova) cuja requisição está em `COMPRA`; as demais são descartadas em silêncio. 🟢 (`client.ts:42-62`)
- **RN-02** — Itens aprovados por item (`approval_items` com `decision = approved`) só são lidos para M1 e M2; se houver ao menos um, a compra segue o modo "por itens"; senão, o modo do **fornecedor vencedor**. 🟢 (`client.ts:90-130`)
- **RN-03** — A categoria da compra vem do módulo: M1 `produto`, M2 `viagem`, M3 `servico`, M4 `manutencao`, M5 `frete`, qualquer outro `locacao`. 🟢 (`client.ts:5-18`)
- **RN-04** — O rótulo do módulo é "M1 — Produtos", "M2 — Viagens", "M3 — Serviços", "M4 — Manutenção", "M5 — Frete"; qualquer outro código vira "M6 — Locação". 🟢 (`client.ts:20-35`)
- **RN-05** — Cada card mostra ticket, título, módulo, requisitante, data da aprovação (ou "Aprovado recentemente"), categoria, nível, e o vencedor (nome, valor e critério) ou a contagem e a soma dos itens aprovados. 🟢 (`purchasing.tsx:378-455`)
- **RN-06** — Há três cartões de contagem: "Pendentes", "Tendem a ir para V5" (categoria com recebimento por padrão) e "Podem encerrar em V4". Busca por ticket, título ou solicitante e filtro por módulo (M1 a M6) só aparecem com a fila não vazia. 🟢 (`purchasing.tsx:303-366`)
- **RN-07** — O campo "aprovado por" é o texto fixo **"Aprovador"** (o nome real não é lido) e `purchaseId` é sempre `null`. 🟢 (`client.ts:170-176`)

### Registro da compra

- **RN-08** — Só a categoria **Bens Materiais** (M1) vem com "Encaminhar para Recebimento (V5)?" marcado; as demais vêm desmarcadas. O usuário pode inverter. 🟢 (`purchasing.tsx:66-74`, `:117`)
- **RN-09** — **Número do Pedido** é obrigatório; **Número da NF** e **Forma de Pagamento** são opcionais; todos são texto livre, sem formato, sem unicidade e sem `maxLength`. 🟢 (`purchasing.tsx:199-205`, `:636-661`)
- **RN-10** — Marcar V5 exige o **motivo do encaminhamento**; o motivo é gravado dentro das observações como `Motivo V5: <texto>`, depois das observações digitadas. 🟢 (`purchasing.tsx:207-214`, `:234-237`)
- **RN-11** — No modo do vencedor, sem fornecedor marcado como vencedor a compra é recusada: "Nenhum fornecedor vencedor definido nesta cotação." 🟢 (`purchasing.tsx:187-197`)
- **RN-12** — Fornecedor e valor da compra: no modo do vencedor, o nome e o preço do vencedor; no modo por itens, os **nomes distintos** dos itens aprovados unidos por vírgula e a **soma** dos preços aprovados. Nada é editável nesta etapa. 🟢 (`purchasing.tsx:216-222`)
- **RN-13** — Gravar a compra é um `upsert` em `purchases` por `requisition_id` com: aprovação, fornecedor, valor, pedido, nota, pagamento, observações, `requires_receipt`, `purchased_at = agora`. O `buyer_id` não é enviado e vem de `auth.uid()` como padrão da coluna. Uma requisição só tem **uma** linha de compra (`UNIQUE requisition_id`). 🟢 (`client.ts:164-186`, `002:38-39`)
- **RN-14** — Depois: a requisição vai a `RECEBIMENTO` (com `completed_at` nulo) se `requires_receipt`, ou a `CONCLUÍDO` com `completed_at = agora`. 🟢 (`client.ts:188-200`)
- **RN-15** — Grava `PURCHASE_CONFIRMED` (`old_status` lido, `new_status` o novo) com fornecedor, valor, pedido, nota, pagamento, observações e `requires_receipt`. A falha da auditoria só gera `console.warn`; as demais falhas lançam. 🟢 (`client.ts:202-220`)
- **RN-16** — São **três escritas separadas**: `purchases`, `requisitions`, `audit_logs`, sem transação e sem conferir quantas linhas mudaram. 🟢 (`client.ts:164-220`)
- **RN-17** — **Repetir a compra** sobrescreve: o `upsert` por `requisition_id` troca todos os campos do registro anterior (pedido, nota, pagamento, observações, `purchased_at`). Isso acontece quando a requisição volta a `COMPRA` (devolução do Recebimento ou reabertura por correção de preço), porque o diálogo abre vazio e não pré-carrega os dados anteriores. 🟡 (`client.ts:164-186`, `purchasing.tsx:115-124`; os caminhos de volta vêm das units `recebimento` e `cotacao`)
- **RN-18** — Erros ao gravar viram um banner com **mensagem e ação**: permissão (`42501`, "permission" ou "policy") → "Sem permissão para registrar esta compra."; duplicidade (`23505`, "unique" ou "duplicate") → "Já existe um registro de compra para esta requisição."; chave estrangeira (`23503` ou "foreign key") → "Referência inválida: aprovação ou requisição não encontrada."; qualquer outro mostra o texto do erro. 🟢 (`purchasing.tsx:137-175`)
- **RN-19** — Como o `upsert` não conflita com a chave única, o erro de duplicidade **não deveria ocorrer** pelo fluxo normal; a mensagem de "já finalizada" existe por precaução. 🟡 (`client.ts:164-186`)

### Notificações

- **RN-20** — Depois da compra: VP Click `V4` (com `requiresReceipt`) e WhatsApp `REQUISITANTE_COMPRADO` ("Sua requisição … foi comprada! 🛒"); falha só gera `console.warn`. 🟢 (`purchasing.tsx:241-263`)
- **RN-21** — No VP Click, `V4` conclui a tarefa de V3 e, **se há recebimento**, cria uma tarefa "Receber: <título>" para os almoxarifes, com o link `/receipt`. 🟢 (`vpclick/server.ts:355-376`)
- **RN-22** — **Não há aviso por WhatsApp** aos almoxarifes ou à expedição quando a requisição entra em `RECEBIMENTO`: o `EXPEDICAO_RECEBIMENTO` só é disparado depois, a partir da tela de Recebimento. 🟢 (busca: único chamador em `receipt.tsx:187`)

### Acesso

- **RN-23** — A rota `/purchasing` só abre para `admin` e `comprador` (`AccessGuard`); o banco permite `admin` e `comprador` gravar `purchases` (`purchases_manage_comprador`), e `admin` e `comprador` atualizar a requisição em `ABERTO`, `COTAÇÃO`, `COMPRA` ou `RECEBIMENTO`. 🟢 (`purchasing.tsx:289`, `002:329-335`, `002:230-240`)
- **RN-24** — Qualquer perfil que possa ver a requisição lê a compra (`purchases_select_authorized` por `can_view_requisition`). 🟢 (`002:323-327`)

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Listar compras aprovadas pendentes com busca e filtro | Must | RN-01 a RN-07 |
| RF-02 | Mostrar fornecedor, valor, critério ou itens aprovados | Must | RN-02, RN-05, RN-12 |
| RF-03 | Registrar pedido, nota, pagamento e observações | Must | RN-09, RN-13 |
| RF-04 | Encaminhar a V5 (com motivo) ou encerrar em V4 | Must | RN-08, RN-10, RN-14 |
| RF-05 | Gravar `PURCHASE_CONFIRMED` | Must | RN-15 |
| RF-06 | Avisar VP Click e o requisitante | Should | RN-20 a RN-22 |
| RF-07 | Mostrar erro acionável | Should | RN-18 |
| RF-08 | Restringir o acesso a `admin` e `comprador` | Must | RN-23 |
| RF-09 | Mostrar o resumo de M5 e as observações do requisitante | Should | `purchasing.tsx:489-513` |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Segurança | Acesso à tela por papel (`admin`, `comprador`) e escrita em `purchases` restrita aos mesmos papéis no banco | `purchasing.tsx:289`, `002:329-335` | 🟢 |
| Segurança | **`confirmPurchase` e `listPendingPurchases` (server functions, service role) não verificam sessão nem papel**; a rota importa só o tipo de `api.ts` e usa as versões `*Client` | `api.ts:205-334`, `purchasing.tsx:47` | 🟢 |
| Integridade | Registro único por requisição (`UNIQUE requisition_id`), gravado por `upsert` | `001:139`, `client.ts:164-186` | 🟢 |
| Integridade | **Três escritas sem transação**: falha entre `purchases` e `requisitions` deixa a compra gravada com a requisição ainda em `COMPRA` (a compra reaparece na fila e a repetição sobrescreve) | `client.ts:164-220` | 🟢 |
| Integridade | Valor de `purchases.supplier_price` é o **aprovado**, não conferido contra `approvals.total_value` | `purchasing.tsx:216-222` | 🟢 |
| Integridade | Um `UPDATE` na requisição bloqueado por RLS afeta zero linhas sem erro e a tela mostra sucesso | `client.ts:188-200` | 🟡 |
| Auditoria | `buyer_id` por padrão da coluna (`auth.uid()`); ator da auditoria por trigger | `002:38-39`, trigger `set_audit_actor` | 🟢 |
| Resiliência | Notificações fire-and-forget; auditoria só com aviso | `purchasing.tsx:246-263`, `client.ts:219` | 🟢 |
| Desempenho | A fila faz 4 a 6 consultas em cascata, sem paginação; recarregada após cada compra | `client.ts:36-165` | 🟢 |
| Usabilidade | Erro com mensagem e próxima ação; o V5 já vem marcado para bens materiais | `purchasing.tsx:137-175`, `:66-74` | 🟢 |

> Inferido a partir do código. Validar com compras, financeiro e almoxarifado.

## Critérios de Aceitação

```gherkin
Cenário: Listar compras pendentes
  Dado uma requisição em "COMPRA" com aprovação concedida
  Quando o comprador abre "/purchasing"
  Então vê o ticket com o fornecedor vencedor, o valor e o critério

Cenário: Compra por itens
  Dado um M1 com 3 itens, 2 aprovados e 1 reprovado
  Quando o comprador abre o ticket
  Então vê só os 2 itens aprovados e o total aprovado

Cenário: Número do pedido em branco
  Dado o número do pedido em branco
  Quando o comprador clica em "Finalizar Compra"
  Então vê "O campo Número do Pedido é obrigatório."

Cenário: Sem vencedor
  Dado uma cotação sem fornecedor vencedor
  Quando o comprador tenta finalizar
  Então vê "Nenhum fornecedor vencedor definido nesta cotação."

Cenário: Encerrar em V4
  Dado um M3 de serviço, número do pedido "PC-2026-0012" e V5 desmarcado
  Quando o comprador finaliza
  Então a compra é gravada, a requisição vai a "CONCLUÍDO" com data de conclusão
  E é gravado "PURCHASE_CONFIRMED"
  E o requisitante recebe "foi comprada"

Cenário: Encaminhar ao Recebimento
  Dado um M1 de produto (V5 marcado) e o motivo "Entrada em estoque"
  Quando o comprador finaliza
  Então a requisição vai a "RECEBIMENTO" sem data de conclusão
  E as observações trazem "Motivo V5: Entrada em estoque"
  E o almoxarife recebe uma tarefa no VP Click

Cenário: V5 sem motivo
  Dado V5 marcado e o motivo em branco
  Quando o comprador finaliza
  Então vê "Você marcou encaminhar para V5 mas não informou o motivo."

Cenário: Sem permissão
  Dado um usuário sem o papel de comprador
  Quando tenta registrar a compra
  Então vê "Sem permissão para registrar esta compra."

Cenário: Compra repetida
  Dado uma requisição que voltou a "COMPRA" depois de uma devolução do Recebimento
  Quando o comprador finaliza de novo
  Então o registro anterior de compra é sobrescrito

Cenário: Acesso restrito
  Dado um usuário sem os papéis "admin" ou "comprador"
  Quando abre "/purchasing"
  Então vê "Acesso restrito"
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Registrar a compra e mover a requisição | Must | Etapa V4 do fluxo |
| Número do pedido obrigatório | Must | Única validação de negócio |
| Decidir V5 ou encerrar | Must | Define o destino da requisição |
| Auditoria `PURCHASE_CONFIRMED` | Must | Rastro do ciclo |
| Fila com busca e filtro | Should | Operação diária |
| Notificações | Should | Não bloqueiam |
| Banner de erro com ação | Should | Reduz suporte |
| Server functions de `api.ts` | Won't | Sem chamador |

> Prioridade inferida por posição no fluxo e por regras explícitas no código. 🟡

## Lacunas (🔴) para validação humana

1. **Número do pedido como texto livre:** quem o obtém e onde? A tela não conversa com a Omie; o valor não tem formato nem unicidade. O pedido Omie (`criarRequisicaoCompraOmie`, unit `estoque-omie`) deveria preencher este campo?
2. **Compra repetida sobrescreve (RN-17):** devolução do Recebimento ou correção de preço faz a compra voltar; o registro anterior (pedido, nota, pagamento) é perdido sem histórico, e o diálogo abre vazio. A correção de preço diz que "PO e nota já preenchidos permanecem" (`cotacao` RN-44), mas a tela não os mostra nem os preserva ao regravar.
3. **Sem transação (RN-16):** falha entre as escritas deixa a compra gravada com a requisição em `COMPRA`.
4. **Valor da compra não conferido:** `supplier_price` é a soma dos itens aprovados ou o preço do vencedor; não é comparado com `approvals.total_value` (que não é recalculado depois de reprovar itens; `aprovacao` RN-17).
5. **Valor pago diferente do aprovado:** a nota fiscal e o pagamento são só texto; não há valor da NF nem comparação com o aprovado (frete, desconto, impostos).
6. **Fornecedor único gravado:** em compra fracionada, `supplier_name` guarda nomes unidos por vírgula e não há uma compra (pedido e nota) por fornecedor; o comprador emite vários pedidos e só um número cabe.
7. **"Aprovado por" fixo (RN-07):** o nome do aprovador não é lido, embora `approvals.approver_id` exista.
8. **`purchases.item_id`:** coluna criada na migração `007`; nada a preenche (compra por item não existe).
9. **Aviso aos almoxarifes (RN-22):** só há tarefa no VP Click; a pessoa que recebe o material só é avisada por WhatsApp depois. Intencional?
10. **Escolha de V5:** só M1 vem marcado; a regra é do comprador. Há política (por valor, por categoria, por fornecedor) para exigir recebimento?
11. **Server functions sem sessão:** `confirmPurchase` e `listPendingPurchases` escrevem e leem com service role sem checar papel; a rota não as chama.
12. **Papéis:** o `cotador` e o `aprovador` não acessam a tela; o `admin` pode comprar o que ele mesmo aprovou ou cotou (sem segregação).
13. **Observações:** o motivo de V5 é concatenado nas observações em texto; não há campo próprio, e o Recebimento não o mostra estruturado.
14. **Testes:** não há teste de `purchases` nem de `/purchasing` (citações em `template.test.ts`, `analytics.test.tsx`, `workflows.test.tsx` são de outras unidades).
15. **Cobertura:** li `api.ts` só por amostragem; não li a tela de Recebimento (unit `recebimento`) nem como ela trata `requires_receipt` e a devolução à Compra.

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `src/features/purchases/client.ts` | `listPendingPurchasesClient`, `confirmPurchaseClient`, `getCategory`, `getModuleLabel` | 🟢 |
| `src/features/purchases/api.ts` | `listPendingPurchases`, `confirmPurchase`, tipos `PurchaseItem`, `PurchaseTravelItem` | 🟡 (amostragem) |
| `src/routes/purchasing.tsx` | `PurchasingPage`, `handleFinalize`, `openDetail`, `extractError`, `categoryConfig` | 🟢 |
| `database/001_initial_schema.sql`, `002`, `007` | tabela `purchases`, políticas, `buyer_id` padrão, `item_id` | 🟢 |
| `src/features/whatsapp/server.ts` | `REQUISITANTE_COMPRADO`, `EXPEDICAO_RECEBIMENTO` | 🟡 |
| `src/features/vpclick/server.ts` | estágio `V4` | 🟡 |

## Decisões da Revisão (2026-11-29)

> Respostas do usuário à Revisão (`questions.md`). Registradas aqui; o código não foi alterado.

- **P1 — Corrigir.** `listPendingPurchases` e `confirmPurchase` devem verificar token e papel (`comprador`/`admin`).
- **P6 — Corrigir.** Cada compra deve ser guardada como ocorrência (histórico), em vez de sobrescrever o registro anterior ao repetir a compra.
- **P5 — Intencional.** Compra em três gravações sem transação foi aceita (risco aceito).
