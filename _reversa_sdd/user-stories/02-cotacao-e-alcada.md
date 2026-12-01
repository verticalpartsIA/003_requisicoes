# Fluxo 2 — Cotação e alçada de aprovação

> User stories derivadas da unit `cotacao` (`requirements.md`, regras `RN-xx`) e de `flowcharts/ciclo-requisicao.md`.
> Papel principal: **Comprador/cotador**. Também aparecem o **Solicitante** (recebe a devolução) e o **Aprovador** (recebe o pedido de aprovação).
> Legenda: 🟢 confirmado no código · 🟡 inferido · 🔴 lacuna. Referências `RN-xx` apontam para `cotacao/requirements.md`.
> Entrada do fluxo: requisição em `ABERTO` (depois da ciência do gestor, ver fluxo 1). Saída: requisição em `APROVAÇÃO` com uma aprovação pendente, ou em `REJEITADO` se devolvida.

## Visão do fluxo

```
ABERTO → COTAÇÃO (fornecedores) → propostas → escolha do vencedor → APROVAÇÃO
   └──────────── devolver ao solicitante ──────────────→ REJEITADO
(depois da aprovação) corrigir preço → aprovação reaberta
```

Há **três modos de cotar**, escolhidos ao abrir a requisição: viagem (M2), fracionada (M1 com 2 ou mais itens) e padrão (os demais). 🟢 (RN-07)

## Épico 1 — Fila de cotação

### US-01 — Ver a fila de cotação
**Como** comprador, **quero** ver as requisições a cotar com busca e filtros, **para** priorizar o trabalho.
- Critérios de aceite:
  - Dado o acesso à tela, então vejo as requisições em `ABERTO` ou `COTAÇÃO`, da mais antiga para a mais nova. (RN-01) 🟢
  - Dado o filtro, então busco por ticket ou título e filtro por módulo (M1 a M6) e urgência. O M7 não passa por aqui. (RN-05) 🟢
  - Dado cada cartão, então vejo "Cotar" (pendente) ou "Continuar", o botão "Devolver" e um atalho para o histórico do ticket. (RN-06) 🟢
  - 🟡 Os itens no estado `quoting` não entram em nenhum dos quatro cartões de contagem (RN-04).
  - 🟡 Listar a fila também grava: viagens ganham os itens que faltam (`voo`, `hotel`, `carro`) e pedidos M1 com 2 ou mais itens têm os itens espelhados em `requisition_items` (RN-08).

### US-02 — Entender o que está sendo pedido
**Como** comprador, **quero** ver as observações do solicitante e o resumo do pedido, **para** cotar com o que foi pedido.
- Critérios de aceite:
  - Dada a tela de cotação, então vejo o título e as "Observações do Requisitante". (RN-49) 🟢
  - Dado um frete (M5), então vejo o resumo de serviços e equipamentos. (RN-49) 🟢
  - 🔴 M3, M4 e M6 não têm resumo: o cotador de locação não vê categorias, período nem ART. Validar se falta tela (RN-49).

## Épico 2 — Cotação no modo padrão

### US-03 — Informar os fornecedores
**Como** comprador, **quero** cadastrar de 1 a 3 fornecedores, **para** pedir propostas.
- Critérios de aceite:
  - Dado o primeiro passo, então posso informar de 1 a 3 fornecedores, cada um com nome. (RN-11) 🟢
  - Dado que algum nome está vazio, então "Enviar para Cotação" fica desabilitado. (RN-11) 🟢
  - Dado o avanço, então a cotação passa a `awaiting_proposals`, a requisição vai a `COTAÇÃO` e a auditoria registra `QUOTATION_STARTED`. (RN-12) 🟢
  - Dada uma falha ao gravar os fornecedores, então a cotação volta a `pending` e o erro é mostrado. (RN-14) 🟢

### US-04 — Registrar as propostas recebidas
**Como** comprador, **quero** lançar preço, prazo e observações de cada fornecedor, **para** comparar.
- Critérios de aceite:
  - Dado um fornecedor, quando marco "Proposta recebida", então os campos de preço, prazo e observações são liberados. (RN-15) 🟢
  - Dado o botão "Selecionar Vencedor", então ele só habilita quando todos os fornecedores têm proposta recebida e preço não vazio. (RN-15) 🟢
  - Dado um preço como "1.234,56", "1234.56" ou "R$ 1.234,56", então ele é entendido. (RN-16) 🟢
  - 🟡 A fase não exige preço maior que zero nem prazo, e aceita texto inválido ("abc"), que só falha ao final (RN-16).
  - Dado o avanço, então as propostas são gravadas e a cotação passa a `selecting_winner`; com um só fornecedor, ele já vem selecionado. (RN-17) 🟢

