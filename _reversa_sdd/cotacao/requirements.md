# cotacao

> Spec `requirements.md` da unit **V2 — Cotação** (fornecedores, propostas, vencedor, cotação por item, correção de preço).
> Fontes lidas: `src/features/quotations/client.ts` (1115 linhas, por inteiro), `src/features/quotations/api.ts` (535 linhas, por inteiro), `src/routes/quoting.tsx` (`:1-1763`, por inteiro), `src/lib/approval.ts` e `src/lib/number.ts` (`parseBRLNumber`), `database/001`, `002`, `025`, `033`, `035` (trechos).
> Legenda: 🟢 confirmado no código · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Visão Geral

V2 é a etapa em que o comprador ou o cotador transforma uma requisição `ABERTO` em uma **escolha de fornecedor e preço**, e a entrega à Aprovação (V3). Há **três modos de cotar**, escolhidos pelo módulo e pelos itens: 🟢 (`quoting.tsx:269-349`)

1. **Padrão (um fornecedor vencedor para a requisição inteira):** M1 de um item, M3, M4, M5 e M6. Três fases: Fornecedores → Propostas → Vencedor. Até 3 fornecedores.
2. **Viagem (M2):** um fornecedor por item (passagem, hospedagem, locação de carro), **sem comparação**, tudo em uma tela.
3. **Fracionada (M1 com 2 ou mais itens):** até 3 fornecedores cotam os mesmos itens; o vencedor é escolhido **item a item**; a compra pode se dividir entre fornecedores.

Além da cotação, a unit permite **devolver a requisição ao solicitante** por falta de informação e **corrigir o preço** de uma cotação já aprovada que está em Compra, o que reabre a aprovação. 🟢 A rota `/quoting` é restrita aos papéis `admin`, `comprador` e `cotador`. 🟢 (`quoting.tsx:789`)

## Responsabilidades

- Listar a fila de requisições `ABERTO` e `COTAÇÃO` com status da cotação, filtros por busca, módulo e urgência e contadores por status. 🟢
- Cadastrar fornecedores (até 3), registrar propostas (preço, prazo, observações), escolher o vencedor e o critério. 🟢
- Cotar por item em M2 e em M1 com 2 ou mais itens, sincronizando `requisition_items` com o `module_data`. 🟢
- Ao finalizar, criar ou atualizar a aprovação com o valor e o **nível de alçada**, mover a requisição para `APROVAÇÃO` e gravar a auditoria. 🟢
- Devolver a requisição ao solicitante com motivo (`REJEITADO`, marcador `QUOTATION_RETURNED_FOR_INFO`). 🟢
- Corrigir o preço vencedor depois da aprovação (requisição em `COMPRA`), recalcular total e nível e reabrir a aprovação. 🟢
- Avisar VP Click (`V2`) e WhatsApp (`APROVACAO_PENDENTE`, `REQUISITANTE_DEVOLVIDO_INFO`) sem bloquear. 🟢
- Mostrar ao cotador as observações do solicitante e, em M5, o resumo de serviços e equipamentos. 🟢

## Regras de Negócio

### Fila

