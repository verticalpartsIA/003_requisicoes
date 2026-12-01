# estoque-omie

> Spec `requirements.md` da unit **Estoque Omie**: integração com o ERP Omie (consultas ao vivo usadas no M1 e na aprovação), tela `/estoque-omie` (estoque, giro, curva e **sugestão de compra** com envio em massa de requisição ao Omie) e as quatro Edge Functions que alimentam o cache.
> Fontes lidas por inteiro: `src/features/omie/api.ts` (378 linhas), `client.ts` (261), `database/013`, `018`, `019`, `020` (primeiras 100 linhas), `021`, `022`; `supabase/functions/sync-omie-stock/index.ts` (207), `sync-omie-sales-velocity/index.ts` (de `:26` ao fim). Lidas **em parte**: `src/routes/estoque-omie.tsx` (811; `:1-620` por inteiro, `:620-811` só por busca de trechos), `sync-omie-purchase-orders/index.ts` (`:60-160` e busca por termos), `sync-omie-purchase-history/index.ts` (só busca por termos), `database/014`, `017` (só busca por termos).
> Fora do escopo (outras units): o uso do Omie dentro do formulário M1 (`m1`) e na tela de aprovação (`aprovacao`), a tabela de papéis (`autenticacao-e-papeis`).
> Legenda: 🟢 confirmado no código · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Visão Geral

Duas camadas ligadas ao Omie. **(1) Consultas ao vivo**, por server functions que chamam a API do Omie com `OMIE_APP_KEY`/`OMIE_APP_SECRET`: validar pedido de venda e produto, posição de estoque, custo médio e fornecedor, listar estoque ativo e **criar requisição de compra**. **(2) Cache e sugestão**: quatro Edge Functions agendadas copiam estoque, giro de vendas, pedidos de compra em aberto e histórico de compras do Omie para o Supabase; uma **view** (`omie_purchase_suggestions`) calcula a quantidade a comprar; a tela `/estoque-omie` lê essa view, deixa o comprador revisar o lote e envia os itens selecionados ao Omie como **uma requisição de compra**. 🟢

## Responsabilidades

- Consultar o Omie com tentativas automáticas diante do limite de consumo e decodificar entidades HTML do texto. 🟢
- Validar pedido de venda (vendedor, quantidade de itens), produto (existência) e devolver posição de estoque, custo médio e fornecedor. 🟢
- Manter o cache de estoque, o giro/curva, os pedidos de compra em aberto e o histórico de compras, por Edge Functions agendadas. 🟢
- Calcular, na view, estoque mínimo efetivo, necessidade bruta e sugestão de compra com lote mínimo/múltiplo. 🟢
- Mostrar a tela com filtros, ordenação, seleção e totais, e deixar o comprador confirmar o lote por produto. 🟢
- Criar no Omie uma requisição de compra com os itens selecionados que têm sugestão maior que zero. 🟢

## Regras de Negócio

### Acesso e segurança

