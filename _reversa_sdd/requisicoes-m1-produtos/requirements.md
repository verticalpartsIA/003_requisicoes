# requisicoes-m1-produtos

> Spec `requirements.md` da unit **M1 — Requisição de Produtos**.
> Fonte principal: `src/routes/products.tsx`, `src/features/requisitions/client.ts`, `src/features/requisitions/api.ts`.
> Legenda: 🟢 confirmado no código · 🟡 inferido · 🔴 lacuna (precisa de validação humana).

## Visão Geral

M1 é o módulo em que o colaborador pede a compra de **um ou mais produtos** (multi-itens). Cada pedido é classificado em um de três tipos, escolhidos numa triagem inicial: `consumo` (uso e consumo), `revenda` ou `estoque` (reposição). O pedido gera uma linha em `requisitions` com `module = 'M1'`, nasce no status `GESTOR` (ciência prévia do líder) e depois segue o fluxo V2–V5 (Cotação → Aprovação → Compra → Recebimento). 🟢

## Responsabilidades

- Oferecer o wizard de criação em 3 passos: itens → entrega/urgência/justificativa → revisão. 🟢
- Triar o tipo da requisição (`consumo` | `revenda` | `estoque`) antes de qualquer campo. 🟢
- Montar a lista de itens, com validação de código e posição de estoque no Omie conforme o tipo. 🟢
- Fazer upload da foto de referência de cada item e gravar `photo_path`. 🟢
- Gravar `module_data` (JSONB) em `requisitions`. A criação **não** escreve em `requisition_items`: a fila de Cotação espelha `module_data.items` nessa tabela quando o ticket chega lá (`src/features/quotations/client.ts:115`). 🟢
- Permitir **editar** um ticket reaberto (incrementa `edition`) e **duplicar** um ticket existente. 🟢
- Disparar as notificações iniciais (VP Click estágio `V1`; WhatsApp estágio `LIDER_CIENCIA`) sem bloquear a criação. 🟢
- Persistir rascunho do wizard, incluindo itens, `requestKind` e `omieResult`, sem os arquivos de foto. 🟢

## Regras de Negócio