- **RN-01** — A fila traz as requisições com status `ABERTO` ou `COTAÇÃO`, da mais antiga para a mais nova. 🟢 (`client.ts:27-32`)
- **RN-02** — O status mostrado vem da cotação (`quotations.status`) e, se não houver, da requisição: `ABERTO` vira `pending`, `COTAÇÃO` vira `quoting`, qualquer outro vira `completed`. 🟢 (`client.ts:17-25`)
- **RN-03** — Estados da cotação: `pending` ("Pendente"), `quoting` ("Em Cotação"), `awaiting_proposals` ("Aguardando Propostas"), `selecting_winner` ("Seleção de Vencedor"), `completed` ("Concluída"). O fluxo padrão usa só `awaiting_proposals`, `selecting_winner` e `completed`; `quoting` só aparece por derivação da requisição. 🟢 (`quoting.tsx:113-119`, `client.ts:359-431`)
- **RN-04** — Os quatro cartões de contagem mostram `pending`, `awaiting_proposals`, `selecting_winner` e `completed`; os itens `quoting` **não entram em nenhum cartão**. 🟢 (`quoting.tsx:771-776`)
- **RN-05** — Filtros: busca por ticket ou título, módulo (M1 a M6) e urgência. **M7 não passa por aqui.** 🟢 (`quoting.tsx:778-786`, `:817-826`)
- **RN-06** — Cada cartão da fila tem "Cotar" (status `pending`) ou "Continuar", o botão "Devolver" e um atalho para o histórico do ticket em Movimentações. 🟢 (`quoting.tsx:859-901`)
- **RN-07** — O modo de cotação é decidido ao abrir: M2 abre a tela de viagem; qualquer requisição com itens (`travelItems` não vazio) abre a fracionada; o resto abre a tela padrão. 🟢 (`quoting.tsx:269-349`)
- **RN-08** — **Ler a fila também grava:** ao listar, M2 ganha os itens que faltam (`voo`; `hotel` se `needs_hotel`; `carro` se `needs_local_car`), e M1 com 2 ou mais itens em `module_data.items` tem os `requisition_items` espelhados (insere os que faltam e **apaga os pendentes** que saíram da lista; itens já cotados ou aprovados nunca são apagados). 🟢 (`client.ts:93-170`)
- **RN-09** — A chave de casamento do item M1 é `código::descrição` (ou `#posição::descrição` sem código); itens com mesmo código e descrição se confundem. 🟡 (`client.ts:120-135`)
- **RN-10** — M1 só é "fracionado" com **2 ou mais** itens; com 1 item segue o modo padrão. 🟢 (`client.ts:74-80`)

### Modo padrão

- **RN-11** — Fase 1: de 1 a **3 fornecedores**, cada um com nome obrigatório. O botão "Enviar para Cotação" só habilita se todos os nomes estiverem preenchidos. 🟢 (`quoting.tsx:351-369`, `:1013-1065`; `api.ts:118`)
- **RN-12** — Ao avançar, a cotação é criada ou reaproveitada com status `awaiting_proposals`, os fornecedores são sincronizados, a requisição vai a `COTAÇÃO` e grava `QUOTATION_STARTED` (`old_status` fixo `ABERTO`, `details.suppliers_count`). O evento se repete **a cada vez** que o usuário avança da fase 1, mesmo voltando e avançando de novo. 🟢 (`client.ts:355-405`)
- **RN-13** — **Sincronizar fornecedores** apaga os que não vieram, grava os demais (`upsert`) e zera `is_winner` de todos. 🟢 (`client.ts:305-353`)
- **RN-14** — Se a gravação dos fornecedores falhar, a cotação volta a `pending` (compensação) e o erro sobe. 🟢 (`client.ts:360-367`)
- **RN-15** — Fase 2: para cada fornecedor, "Proposta recebida" libera preço, prazo (data) e observações. "Selecionar Vencedor" só habilita quando **todos** os fornecedores têm "proposta recebida" marcada e preço **não vazio**. 🟢 (`quoting.tsx:370-372`, `:1067-1139`)
- **RN-16** — O preço é texto lido por `parseBRLNumber` (aceita "1.234,56", "1234.56", `R$`); texto que não vira número vira `null`. A fase 2 não exige preço **maior que zero**, nem prazo, e aceita texto inválido (como "abc") que só falha ao finalizar. 🟢 (`quoting.tsx:370`, `client.ts:329`, `number.ts:15-34`) 🟡 o efeito do texto inválido na gravação não foi executado
- **RN-17** — Ao avançar, as propostas são gravadas e a cotação passa a `selecting_winner`. Com **um** fornecedor só, ele já vem selecionado. 🟢 (`client.ts:407-431`, `quoting.tsx:464-498`)
- **RN-18** — Fase 3: critério de vitória à escolha, **Menor Preço**, **Melhor Prazo** ou **Preço + Prazo**; o comprador escolhe o vencedor clicando. O critério é **apenas registrado** (`quotations.win_criteria`); **nada o aplica** à escolha no modo padrão. 🟢 (`quoting.tsx:136-140`, `:1141-1226`)
- **RN-19** — Finalizar abre uma confirmação "Confirmar e Enviar ao V3" com fornecedor, valor, prazo e critério. 🟢 (`quoting.tsx:1230-1273`)
- **RN-20** — `finalizeQuotationClient`: exige vencedor com preço (**não nulo**; zero é aceito); calcula a alçada pelo **preço do vencedor** e pelos limites configurados no Admin; zera os vencedores e marca um; grava `winner_supplier_id`, `win_criteria`, `status = completed`, `completed_at`; move a requisição a `APROVAÇÃO`; cria ou **atualiza a aprovação** (`onConflict requisition_id`) com `decision = pending`; grava `WINNER_SELECTED` e `APPROVAL_REQUESTED`. 🟢 (`client.ts:464-567`)
- **RN-21** — A alçada vem de `getApprovalLevelForValue`: até `tier1_max` é nível 1, até `tier2_max` é nível 2, acima é nível 3; padrões **1.500 e 3.500**, configuráveis em `settings`. 🟢 (`approval.ts:3`, `:39-40`)
- **RN-22** — O valor da aprovação no modo padrão é o **preço do vencedor** (um fornecedor para a requisição inteira). 🟢 (`client.ts:481-482`, `:531`)
- **RN-23** — Falha ao gravar `WINNER_SELECTED` ou `APPROVAL_REQUESTED` só gera `console.warn`; falhas anteriores lançam erro. 🟢 (`client.ts:552`, `:565`)
- **RN-24** — O botão "Voltar" nas fases 2 e 3 só muda a tela; nada é desfeito no banco. 🟢 (`quoting.tsx:1127`, `:1214`)