- **RN-01** — **Nenhuma das seis server functions de `omie/api.ts` verifica o token nem o papel**: não há `verifyAccessToken`. Quem conhecer o endereço delas pode, sem login, consultar pedidos e produtos do Omie, listar o estoque inteiro e **criar requisição de compra no Omie**. 🟢 (`api.ts:40-378`: nenhuma importação de `server-auth`; ver `autenticacao-e-papeis`, que lista as funções que a usam) 🟡 alcance real (depende de a rota interna das server functions ser exposta; o padrão do projeto as expõe)
- **RN-02** — A rota `/estoque-omie` **não tem `AccessGuard`**. O menu "Estoque Omie" (grupo "Integrações") aparece para `admin`, `comprador` e `almoxarife`; dentro da tela, seleção e envio só aparecem para esses mesmos papéis. A **leitura** da view depende só de a RLS permitir `authenticated` (`using (true)`): qualquer logado lê. 🟢 (`app-sidebar.tsx:107-109`; `estoque-omie.tsx:375`; `database/013:21-28`)
- **RN-03** — O envio em massa **não confere papel no servidor**: a regra "só admin/comprador/almoxarife" existe apenas na tela. 🟢 (`api.ts:297-378`)
- **RN-04** — Escrita de `omie_purchase_lot_config` (confirmar lote): RLS permite `admin`, `comprador`, `almoxarife` (`for all`); qualquer outro usuário recebe erro do banco. Leitura: qualquer autenticado. 🟢 (`database/020:46-73`)
- **RN-05** — As migrações `013`, `019` e `022` gravam **no código** a URL do projeto Supabase e o token `anon` (chave pública por desenho) usados pelo agendador (`pg_cron` + `pg_net`) para chamar as Edge Functions. As funções não verificam quem chama além do JWT do gateway; **quem tiver a chave pública (que também está no navegador) pode disparar as sincronizações**. 🟢 (`database/013:31-43`, `019`, `022`) 🟡 depende de `verify_jwt` (não há `config.toml` no repositório; padrão da plataforma é verificar o JWT, que a chave `anon` satisfaz)
- **RN-06** — As Edge Functions usam a chave de serviço do Supabase e `OMIE_APP_KEY`/`OMIE_APP_SECRET` do ambiente, e lançam erro claro se faltarem. Os segredos nunca aparecem no navegador. 🟢 (`sync-omie-stock/index.ts:4-13`, `:45-47`)

### Consulta ao vivo ao Omie

- **RN-07** — `omiePost`: método `POST` em `https://app.omie.com.br/api/v1/<endpoint>/` com `call`, `app_key`, `app_secret`, `param`. Se a resposta traz `faultstring`: se for "consumo redundante/redundant" tenta de novo até **4 tentativas** com espera de 1,5 s × tentativa; qualquer outro erro lança `Omie: <texto>`. **Não há tempo limite** na chamada (`fetch` sem `AbortSignal`) e não trata resposta que não seja JSON. 🟢 (`api.ts:14-38`)
- **RN-08** — Todo texto devolvido passa por `decodeHtmlEntitiesDeep` ("`1/4&quot;`" vira `1/4"`). A migração `030` trata o mesmo para dados já gravados. 🟢 (`api.ts:37`; `database/030`)
- **RN-09** — `validateOmieOrder`: consulta o pedido (`ConsultarPedido`), exige vendedor (`codVend`), consulta o vendedor e devolve número, nome e quantidade de itens. Erros: "Vendedor não identificado neste pedido." e "Nome do vendedor não retornado pelo Omie." 🟢 (`:40-69`)
- **RN-10** — `validateOmieProduct`: devolve código e descrição; sem descrição, "Produto não encontrado no Omie." **Não bloqueia produto inativo** (diferente de `getOmieStockPosition` e do envio). 🟢 (`:71-90`)
- **RN-11** — `getOmieStockPosition`: recusa produto inativo; consulta a posição na data de hoje (`dd/mm/aaaa`, **fuso do servidor**), `disponível = físico − reservado`, `quantidadeMaxima = max(0, mínimo − disponível)` (só referência, não limita o pedido). Campos ausentes viram 0. 🟢 (`:103-143`)
- **RN-12** — `getOmieProductCost`: custo médio (`cmc`) e fornecedor. **`cmc` zero é tratado como "sem histórico" (`null`)**, porque o Omie devolve zero também para produto nunca comprado. O fornecedor vem do **último pedido pendente cacheado** em `omie_purchase_suggestions` (`pedidos[último].fornecedor`), não do Omie ao vivo; `null` se não houver pedido em aberto. 🟢 (`:163-197`)
- **RN-13** — `listOmieActiveStock` (GET): pagina `ListarProdutos` e `ListarPosEstoque` (200 por página, pausa de 400 ms entre páginas, no máximo **100 páginas**), mantém só produtos **não inativos** que estão no cadastro, ordena por descrição (`pt-BR`). **Não é usada por nenhuma tela**: `client.ts` a expõe e a tela lê do cache. 🟢 (`:208-281`; `client.ts:44`) 🟡 código sem uso
- **RN-14** — Se houver mais de 100 páginas, **a listagem é cortada sem aviso**. 🟢 (`:209`, `:233`, `:262`)