### US-05 — Escolher o vencedor
**Como** comprador, **quero** escolher o fornecedor vencedor e o critério, **para** enviar à aprovação.
- Critérios de aceite:
  - Dado o critério, então escolho Menor Preço, Melhor Prazo ou Preço + Prazo; ele é apenas registrado, nada o aplica à escolha. (RN-18) 🟢
  - Dado a finalização, então aparece "Confirmar e Enviar ao V3" com fornecedor, valor, prazo e critério. (RN-19) 🟢
  - Dado um vencedor sem preço, então a finalização é recusada; o preço zero é aceito. (RN-20) 🟢
  - Dado o botão "Voltar" nas fases 2 e 3, então só a tela muda; nada é desfeito no banco. (RN-24) 🟢
  - 🔴 O critério de vitória é só um rótulo: decidir se passa a ser aplicado ou gravado de forma útil (RN-18, RN-33).

### US-06 — Calcular a alçada automaticamente
**Como** comprador, **quero** que o sistema defina o nível de aprovação pelo valor, **para** a aprovação ir à pessoa certa.
- Critérios de aceite:
  - Dado o preço do vencedor até o limite do nível 1, então a aprovação é de nível 1; até o limite do nível 2, nível 2; acima, nível 3. (RN-21) 🟢
  - Dados os limites padrão de 1.500 e 3.500, então eles valem quando o Admin não configurou outros (tabela `settings`). (RN-21) 🟢
  - Dada a finalização, então a requisição vai a `APROVAÇÃO`, a auditoria registra `WINNER_SELECTED` e `APPROVAL_REQUESTED`, e o valor da aprovação é o preço do vencedor. (RN-20, RN-22) 🟢
  - 🟡 Falha ao gravar `WINNER_SELECTED` ou `APPROVAL_REQUESTED` só gera aviso no console (RN-23).

## Épico 3 — Cotação de viagem (M2)

### US-07 — Cotar passagem, hotel e carro
**Como** comprador, **quero** informar um fornecedor e um valor para cada item da viagem, **para** enviar o total à aprovação.
- Critérios de aceite:
  - Dados os itens `voo`, `hotel` (se pedido) e `carro` (se pedido), então cada um exige fornecedor e valor maior que zero antes de finalizar. (RN-25) 🟢
  - Dada a finalização, então cada item é gravado já como vencedor, os preços são somados como total e a alçada é calculada pelo total. (RN-26) 🟢
  - Dado que o preço de M2 é o total da linha (não o unitário), então ao reabrir ele aparece como foi gravado. (RN-28) 🟢
  - Dada uma falha ao marcar os itens como `quoted`, então a requisição vai a `APROVAÇÃO` com itens ainda `pending`, com aviso só no console. (RN-29) 🟡
  - 🟡 Esta tela não mostra datas, origem e destino da viagem (RN-50).

## Épico 4 — Cotação fracionada (M1 com 2 ou mais itens)

### US-08 — Cotar item a item
**Como** comprador, **quero** cotar cada item separadamente com até 3 fornecedores, **para** comprar de quem tiver o melhor preço por item.
- Critérios de aceite:
  - Dado o primeiro passo, então informo até 3 fornecedores; nomes repetidos (sem diferenciar maiúsculas e espaços) bloqueiam o avanço. (RN-30) 🟢
  - Dado o segundo passo, então digito o valor unitário e o prazo de cada fornecedor por item, deixando em branco quem não cotou. (RN-31) 🟢
  - Dado o avanço, então cada item precisa ter ao menos uma proposta com valor maior que zero. (RN-31) 🟢
  - Dada a gravação, então o preço de cada proposta é valor unitário × quantidade do item; ao reabrir, divide-se de volta. (RN-34) 🟢
  - Dado "Selecionar automaticamente", então o sistema pré-seleciona (menor valor; menor prazo; ou preço + prazo), e posso trocar o vencedor de qualquer item. (RN-32) 🟢