### Modo viagem (M2)

- **RN-25** — Um fornecedor por item (`voo`, `hotel`, `carro`), obrigatório fornecedor e valor maior que zero em **todos** os itens, antes de finalizar: "Informe o fornecedor para: …" e "Informe o valor para: …". 🟢 (`quoting.tsx:556-576`)
- **RN-26** — `saveM2QuoteClient` grava um `quotation_suppliers` por item **já como vencedor** (`is_winner = true`, `proposal_received = true`), soma os preços como total, calcula a alçada pelo **total**, cria ou atualiza a aprovação, cria um `approval_items` por item (`decision = pending`), marca os itens `quoted`, move a requisição a `APROVAÇÃO` e grava `M2_QUOTE_COMPLETED`. 🟢 (`client.ts:580-582`, `:833-962`)
- **RN-27** — A cotação de M2 nasce direto `completed`, sem `winner_supplier_id` nem `win_criteria`. 🟢 (`client.ts:839`)
- **RN-28** — O preço de M2 é o **total da linha**, não o unitário; ao reabrir, o valor aparece como está. 🟢 (`quoting.tsx:269-289`)
- **RN-29** — Falha ao marcar os itens `quoted` só gera `console.warn`: a requisição vai a `APROVAÇÃO` com itens ainda `pending`. 🟢 (`client.ts:927-928`)

### Modo fracionado (M1 com 2+ itens)

- **RN-30** — Fase 1: até 3 nomes de fornecedor (o primeiro obrigatório); **nomes repetidos** (ignorando maiúsculas e espaços) bloqueiam o avanço. 🟢 (`quoting.tsx:624-632`, `:1322-1360`)
- **RN-31** — Fase 2: por item, o comprador digita o **valor unitário** e o prazo de cada fornecedor; deixar em branco quem não cotou. Só avança se **cada item** tiver pelo menos uma proposta com valor maior que zero. 🟢 (`quoting.tsx:649-655`, `:1362-1433`)
- **RN-32** — Fase 3: vencedor **por item**; "Selecionar automaticamente" pré-seleciona pelo critério (menor valor; menor prazo; preço + prazo/1e13), mas o comprador pode trocar. O vencedor precisa apontar para uma proposta válida (fornecedor com nome e valor maior que zero). 🟢 (`quoting.tsx:661-704`)
- **RN-33** — O critério escolhido na fracionada serve **só para a pré-seleção**: `saveM1ItemBidsClient` não o recebe nem o grava, e `quotations.win_criteria` fica vazio. 🟢 (`quoting.tsx:706-741`, `client.ts:984`)
- **RN-34** — Ao gravar, o preço de cada proposta é **valor unitário × quantidade do item** (`quantity` ou 1); ao reabrir, divide-se de volta (`preço / quantidade`). 🟢 (`quoting.tsx:311-321`, `:733`) 🟡 arredondamento de ponto flutuante na ida e volta não verificado
- **RN-35** — `saveM1ItemBidsClient`: apaga propostas ausentes, grava todas (vencedoras ou não), exige ao menos um vencedor, soma só os **vencedores** como total, calcula a alçada pelo total, cria ou atualiza a aprovação, cria `approval_items` **só dos vencedores**, marca esses itens `quoted`, move a requisição a `APROVAÇÃO` e grava `M1_ITEMS_QUOTE_COMPLETED` com todas as propostas. 🟢 (`client.ts:984-1114`)
- **RN-36** — A aprovação é **uma só**, com alçada pelo total; o aprovador pode cortar itens (unit `aprovacao`). 🟢 (comentário `client.ts:977-983`)
- **RN-37** — `quotation_suppliers` guarda **uma linha por proposta e item**; a unicidade `(quotation_id, item_id)` foi removida (migração 029) e a regra de "uma por item" em M2 é garantida só pela consulta do código. 🟢 (`client.ts:841-856`, `database/029`)
- **RN-38** — Reabrir uma cotação fracionada reconstrói os fornecedores a partir das propostas já gravadas, **na ordem de aparição e no máximo 3**; propostas de um quarto nome (inalcançável pela tela) seriam ignoradas. 🟡 (`quoting.tsx:297-307`)