### Envio de requisição de compra

- **RN-15** — A tela envia só itens selecionados com `sugestaoCompra > 0`; os de sugestão zero são ignorados e listados no diálogo. 🟢 (`estoque-omie.tsx:474-481`, `:337-343`)
- **RN-16** — Entrada do servidor: 1 a 200 itens, código e descrição não vazios, quantidade positiva. A descrição **não é usada** na criação. 🟢 (`api.ts:297-311`)
- **RN-17** — Para cada item, consulta o produto no Omie (pausa de 350 ms) e **separa**: produto inexistente ou inativo vai para `itensComErro`; os demais entram. Nenhum válido: erro "Nenhum item pôde ser resolvido…". 🟢 (`:320-347`)
- **RN-18** — A requisição criada usa categoria fixa **`2.01.01`** (Compras de Mercadorias para Revenda Nacional), `codIntReqCompra = "VP-EST-" + Date.now()`, data de sugestão de hoje (fuso do servidor), observação fixa, **`precoUnit` zero** e observação do item "Sugestão automática — VPRequisições (Estoque Omie)". Devolve o código da requisição, a quantidade de itens e os erros. 🟢 (`:349-378`)
- **RN-19** — **Sem idempotência e sem registro:** nada impede dois cliques ou dois usuários de criarem requisições duplicadas com os mesmos itens; o código interno muda a cada chamada; o sistema **não grava** quem enviou, quando, nem o que foi enviado. A tela só mostra o resultado em `toast` e recarrega a lista. 🟢 (`:361`; `estoque-omie.tsx:279-303`)
- **RN-20** — Envio parcial é aceito: a requisição sai com os itens válidos e o aviso lista os códigos com erro. Falha no meio (rede, Omie) pode deixar o usuário sem saber se a requisição foi criada. 🟢 (`:358-371`) 🟡 falha após o `IncluirReq`

### Sincronização (Edge Functions)

- **RN-21** — Quatro funções: `sync-omie-stock` (estoque), `sync-omie-sales-velocity` (giro e curva), `sync-omie-purchase-orders` (pedidos de compra em aberto) e `sync-omie-purchase-history` (histórico completo e sugestão de lote). Agendamento: estoque **de hora em hora, seg–sex, 8h–18h (Brasília)**; pedidos em aberto **diário, 9h30**; histórico **domingo, 3h**. O agendamento de **giro/curva** é citado (9h00) mas **não aparece nas migrações lidas**. 🟢 (`013`, `019`, `022`) 🔴 agendamento do giro
- **RN-22** — O Omie **não aceita duas chamadas simultâneas do mesmo método** e limita o consumo; por isso a busca é sequencial, com repetição de até 6 tentativas e espera de 3 s × tentativa. 🟢 (`sync-omie-stock/index.ts:27-43`)
- **RN-23** — O catálogo é processado em **ciclos retomáveis**: um cursor (`omie_sync_cursor`, `omie_velocity_cursor`) guarda fase e página; cada invocação trabalha até **100 s** e, se não terminou, **chama a si mesma** (`?continue=1`) com a chave `anon`. Um ciclo "em andamento" há mais de 30 min (estoque) ou 60 min (giro) é considerado travado e **reinicia do zero**. 🟢 (`sync-omie-stock/index.ts:16-18`, `:60-75`, `:161-194`; `sync-omie-sales-velocity/index.ts:29-30`, `:76-89`)
- **RN-24** — **Estoque:** fase 1 grava produtos ativos (`inativo ≠ S`) em área de passagem (`omie_products_staging`); fase 2 lê posição de estoque (100 por página) e grava em `omie_stock_cache` só os produtos ativos (físico, reservado, disponível = físico − reservado, mínimo, **CMC**, prazo de entrega do fornecedor); ao fim **apaga do cache o que não foi atualizado neste ciclo** e limpa a área de passagem. 🟢 (`:77-159`)
- **RN-25** — **Giro e curva:** soma as quantidades das **notas fiscais não canceladas dos últimos 4 meses** (faturado) e dos **pedidos de venda dos últimos 6 meses não faturados e não cancelados** (pendente). Média mensal = faturado ÷ 4. **Curva ABC** só entre quem vendeu: acumulado ≤ 80 % = A, ≤ 95 % = B, resto = C; sem venda = **D**. Estoque mínimo calculado: D = 2 (se `cmc ≤ 2500`) ou 1 (se maior); A/B/C = média mensal × 3. Grava em `omie_sales_velocity` e apaga o que não foi atualizado. 🟢 (`:106-264`)
- **RN-26** — **Pedidos em aberto:** soma por produto `quantidade − recebida` dos pedidos pendentes, faturados e recebidos/faturados parcialmente (itens com `aguardando ≤ 0` ficam de fora); guarda a lista de pedidos (número, quantidades, previsão, fornecedor, unidade) e a **menor previsão**; apaga o que não foi atualizado na execução. O fornecedor é o **código de parceiro**, ou o código numérico do fornecedor. 🟢 (`sync-omie-purchase-orders/index.ts:60-157`, `:175`)
- **RN-27** — **Histórico:** grava página a página (idempotente por produto + pedido + quantidade), guarda a próxima página em tabela de configurações e, ao concluir, recalcula `omie_purchase_lot_config.sugerido_*`. Roda em fatias por causa do limite de ~150 s. 🟢 (`sync-omie-purchase-history/index.ts:95-200`, só por termos) 🟡 detalhe do cálculo da moda não lido
- **RN-28** — As funções **não têm trava de concorrência própria** além do cursor: duas invocações simultâneas (o agendador e uma continuação, ou um disparo manual) podem processar a mesma página. 🟡 (`getOrResetCursor` lê e grava sem trava)