- **RN-01** — Toda requisição M1 nasce com `status = 'GESTOR'`. 🟢 (`client.ts:130`)
- **RN-02** — O número do ticket (`M1-000000`) é gerado por trigger no banco (`generate_ticket_number`), não pelo cliente. 🟢
- **RN-03** — O título é o nome do produto quando há 1 item; com mais, vira `"<N> itens — <primeiro> e outros"`. 🟢 (`client.ts:106-109`)
- **RN-04** — O código do produto (Omie) é **obrigatório só para `estoque`**; nos demais tipos é opcional (rótulo "Código do Produto (VPCON)"). 🟢 (`products.tsx:188`, `:539`)
- **RN-05** — Em `estoque`, o item só entra na lista se o código foi validado no Omie **e** a posição de estoque foi obtida (`stock_snapshot`). Falha ao consultar o estoque invalida o código e limpa o nome. 🟢 (`products.tsx:520-526`, `:552-557`)
- **RN-06** — Em `estoque` **não há trava de quantidade**. O estoque mínimo é piso (nível de reposição), não teto, e o Omie também não limita. 🟢 (`products.tsx:559`, CHANGELOG #127)
- **RN-07** — Ao enviar um `estoque`, todo item precisa ter `stock_snapshot`. O "Duplicar" zera o snapshot de propósito, porque a posição pode ter mudado, e obriga a revalidar. 🟢 (`products.tsx:669-679`)
- **RN-08** — Em `revenda`, é preciso informar o **número do pedido de venda** e verificá-lo no Omie. O resultado (`numero`, `vendedor`) vai para `pedido_venda_numero` e `pedido_venda_vendedor`. 🟢 (`products.tsx:946-990`) 🟡 Não localizei no `validateStep`/`handleSubmit` um bloqueio explícito de envio sem pedido verificado; a obrigatoriedade parece ser só visual (rótulo `*`). Confirmar. 🔴
- **RN-09** — Quantidade deve ser > 0. 🟢 (`products.tsx:550`)
- **RN-10** — Nome do produto é obrigatório (1 a 200 caracteres). 🟢 (`products.tsx:1243`, teste `m1-products.test.tsx:289`)
- **RN-11** — Descrição do item: mínimo de 5 caracteres, máximo de 1000. 🟢 (`products.tsx:563`, `:1280`)
- **RN-12** — Justificativa: de 10 a 500 caracteres. 🟢 (`products.tsx:649`, `:1572`)
- **RN-13** — Passo 2 exige data limite, local de entrega e nível de urgência (`LOW`/`MEDIUM`/`HIGH`/`URGENT`). 🟢 (`products.tsx:637-648`)
- **RN-14** — Passo 1 exige ao menos 1 item e não permite avançar com um item em edição aberto. 🟢 (`products.tsx:626-633`)
- **RN-15** — Links de referência: o formulário filtra os vazios (`filter(Boolean)`); o máximo de 5 vem do dicionário de dados. 🟡 Não confirmei o limite de 5 no código da rota.
- **RN-16** — Falha no upload de foto **não bloqueia** o envio: só `console.warn`, e o item segue sem `photo_path`. 🟢 (`products.tsx:696`)
- **RN-17** — Editar um ticket `REJEITADO` só o devolve à fila (`status = 'ABERTO'`, Cotação) se o último log entre `GESTOR_REJECTED`, `APPROVAL_REJECTED` e `QUOTATION_RETURNED_FOR_INFO` for `APPROVAL_REJECTED` ou `QUOTATION_RETURNED_FOR_INFO`. Se for `GESTOR_REJECTED`, a edição grava os dados mas o status continua `REJEITADO`. 🟢 (`api.ts:41-52`)
- **RN-18** — Toda edição incrementa `edition`, atualiza `module_data` e grava `REQUISITION_EDITED` em `audit_logs`. Só quando o ticket foi devolvido à Cotação (RN-17), os itens existentes em `requisition_items` são atualizados por `product_code` (quantidade, descrição, `status = 'pending'`). Itens sem `product_code`, ou novos, **não** são tocados nesse ponto. 🟢 (`api.ts:54-110`)
- **RN-18a** — Ao devolver o ticket à Cotação por edição, o cotador recebe aviso WhatsApp `COMPRADOR_COTAR`. 🟢 (`client.ts:21-31`)
- **RN-19** — `request_kind` legado: se `module_data.request_kind` não existir, deriva-se de `module_data.revenda` (`true` → `revenda`, `false` → `consumo`). 🟢 (`products.tsx:335-336`)

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Triagem de tipo (`consumo`/`revenda`/`estoque`) ao abrir "Nova Requisição" | Must | O diálogo abre na triagem; nenhum campo de item aparece antes da escolha (teste `m1-products.test.tsx:168`) |
| RF-02 | Adicionar, editar e remover itens com nome, quantidade, descrição e demais campos | Must | Item salvo aparece na lista; o formulário não avança com item aberto |
| RF-03 | Validar código do produto no Omie (`validateOmieProductClient`) e preencher o nome | Must (estoque) / Could (demais) | Código válido preenche o nome e marca `draftCodeValidated` |
| RF-04 | Em `estoque`, consultar posição (`getOmieStockPositionClient`) e guardar `stock_snapshot` | Must | Snapshot com físico, reservado, disponível, mínimo e máximo gravado no item |
| RF-05 | Em `revenda`, verificar pedido de venda no Omie e gravar número e vendedor | Must | `module_data.pedido_venda_numero/vendedor` preenchidos |
| RF-06 | Definir data limite, local, urgência e justificativa | Must | RN-12 e RN-13 respeitadas |
| RF-07 | Anexar uma foto por item (bucket de storage) | Should | `photo_path` gravado; falha de upload não impede o envio |
| RF-08 | Criar a requisição (`createProductRequisitionClient`) com `status = GESTOR` | Must | Linha em `requisitions` com `module = M1`; o toast mostra o número do ticket |
| RF-09 | Editar ticket reaberto, com ordinal da edição ("2ª Edição") | Must | `edition` incrementa; redireciona para `/logs` |
| RF-10 | Duplicar ticket existente, limpando `stock_snapshot` | Should | Em `estoque`, enviar sem revalidar é bloqueado |
| RF-11 | Notificar VP Click (`V1`) e WhatsApp (`LIDER_CIENCIA`) após criar | Should | Falha nas notificações não desfaz a criação (`.catch(console.warn)`) |
| RF-12 | Salvar e restaurar rascunho do wizard | Could | Reabrir restaura itens, tipo e pedido verificado, sem fotos |
| RF-13 | Listar as requisições M1 do usuário (`listProductRequisitionsClient`) | Must | Linhas com ticket, título, solicitante, urgência, status e data |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Segurança | Criação via `supabaseBrowser` (sessão do usuário, RLS), sem service-role | `client.ts:112` | 🟢 |
| Segurança | A **edição** usa server function com service-role (`supabaseRest`) e o input não carrega token de sessão: só `requisitionId` e `editorName`. A autorização depende de outra camada, que não identifiquei na função. | `api.ts:12-27` | 🔴 |
| Segurança | O solicitante é gravado a partir do perfil (`requester_profile_id`), então a RLS pode escopar por dono | `client.ts:122` | 🟡 |
| Resiliência | Notificações externas são fire-and-forget e não bloqueiam a criação | `products.tsx:776-796` | 🟢 |
| Resiliência | Upload de foto tolerante a falha | `products.tsx:696` | 🟢 |
| Integridade | Número do ticket gerado no servidor por trigger | `client.ts` + banco | 🟢 |
| Usabilidade | Rascunho persistido para não perder o preenchimento | `products.tsx:219-247`, `:367-394` | 🟢 |
| Integração | Validações Omie feitas em tempo real durante o preenchimento (latência depende do Omie) | `products.tsx:503`, `:615` | 🟡 |

> Inferido a partir do código. Validar com a equipe de operações. Não há timeouts nem retries explícitos nesta unit. 🟡

## Critérios de Aceitação

```gherkin
Cenário: Criar requisição de consumo com 1 item
  Dado que o usuário está autenticado e escolheu o tipo "Uso e Consumo"
  E adicionou 1 item com nome, quantidade 2 e descrição de 5+ caracteres
  E informou data limite, local, urgência e justificativa de 10+ caracteres
  Quando confirma o envio
  Então é criada uma requisição M1 com status "GESTOR"
  E o título é o nome do produto
  E o usuário vê o toast "Requisição criada com sucesso!" com o número do ticket

Cenário: Criar requisição de estoque com revalidação
  Dado que o tipo é "Estoque" e o código foi validado no Omie
  E a posição de estoque foi obtida
  Quando o usuário envia pedindo uma quantidade acima do que falta para o mínimo
  Então o envio é aceito (não há trava de quantidade)

Cenário: Estoque duplicado sem revalidar
  Dado um ticket de "Estoque" duplicado, com stock_snapshot zerado
  Quando o usuário tenta enviar sem confirmar o código de novo
  Então o envio é bloqueado com a mensagem "Revalide o estoque de ..."

Cenário: Código inexistente no Omie (estoque)
  Dado que o tipo é "Estoque"
  Quando o código informado não é encontrado no Omie
  Então o código não é marcado como validado
  E o nome do produto é limpo
  E o item não pode ser adicionado

Cenário: Justificativa curta
  Dado que o usuário está no passo 2
  Quando informa justificativa com menos de 10 caracteres e avança
  Então vê o erro "Justificativa deve ter pelo menos 10 caracteres." e permanece no passo

Cenário: Falha no upload da foto
  Dado um item com foto anexada
  Quando o upload falha no storage
  Então a requisição é criada mesmo assim, sem photo_path para aquele item

Cenário: Falha nas notificações
  Dado que a requisição foi criada
  Quando VP Click ou WhatsApp falham
  Então a criação permanece válida e o erro vai só para o console
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Criar requisição M1 com status `GESTOR` | Must | Entrada de todo o fluxo de produtos |
| Triagem de tipo e regras por tipo (RN-04..08) | Must | Muda a validação e os dados exigidos |
| Validação Omie (código, estoque, pedido de venda) | Must | Exigida em `estoque` e `revenda`; bloqueia o envio em `estoque` |
| Edição de ticket reaberto | Must | Único caminho de reenvio após devolução ou rejeição |
| Duplicar ticket | Should | Atalho, com alternativa de recriar à mão |
| Foto do item | Should | Opcional, tolerante a falha |
| Rascunho do wizard | Could | Conveniência |
| Notificações VP Click / WhatsApp | Should | Importantes, mas não bloqueiam |

> Prioridade inferida por posição na cadeia (M1 alimenta V2) e pelos testes existentes. 🟡

## Lacunas (🔴) para validação humana

1. **Pedido de venda em `revenda`**: o envio é bloqueado quando o pedido não foi verificado no Omie? A leitura do código não achou essa trava.
2. **Limite de 5 links de referência**: é regra de negócio ou só do dicionário de dados? Não há trava visível na rota.
3. **Limite de 3 propostas por item** na cotação: vem de M1 ou da unit `cotacao`? Tratar em `cotacao`.
4. **Autorização da edição**: `updateRequisition` não valida quem edita nem o dono do ticket. Existe checagem em outra camada (rota, `beforeLoad`, trigger)? Em `deleteRequisition` o token de acesso é enviado, em `updateRequisition` não.
5. **Cobertura parcial**: o Arqueólogo marcou M1 como `partial`. Os trechos de edição e duplicação (`products.tsx:260-340`) foram lidos só em parte.

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `src/routes/products.tsx` | Wizard, `validateStep`, `saveDraft`, `handleSubmit`, `handleValidateOmie` | 🟢 |
| `src/features/requisitions/client.ts` | `createProductRequisitionClient`, `listProductRequisitionsClient` | 🟢 |
| `src/features/requisitions/api.ts` | Regras de reabertura e edição | 🟡 |
| `src/routes/__tests__/m1-products.test.tsx` | Testes de triagem, itens, estoque e limites de campo | 🟢 |
| `_reversa_sdd/code-analysis.md` | Ciclo de vida e `module_data` de M1 | 🟢 |

## Decisões da Revisão (2026-11-29)

> Respostas do usuário à Revisão (`questions.md`). Registradas aqui; o código não foi alterado.

- **P1 — Corrigir.** `createProductRequisition`, `listProductRequisitions` e `updateRequisition` devem verificar token (e, na edição, dono ou papel).