### Devolução e correção

- **RN-39** — **Devolver ao solicitante:** o motivo é obrigatório. Grava `QUOTATION_RETURNED_FOR_INFO` **antes** de mudar o status e propaga o erro; só depois põe a requisição em `REJEITADO`. O marcador permite que o reenvio restaure `ABERTO` (unit M1, RN-17) e que Movimentações mostre o motivo. 🟢 (`client.ts:441-462`, `quoting.tsx:403-430`)
- **RN-40** — Devolver notifica o solicitante por WhatsApp (`REQUISITANTE_DEVOLVIDO_INFO` com o motivo); a falha só gera `console.warn`. 🟢 (`quoting.tsx:411-419`)
- **RN-41** — **Corrigir preço** só vale para requisição em `COMPRA` com aprovação `approved`; exige motivo, ao menos uma correção, e todos os preços corrigidos finitos e maiores que zero. "Nenhum preço foi alterado" se nada mudou. 🟢 (`client.ts:691-745`)
- **RN-42** — A lista de "Cotações Aprovadas — Corrigir Preço" mostra requisições em `COMPRA` com `approvals.decision = approved`, com os vencedores atuais. 🟢 (`client.ts:611-683`, `quoting.tsx:911-957`)
- **RN-43** — A correção recalcula o total **somando todos os vencedores** (os corrigidos e os que não mudaram) e a alçada, atualiza `quotation_suppliers.price`, e, quando há itens, `approval_items` (preço novo, `decision = pending`, `decided_at = null`) e `requisition_items` (`quoted`); depois zera a aprovação (`decision = pending`, `decided_at` e `approver_id` nulos, novo total e nível) e devolve a requisição a `APROVAÇÃO`. 🟢 (`client.ts:747-798`)
- **RN-44** — A correção grava `QUOTATION_PRICE_CORRECTED` (motivo, mudanças, totais e níveis antes e depois) e `APPROVAL_REQUESTED` (`reopened: true`); falha em qualquer um só gera `console.warn`. **Não mexe** em `purchases`: PO e nota já preenchidos permanecem. 🟢 (`client.ts:690`, `:800-827`)
- **RN-45** — A correção avisa o aprovador por WhatsApp (`APROVACAO_PENDENTE` com o novo total); só isso, sem VP Click. 🟢 (`quoting.tsx:243-251`)
- **RN-46** — Ao corrigir, o campo de preço aceita vírgula (o ponto do valor original vira vírgula na tela); preço em branco ou inválido volta ao valor atual. 🟢 (`quoting.tsx:210-218`, `:231-234`)

### Notificações

- **RN-47** — Ao finalizar (padrão, viagem ou fracionada), o app notifica o VP Click (`V2`) e o WhatsApp (`APROVACAO_PENDENTE` com o valor total), ambos com `.catch(console.warn)`. No modo padrão o valor vem do **texto** do preço do vencedor; em falha de leitura vai `0`. 🟢 (`quoting.tsx:520-537`, `:589-607`, `:741-760`)
- **RN-48** — `requesterName` é enviado vazio (`""`) em todas as notificações de V2. 🟢

### Exibição ao cotador