### Sugestão de compra (view)

- **RN-29** — Estoque mínimo efetivo: para produtos de **curva A/B/C com venda mensal > 0**, `média mensal × (90 + prazo de entrega) ÷ 30` (cobre 90 dias mais o prazo do fornecedor); para os demais, o mínimo calculado pelo giro, ou o mínimo do Omie, ou 0. Arredondado para cima. 🟢 (`database/021:78-83`, `:114`)
- **RN-30** — **Necessidade bruta** = `max(0, mínimo efetivo − disponível + pendente de venda − comprado)`; `comprado` = soma "aguardando" dos pedidos de compra com **previsão dentro de 6 meses (ou sem previsão)**. Pedido com previsão vencida há mais de 6 meses é tratado como "não baixado no Omie" e **não conta**. 🟢 (`:99-106`; `database/018:10-33`)
- **RN-31** — **Sugestão de compra:** zero se não há necessidade; se o lote está **confirmado** e há múltiplo ou lote mínimo: com múltiplo, `ceil(max(necessidade, lote mínimo) ÷ múltiplo) × múltiplo`; só com lote mínimo, `max(ceil(necessidade), lote mínimo)`; senão `ceil(necessidade)`. **Sempre para cima.** 🟢 (`:124-134`)
- **RN-32** — O lote **sugerido** pelo histórico só vale se a **mesma quantidade** aparece em **2 ou mais pedidos**; sem recorrência, não há sugestão (81 % dos produtos na análise de referência). A sugestão fica **informativa** até o comprador **confirmar**; enquanto isso a view marca `lote_pendente_revisao` e a tela mostra uma bolinha laranja. 🟢 (`021:20-25`, `:142`; `estoque-omie.tsx:130`, `:161-163`)
- **RN-33** — Produtos que **não estão** em `omie_stock_cache` (inativos ou sem posição) **não aparecem** na view. 🟢 (`from omie_stock_cache c`, `:94`)
- **RN-34** — A curva usa o **volume em unidades**, não valor; produtos vendidos em unidades diferentes (metro, peça, kg) são somados na mesma escala. 🟢 (`sync-omie-sales-velocity/index.ts:215-228`) 🟡 distorção para itens contínuos