### US-09 — Enviar uma única aprovação para todos os itens
**Como** comprador, **quero** que os vencedores de todos os itens vão numa só aprovação, **para** o aprovador decidir de uma vez.
- Critérios de aceite:
  - Dada a gravação, então é exigido ao menos um vencedor, o total soma só os vencedores e a alçada é calculada pelo total. (RN-35) 🟢
  - Dada a aprovação, então ela é única, e o aprovador pode cortar itens (ver fluxo 3). (RN-36) 🟢
  - Dado que reabro uma cotação fracionada, então os fornecedores são reconstruídos a partir das propostas, na ordem de aparição e no máximo 3. (RN-38) 🟡
  - 🟡 O critério escolhido serve só para a pré-seleção e não é gravado (RN-33); itens com mesmo código e descrição se confundem na chave de casamento (RN-09).

## Épico 5 — Devolver ao solicitante

### US-10 — Devolver por falta de informação
**Como** comprador, **quero** devolver a requisição explicando o que falta, **para** o solicitante corrigir.
- Critérios de aceite:
  - Dado "Devolver", então o motivo é obrigatório. (RN-39) 🟢
  - Dada a devolução, então a auditoria grava `QUOTATION_RETURNED_FOR_INFO` antes de mudar o status e só depois a requisição vai a `REJEITADO`. (RN-39) 🟢
  - Dada a devolução, então o solicitante recebe um WhatsApp `REQUISITANTE_DEVOLVIDO_INFO` com o motivo; falha no aviso só gera aviso no console. (RN-40) 🟢
  - Dado que o solicitante edita e reenvia, então a requisição volta a `ABERTO` (o marcador da auditoria permite isso). (RN-39) 🟢

## Épico 6 — Corrigir o preço depois da aprovação

### US-11 — Corrigir o preço de uma cotação já aprovada
**Como** comprador, **quero** corrigir o preço de uma compra já aprovada, **para** refletir o valor real e reabrir a aprovação.
- Critérios de aceite:
  - Dada a lista "Cotações Aprovadas — Corrigir Preço", então vejo requisições em `COMPRA` com aprovação `approved`, com os vencedores atuais. (RN-42) 🟢
  - Dada a correção, então exijo motivo, ao menos uma mudança e preços finitos maiores que zero; sem mudança aparece "Nenhum preço foi alterado". (RN-41) 🟢
  - Dado o campo de preço, então aceita vírgula; em branco ou inválido volta ao valor atual. (RN-46) 🟢
  - Dada a correção, então o total é recalculado somando todos os vencedores, a alçada é recalculada e a aprovação volta a `pending`. (RN-43) 🟢
  - Dada a correção, então a auditoria grava `QUOTATION_PRICE_CORRECTED` e `APPROVAL_REQUESTED` (com `reopened`), e o aprovador recebe WhatsApp `APROVACAO_PENDENTE` com o novo total. (RN-44, RN-45) 🟢
  - 🟡 A correção não altera a compra (`purchases`): ordem de compra e nota já preenchidas ficam como estão (RN-44).

## Épico 7 — Avisos da etapa

### US-12 — Avisar o aprovador e o VP Click
**Como** aprovador, **quero** ser avisado quando uma cotação chega para aprovação, **para** decidir no prazo.
- Critérios de aceite:
  - Dada a finalização (padrão, viagem ou fracionada), então o VP Click recebe `V2` e o WhatsApp envia `APROVACAO_PENDENTE` com o valor total. (RN-47) 🟢
  - Dado que o aviso falha, então a cotação não é desfeita; só aparece aviso no console. (RN-47) 🟢
  - 🟡 O nome do solicitante vai vazio em todas as notificações da etapa V2 (RN-48).

## Lacunas deste fluxo

1. 🔴 Critério de vitória é só um rótulo (RN-18, RN-33).
2. 🔴 Cotador de M3, M4 e M6 não vê os dados específicos do módulo (RN-49).
3. 🟡 Ler a fila grava dados (RN-08); itens M1 iguais se confundem (RN-09).
4. 🟡 Várias falhas só geram aviso no console, deixando a requisição em estado parcial (RN-23, RN-29, RN-44).
5. 🟡 Correção de preço não atualiza a compra (RN-44).
6. 🟡 Escrevi as histórias a partir dos `requirements.md`; só conferi as regras que citei, não reli o código das telas.