- **RN-49** — O cotador vê o título, as "Observações do Requisitante" (`justification`) e, em **M5**, o resumo de serviços e equipamentos (`getM5SummaryItems`). **M3, M4 e M6 não têm resumo**: o cotador de M6 não vê categorias, período nem ART (confirma M6 RN-36). 🟢 (`quoting.tsx:970-996`)
- **RN-50** — Na cotação fracionada, cada item mostra código, descrição e quantidade; na viagem, os rótulos "Passagem Aérea", "Hospedagem" e "Locação de Carro". Os dados de `module_data` de M2 (datas, origem, destino) **não aparecem** nesta tela. 🟡 (`quoting.tsx:142-146`, `:1368-1383`, `:1553-1624`)

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Listar a fila `ABERTO` e `COTAÇÃO` com filtros e contadores | Must | RN-01 a RN-06 |
| RF-02 | Cotar no modo padrão (fornecedores, propostas, vencedor) | Must | RN-11 a RN-24 |
| RF-03 | Cotar viagem (M2) por item | Must | RN-25 a RN-29 |
| RF-04 | Cotar M1 fracionado por item | Must | RN-30 a RN-38 |
| RF-05 | Calcular a alçada pelo valor e criar a aprovação pendente | Must | RN-20 a RN-22, RN-26, RN-35 |
| RF-06 | Mover a requisição a `APROVAÇÃO` e registrar a auditoria | Must | `WINNER_SELECTED`, `APPROVAL_REQUESTED`, `M2_QUOTE_COMPLETED`, `M1_ITEMS_QUOTE_COMPLETED` |
| RF-07 | Devolver ao solicitante com motivo | Must | RN-39 e RN-40 |
| RF-08 | Corrigir o preço depois da aprovação e reabrir | Should | RN-41 a RN-46 |
| RF-09 | Notificar VP Click e WhatsApp | Should | RN-47 |
| RF-10 | Mostrar o resumo de M5 e as observações do solicitante | Should | RN-49 |
| RF-11 | Sincronizar `requisition_items` com o `module_data` | Must | RN-08 |
| RF-12 | Restringir o acesso a `admin`, `comprador` e `cotador` | Must | `AccessGuard` e políticas do banco |
| RF-13 | Aplicar o critério de vitória à escolha | Won't | RN-18 e RN-33: só registrado ou só pré-seleção |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Segurança | Acesso à tela por papel (`admin`, `comprador`, `cotador`) | `quoting.tsx:789` | 🟢 |
| Segurança | O banco restringe escrita em `quotations` e `quotation_suppliers` a `admin`, `comprador` e `cotador`; criar `approvals` a esses mesmos papéis; atualizar `requisitions` em `ABERTO`/`COTAÇÃO` ao cotador, e em `ABERTO`/`COTAÇÃO`/`COMPRA`/`RECEBIMENTO` a `admin` e `comprador` | `database/033` e `002:230-240` | 🟢 |
| Segurança | A reabertura da aprovação só vale para `admin` e `comprador`: `approvals_reopen_comprador` e um trigger que impede outras mudanças numa aprovação decidida | `database/025` | 🟢 |
| Segurança | **O cotador vê a lista de "Corrigir preço" e pode abrir o diálogo, mas as políticas não o deixam reabrir a aprovação nem alterar a requisição em `COMPRA`**; o `UPDATE` bloqueado por RLS não dá erro e a correção pode ficar pela metade | `quoting.tsx:789`, `client.ts:751-798`, `database/025` e `033` | 🟡 (inferido pelas políticas; não executado) |
| Segurança | **`finalizeQuotation`, `saveQuotationSuppliers` e `saveQuotationProposals` (server functions, service role) não verificam sessão nem papel**; a rota as importa mas **não as chama**; o app usa as versões `*Client` sob RLS | `api.ts:342-535`, `quoting.tsx:46-53` | 🟢 |
| Integridade | Toda finalização é uma **sequência de escritas sem transação** (fornecedores, cotação, requisição, aprovação, itens, auditoria); falha no meio deixa o estado parcial (por exemplo, requisição em `APROVAÇÃO` sem aprovação) | `client.ts:464-567`, `:833-962`, `:984-1114` | 🟢 |
| Integridade | `approvals.requisition_id` é `UNIQUE`; todo caminho usa `upsert onConflict requisition_id` | `client.ts:520-535`, `database/001:123-125` | 🟢 |
| Integridade | `INSERT` e `SELECT` da cotação separados (não depender da policy de SELECT durante o `INSERT`); sem transação | `client.ts:284-302` | 🟢 |
| Integridade | `upsert` em lote sempre com `id` em todas as linhas (existente ou gerado) para o PostgREST não gravar `id` nulo | `client.ts:857-871`, `:1011-1024` | 🟢 |
| Integridade | Valores monetários em `numeric(12,2)` | `database/001:110-121` | 🟢 |
| Integridade | O mesmo padrão existe em `api.ts` (versão do servidor) e em `client.ts` (versão do navegador), **duplicado**, com diferenças (a do servidor usa os limites 1500/3500 de `DEFAULT_TIER_THRESHOLDS` lidos de `settings`; a do cliente usa `getTierThresholds` de `admin/api`) | `api.ts:138-159`, `client.ts:481` | 🟡 |
| Desempenho | A fila faz várias consultas em cascata (requisições, cotações, fornecedores, itens) e, para M2 e M1, **escritas de reparo** a cada leitura; é rechamada após cada ação | `client.ts:27-264`, `quoting.tsx:452`, `:490`, `:539` | 🟢 |
| Resiliência | Notificações fire-and-forget; auditoria de vencedor e de correção só com aviso | `quoting.tsx:520-537`, `client.ts:552`, `:565` | 🟢 |
| Resiliência | Compensação parcial: falha ao sincronizar fornecedores volta a cotação a `pending` | `client.ts:360-367` | 🟢 |
| Usabilidade | Estado de fase e "Voltar" sem perder o digitado; confirmação antes de finalizar; seleção automática de vencedor | `quoting.tsx:1230-1273`, `:664-691` | 🟢 |