### Tela `/estoque-omie`

- **RN-35** — Cores da linha: **vermelha** se há sugestão de compra, **amarela** se não há sugestão mas o disponível é menor ou igual ao mínimo, **branca** nos demais. 🟢 (`estoque-omie.tsx:48-58`)
- **RN-36** — Filtros: texto (código ou descrição, com espera de 250 ms), cor, curva (A, B, C, D) e "comprado" (com ou sem pedido em aberto). Ordenação por código, descrição, curva, estoque físico, disponível, sugestão ou comprado. Lista **virtualizada** (45 px por linha). Totais somados sobre os itens filtrados. 🟢 (`:365-505`)
- **RN-37** — A leitura da view e do cache é **paginada de 1000 em 1000** (para contornar o corte padrão de 1000 linhas do PostgREST); falha lança o erro do banco, mostrado na tela. 🟢 (`client.ts:12-34`, `:182-191`; `estoque-omie.tsx:386-400`)
- **RN-38** — "Selecionar todos" marca todos os **filtrados**; a seleção **persiste** quando os filtros mudam, e o envio considera **todos os selecionados**, inclusive os que não estão mais visíveis. 🟢 (`:440-481`)
- **RN-39** — A tela mostra "Estoque: <data>" (maior `estoque_atualizado_em`) e "Giro/Curva: <data>" (maior `giro_calculado_em`), mas **não avisa** quando o dado está velho (sincronização parada). 🟢 (`:526-535`; `client.ts:222-234`)
- **RN-40** — A confirmação do lote aceita campos vazios (viram nulos) ou números maiores ou iguais a zero; `confirmado = true` é gravado **sempre**, mesmo com os dois campos vazios (que "confirma" que não há lote). Grava `updated_by` e `updated_by_name` vindos do **cliente**. 🟢 (`estoque-omie.tsx:132-156`; `client.ts:247-261`)
- **RN-41** — Após confirmar o lote, a tela **recarrega a lista inteira**. Depois de um envio ao Omie, também recarrega, **mas o cache do Omie só é atualizado na próxima sincronização**: o item recém-requisitado continua com a mesma sugestão até o Omie refletir pedido de compra. 🟡 (`:296-297`; RN-26)
- **RN-42** — Valores de mínimo e sugestão são inteiros (arredondados para cima); `formatarNumero` mostra até 2 casas. 🟢 (`:42-44`)

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Validar pedido de venda e devolver vendedor e itens | Must | Pedido válido devolve nome e quantidade; sem vendedor, erro claro |
| RF-02 | Validar produto e devolver posição de estoque e custo | Must | Produto inexistente: "Produto não encontrado no Omie."; inativo: erro na posição |
| RF-03 | Manter cache de estoque, giro, pedidos em aberto e histórico | Must | Quatro funções agendadas; cache sem produto inativo |
| RF-04 | Calcular a sugestão de compra com cobertura e lote | Must | Sempre para cima; lote só após confirmar |
| RF-05 | Listar, filtrar, ordenar e totalizar produtos | Must | Lista virtualizada com cores, curvas e totais |
| RF-06 | Confirmar o lote por produto | Should | Grava múltiplo e lote mínimo; passa a valer na sugestão |
| RF-07 | Enviar os selecionados ao Omie como uma requisição de compra | Must | Cria 1 requisição; mostra código e erros por item |
| RF-08 | Mostrar pedidos em aberto de cada produto | Should | Popover com pedido, fornecedor, quantidade e previsão |
| RF-09 | Tentar de novo ao limite do Omie | Must | Até 4 (ao vivo) ou 6 (sincronização) tentativas com espera |
| RF-10 | Mostrar custo médio e fornecedor para comparar na aprovação | Should | Custo nulo quando o Omie devolve zero |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Segurança | Server functions do Omie **sem autenticação nem papel** | `api.ts:40-378` | 🟢 |
| Segurança | Envio de requisição de compra sem papel no servidor | `api.ts:297` | 🟢 |
| Segurança | Segredos do Omie só no servidor e nas Edge Functions | `env.ts` (`getOmieEnv`); `sync-*` | 🟢 |
| Segurança | Chave `anon` e URL gravadas em migrações | `database/013`, `019`, `022` | 🟢 |
| Segurança | RLS: leitura a todo autenticado; escrita do lote só aos três papéis | `database/013`, `020` | 🟢 |
| Performance | Pausa entre páginas e itens para não exceder o limite do Omie | `api.ts:210`, `:283`; `sync-*` | 🟢 |
| Performance | Tela lê cache e view (não o Omie ao vivo); lista virtualizada; busca com atraso | `client.ts`; `estoque-omie.tsx:406`, `:483` | 🟢 |
| Disponibilidade | Ciclos retomáveis com cursor, autocontinuação e reinício de ciclo travado | `sync-omie-stock/index.ts:60-194` | 🟢 |
| Disponibilidade | Sem tempo limite nas chamadas ao Omie; sem alarme de sincronização parada | `api.ts:21`; `estoque-omie.tsx:526` | 🟢 |
| Integridade | Limpeza do cache só ao fim de um ciclo completo | `sync-omie-stock/index.ts:153-157` | 🟢 |
| Integridade | Envio sem idempotência e sem registro | `api.ts:361`; `estoque-omie.tsx:279` | 🟢 |
| Observabilidade | Só `console.error`; sem registro de execução das sincronizações além do cursor | `sync-*` | 🟢 |
| Testabilidade | Nenhum teste de `omie/api`, da view ou das funções (testes citam o Omie só por simulação no M1) | `src/features/omie` sem `__tests__`; `m1-products.test.tsx` | 🟢 |

> Inferido a partir do código. Validar com compras e com quem opera o Supabase.

## Critérios de Aceitação

```gherkin
Dado um produto de curva A com média de vendas de 30 por mês e prazo de entrega de 30 dias
Quando a view calcula o estoque mínimo efetivo
Então o mínimo é 30 × (90 + 30) ÷ 30 = 120

Dado necessidade bruta de 520, múltiplo confirmado de 700 e lote mínimo de 700
Quando a view calcula a sugestão
Então a sugestão é 700

Dado um lote sugerido pelo histórico e ainda não confirmado
Quando a tela mostra a linha
Então há bolinha laranja e a sugestão ignora o lote

Dado 3 itens selecionados, 1 com sugestão zero e 1 inativo no Omie
Quando o comprador confirma o envio
Então é criada 1 requisição com 1 item; o zero é ignorado e o inativo aparece como erro

Dado que o Omie responde "consumo redundante"
Quando a chamada ao vivo é feita
Então há até 4 tentativas com espera crescente antes de falhar

Dado um pedido de compra com previsão vencida há mais de 6 meses
Quando a view calcula o "comprado"
Então esse pedido não conta

Dado um chamador sem login
Quando chama criarRequisicaoCompraOmie com itens válidos
Então hoje a requisição é criada no Omie   # comportamento atual, ver lacuna 1
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Cache e sincronização com o Omie | Must | Sem ele não há tela nem sugestão |
| Cálculo da sugestão de compra | Must | Razão de ser da tela |
| Validação de produto e pedido (M1) | Must | Bloqueia cadastro errado de itens |
| Envio da requisição de compra | Must | Fecha o ciclo para o comprador |
| Confirmação de lote | Should | Ajusta a sugestão ao fornecedor |
| Custo e fornecedor na aprovação | Should | Apoia a decisão do aprovador |
| `listOmieActiveStock` ao vivo | Could | Sem uso atual |

> Prioridade inferida pela posição no fluxo e pelas telas que usam.

## Lacunas e Riscos

1. 🔴 **Server functions do Omie sem autenticação e sem papel**, incluindo a que **cria requisição de compra no Omie**. É o ponto mais grave desta unit.
2. 🔴 **Envio sem idempotência, sem registro e sem trava de duplo clique no servidor**; a regra de papel está só na tela.
3. 🔴 **Edge Functions disparáveis por quem tiver a chave pública**, sem trava de concorrência; token `anon` e URL gravados em migrações.
4. 🔴 **Sem alarme de dado velho:** se a sincronização parar, a tela continua mostrando números antigos como atuais.
5. 🔴 **Agendamento de giro/curva** não encontrado nas migrações lidas (o de 9h00 é citado nos comentários).
6. 🟡 **Curva ABC por unidades** soma metros, peças e quilos; classificação distorcida para itens contínuos.
7. 🟡 **Corte de 6 meses** de pedidos de compra antigos é decisão de negócio fixada no SQL; pode ocultar pedido legítimo atrasado.
8. 🟡 **`confirmado = true` mesmo com lote vazio**; `updated_by` vindo do cliente.
9. 🟡 **Seleção persistente** entre filtros: o envio inclui itens não visíveis.
10. 🟡 **Recarga após o envio não reflete** a requisição criada até o Omie e a sincronização seguinte; risco de reenvio.
11. 🟡 **Sem tempo limite** nas chamadas ao Omie e corte silencioso de 100 páginas.
12. 🟡 **Datas em fuso do servidor** (`dd/mm/aaaa` em consultas e na data da sugestão); depende de o servidor estar em horário de Brasília.
13. 🟡 **`validateOmieProduct` aceita produto inativo**; `listOmieActiveStock` sem uso; categoria `2.01.01` e `precoUnit` zero fixos no código.
14. 🔴 **Cobertura:** `estoque-omie.tsx:620-811` (tabela e rodapé), `sync-omie-purchase-history` (cálculo da moda), `sync-omie-purchase-orders` (início e gravação), `database/014` e `017` foram lidos só por termos; a view `omie_purchase_suggestions` foi lida na versão **021**, e a coluna `cmc`/`lead_time_dias` do cache vem de migração não localizada (`013` não as cria). 🔴

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `src/features/omie/api.ts` | `omiePost`, `validateOmieOrder`, `validateOmieProduct`, `getOmieStockPosition`, `getOmieProductCost`, `listOmieActiveStock`, `criarRequisicaoCompraOmie` | 🟢 |
| `src/features/omie/client.ts` | `fetchAllRows`, clientes das funções, `listOmieStockFromCacheClient`, `listOmiePurchaseSuggestionsClient`, `salvarLoteConfigClient` | 🟢 |
| `src/routes/estoque-omie.tsx` | `EstoqueOmiePage`, `SugestaoCell`, `AguardandoEntregaCell`, `EnviarRequisicaoDialog`, `statusDoItem`, `SortHeader`, `CurvaBadge` | 🟢 (`:1-620`) · 🟡 (`:620-811`) |
| `supabase/functions/sync-omie-stock/index.ts` | `omiePost`, cursor, `processarProdutos`, `processarPosEstoque`, `continueSync`, `serve` | 🟢 |
| `supabase/functions/sync-omie-sales-velocity/index.ts` | `processarFaturamento`, `processarPendentes`, `finalizar`, curva ABC | 🟢 |
| `supabase/functions/sync-omie-purchase-orders/index.ts` | `sincronizar` | 🟡 |
| `supabase/functions/sync-omie-purchase-history/index.ts` | histórico e sugestão de lote | 🟡 |
| `database/013`, `018`, `019`, `020`, `021`, `022` | tabelas, views, políticas, agendamentos | 🟢 |
| `database/014`, `017` | tabelas de giro, pedidos e `omie_purchase_pending` | 🟡 |
| `src/components/app-sidebar.tsx` | visibilidade do menu | 🟢 |

## Decisões da Revisão (2026-11-29)

> Respostas do usuário à Revisão (`questions.md`). Registradas aqui; o código não foi alterado.

- **P1 — Corrigir.** As funções do Omie (`validateOmieOrder`, `validateOmieProduct`, `getOmieStockPosition`, `getOmieProductCost`, `listOmieActiveStock`, `criarRequisicaoCompraOmie`) devem verificar token e papel; a escrita no ERP (`criarRequisicaoCompraOmie`) deve exigir `comprador`/`admin`.