> Inferido a partir do código. Validar com compras, financeiro e a equipe de segurança.

## Critérios de Aceitação

```gherkin
Cenário: Iniciar a cotação padrão
  Dado uma requisição M3 "ABERTO" e um fornecedor com nome "ABC Ltda"
  Quando o comprador clica em "Enviar para Cotação"
  Então a cotação fica "Aguardando Propostas"
  E a requisição vai a "COTAÇÃO"
  E é gravado "QUOTATION_STARTED"

Cenário: Fornecedor sem nome
  Dado um fornecedor com nome em branco
  Quando o comprador olha o botão "Enviar para Cotação"
  Então o botão está desabilitado

Cenário: Mais de três fornecedores
  Dado três fornecedores cadastrados
  Quando o comprador olha a fase de fornecedores
  Então não há botão para adicionar um quarto

Cenário: Propostas incompletas
  Dado dois fornecedores, um sem "Proposta recebida" marcada
  Quando o comprador olha "Selecionar Vencedor"
  Então o botão está desabilitado

Cenário: Finalizar e enviar à aprovação
  Dado um vencedor com preço R$ 2.000,00 e limites 1.500 e 3.500
  Quando o comprador confirma o vencedor
  Então a cotação fica "Concluída" e a requisição vai a "APROVAÇÃO"
  E a aprovação é criada "pending" com nível 2 e valor 2000
  E são gravados "WINNER_SELECTED" e "APPROVAL_REQUESTED"
  E o VP Click recebe "V2" e o WhatsApp recebe "APROVACAO_PENDENTE"

Cenário: Um fornecedor só
  Dado uma cotação com um único fornecedor
  Quando o comprador avança para o vencedor
  Então o fornecedor já vem selecionado

Cenário: Cotar viagem
  Dado uma requisição M2 com voo e hotel
  Quando o comprador informa fornecedor e valor de cada item e finaliza
  Então cada item vira vencedor, o total é a soma e a alçada vem do total
  E a requisição vai a "APROVAÇÃO" com "M2_QUOTE_COMPLETED"

Cenário: Viagem com item sem valor
  Dado um item de viagem sem valor
  Quando o comprador finaliza
  Então vê "Informe o valor para: <item>" e nada é gravado

Cenário: Cotação fracionada
  Dado um pedido M1 com 2 itens e 2 fornecedores
  Quando o comprador informa valores unitários e escolhe um vencedor por item
  Então o preço de cada proposta é o unitário vezes a quantidade
  E o total é a soma dos vencedores
  E só os itens vencedores viram "approval_items"

Cenário: Fornecedor repetido na fracionada
  Dado dois fornecedores com o mesmo nome
  Quando o comprador tenta avançar
  Então vê "Não repita o nome de um fornecedor…" e não avança

Cenário: Item sem vencedor
  Dado um item sem vencedor selecionado
  Quando o comprador finaliza a fracionada
  Então vê "Selecione o fornecedor vencedor para: <item>"

Cenário: Devolver ao solicitante
  Dado uma requisição na fila e o motivo "Falta anexar a nota"
  Quando o comprador confirma "Devolver ao Solicitante"
  Então é gravado "QUOTATION_RETURNED_FOR_INFO" com o motivo
  E a requisição vai a "REJEITADO"
  E o solicitante recebe o aviso por WhatsApp

Cenário: Devolver sem motivo
  Dado o motivo em branco
  Quando o comprador olha o botão de devolver
  Então o botão está desabilitado

Cenário: Corrigir preço depois da aprovação
  Dado uma requisição em "COMPRA" com aprovação concedida de R$ 5.000,00
  E o comprador corrige o preço para R$ 4.000,00 com o motivo "Erro de digitação"
  Quando confirma
  Então o total é 4000, a alçada é recalculada e a aprovação volta a "pending"
  E a requisição volta a "APROVAÇÃO"
  E são gravados "QUOTATION_PRICE_CORRECTED" e "APPROVAL_REQUESTED" com reopened verdadeiro
  E os dados de compra já preenchidos permanecem

Cenário: Correção sem alteração
  Dado preços iguais aos atuais
  Quando o comprador confirma a correção
  Então vê "Nenhum preço foi alterado."

Cenário: Corrigir fora de Compra
  Dado uma requisição que não está em "COMPRA"
  Quando a correção é tentada
  Então vê "Só é possível corrigir o preço de requisições que já estão em Compra (V4)."

Cenário: Acesso restrito
  Dado um usuário sem papel "admin", "comprador" ou "cotador"
  Quando abre "/quoting"
  Então vê "Acesso restrito"
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Cotar no modo padrão e finalizar com aprovação pendente | Must | Caminho de M3 a M6 e de M1 simples |
| Cálculo da alçada pelo valor e limites do Admin | Must | Regra explícita que decide quem aprova |
| Cotação de viagem e fracionada | Must | Caminho de M2 e de M1 com vários itens |
| Sincronizar itens na leitura da fila | Must | Sem os itens, M2 e M1 não cotam |
| Devolver ao solicitante | Must | Única saída quando falta informação |
| Corrigir preço e reabrir | Should | Foi pedido por incidente real (M1-000155) |
| Notificações | Should | Não bloqueiam |
| Resumo de M5 e observações | Should | Ajuda o cotador |
| Critério de vitória aplicado | Won't | Hoje só registrado |
| Server functions de `api.ts` | Won't | Importadas, mas sem chamadas |

> Prioridade inferida por posição no fluxo e por regras explícitas no código. 🟡

## Lacunas (🔴) para validação humana

1. **Critério de vitória:** é só um rótulo? No modo padrão não decide nada, e na fracionada só pré-seleciona sem gravar (RN-18, RN-33). Falta aplicar ou gravar?
2. **Server functions sem sessão:** `finalizeQuotation`, `saveQuotationSuppliers` e `saveQuotationProposals` continuam expostas, importadas pela rota sem chamadas. Remover? (O `code-analysis.md` L147 as lista como "em uso"; o código mostra que a rota só as importa.)
3. **Cotador e a correção de preço:** o cotador vê a lista e o diálogo, mas as políticas não o autorizam; o resultado é uma correção parcial sem erro (tabela de NFR). Confirmar em produção.
4. **Atomicidade:** finalizar e corrigir são sequências de escritas no navegador; falha no meio deixa estado parcial. Mover para uma função no banco? (Existe `decide_approval_items_atomic` na migração 031 para a decisão, não para a cotação.)
5. **Leitura que escreve:** a fila cria e apaga `requisition_items` ao ser lida (RN-08); qualquer abertura da tela pode alterar dados.
6. **Auditoria `QUOTATION_STARTED` duplicada:** repete a cada avanço da fase 1 e usa `old_status` fixo `ABERTO` (RN-12).
7. **Preço zero e texto inválido:** a fase 2 aceita preço vazio-ou-inválido e a finalização aceita preço zero (RN-16, RN-20). O mínimo deve ser maior que zero?
8. **Resumo de M3, M4 e M6 para o cotador:** só M5 tem resumo (RN-49). O cotador cota M6 sem ver categorias, período, ART nem local; e em M3 e M4, sem os dados do serviço ou da manutenção.
9. **Três modos duplicados:** o padrão de "gravar propostas, calcular alçada, criar aprovação, mover a requisição" existe em três funções do cliente e em outra no servidor.
10. **Limites de alçada:** o servidor e o cliente leem `settings` por caminhos diferentes (RN-21); confirmar que dão o mesmo resultado.
11. **Mínimo e máximo de fornecedores:** o limite de 3 é só da tela (e do zod do servidor); a fracionada aceita 1 a 3. Há política de exigir mais de uma proposta acima de certo valor?
12. **Fornecedor vencedor sem proposta marcada:** o servidor e o cliente não exigem `proposal_received` do vencedor.
13. **Notificações com `requesterName` vazio** (RN-48): intencional, porque os avisos buscam o nome por conta própria?
14. **Rótulos de módulo e filtro:** M7 não entra; confirmar que Quadro de Comando nunca é cotado aqui (ver `quadro-comando-m7`, Lacuna 8).
15. **Testes:** não há teste de `quotations` nem de `/quoting` (o único cruzamento é `workflows.test.tsx`, que só confere a lista de status).
16. **Cobertura:** `quoting.tsx` foi lido por inteiro; falta ler `lib/m5-freight-summary.ts` por inteiro, o ator gravado em `audit_logs`, as telas de Aprovação e Compra que consomem o resultado e `database/029` por inteiro.

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `src/features/quotations/client.ts` | `listQuotationQueueClient`, `ensureQuotation`, `syncSuppliers`, `saveQuotationSuppliersClient`, `saveQuotationProposalsClient`, `returnQuotationForInfoClient`, `finalizeQuotationClient`, `saveM2QuoteClient`, `saveItemQuotes`, `saveM1ItemBidsClient`, `listCorrectableQuotationsClient`, `correctQuotationPriceClient` | 🟢 |
| `src/features/quotations/api.ts` | `listQuotationQueue`, `saveQuotationSuppliers`, `saveQuotationProposals`, `returnQuotationForInfo`, `finalizeQuotation`, `fetchTierThresholds`, tipos `QuotationQueueItem`, `SupplierEntry`, `TravelItem` | 🟢 |
| `src/routes/quoting.tsx` | `QuotingPage`, `openQuotation`, `advanceToProposals`, `advanceToWinner`, `handleConfirmWinner`, `handleM2Submit`, `handleM1BidsSubmit`, `autoSelectM1Winners`, `confirmReturnForInfo`, `confirmCorrection` | 🟢 |
| `src/lib/approval.ts` | `DEFAULT_TIER_THRESHOLDS`, `getApprovalLevelForValue` | 🟢 |
| `src/lib/number.ts` | `parseBRLNumber` | 🟢 |
| `src/components/access-guard.tsx` | `AccessGuard` | 🟢 |
| `database/001_initial_schema.sql`, `007`, `023`, `029`, `033` | `quotations`, `quotation_suppliers`, itens e políticas de papel | 🟡 (lidos em trechos) |
| `database/025_reopen_quotation_correction.sql` | `approvals_reopen_comprador`, `enforce_approvals_reopen_transition` | 🟢 |

## Decisões da Revisão (2026-11-29)

> Respostas do usuário à Revisão (`questions.md`). Registradas aqui; o código não foi alterado.

- **P1 — Corrigir.** As funções `saveQuotationSuppliers`, `saveQuotationProposals`, `returnQuotationForInfo`, `finalizeQuotation` e `listQuotationQueue` devem verificar token e papel (`comprador`/`cotador`/`admin`).
- **P6 — Corrigir.** Ao corrigir o preço depois da aprovação, a compra anterior (pedido, nota e pagamento) deve ser preservada em histórico, não sobrescrita (ver `compra`).
- **P7 — Corrigir.** O critério de vitória deixa de ser só rótulo: **decide o vencedor** nos dois modos (padrão e fracionada) e é gravado em `quotations.win_criteria` também na fracionada. O requisito RF-13 passa de **Won't** para **Must**.
- **P5 — Intencional.** Gravações em vários passos sem transação foram aceitas (risco aceito).
