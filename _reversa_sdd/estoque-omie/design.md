# estoque-omie, Design Técnico

> Spec `design.md` da unit **Estoque Omie**: o COMO.
> Fontes: as mesmas do `requirements.md` desta pasta, mais `database/014` (colunas `cmc` e `lead_time_dias`, cursores, áreas de passagem) e a busca de tabelas em `sync-omie-purchase-history`. Lidos em parte: `estoque-omie.tsx:620-811`, `sync-omie-purchase-orders` e `sync-omie-purchase-history`.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Interface

### Rota

| Rota | Arquivo | Acesso | Observação |
|------|---------|--------|------------|
| `/estoque-omie` | `src/routes/estoque-omie.tsx` | Qualquer logado (sem `AccessGuard`); menu "Integrações" para `admin`, `comprador`, `almoxarife`; seleção e envio só para esses papéis na tela | Título "Estoque Omie — VPRequisições"; sem `validateSearch`. 🟢 |

### Server functions (`createServerFn`, `src/features/omie/api.ts`) — **todas sem `verifyAccessToken`** 🟢

| Função | Método | Entrada (zod) | Saída | Endpoints Omie |
|--------|--------|---------------|-------|----------------|
| `validateOmieOrder` | POST | `numeroPedido` | `{numeroPedido, vendedor, quantidadeItens}` | `produtos/pedido` `ConsultarPedido`; `geral/vendedores` `ConsultarVendedor` |
| `validateOmieProduct` | POST | `codigoProduto` | `{codigo, descricao}` | `geral/produtos` `ConsultarProduto` |
| `getOmieStockPosition` | POST | `codigoProduto` | `OmieStockPosition` | `ConsultarProduto`; `estoque/consulta` `PosicaoEstoque` |
| `getOmieProductCost` | POST | `codigoProduto` | `OmieProductCost` | `ConsultarProduto`; `PosicaoEstoque`; leitura de `omie_purchase_suggestions` (service role) |
| `listOmieActiveStock` | **GET**, sem entrada | `OmieStockItem[]` | `ListarProdutos`; `ListarPosEstoque` |
| `criarRequisicaoCompraOmie` | POST | `itens[1..200]` (`codigo`, `descricao`, `quantidade > 0`) | `{codReqCompra, quantidadeItens, itensComErro[]}` | `ConsultarProduto` (por item); `produtos/requisicaocompra` `IncluirReq` |

### Cliente (`client.ts`)

| Símbolo | Papel |
|---------|-------|
| `validateOmieOrderClient`, `validateOmieProductClient`, `listOmieActiveStockClient`, `getOmieStockPositionClient`, `getOmieProductCostClient`, `criarRequisicaoCompraOmieClient` | Envoltórios finos das server functions (sem token). 🟢 |
| `listOmieStockFromCacheClient` | Lê `omie_stock_cache` (RLS), paginado de 1000, devolve itens e a última atualização. **Sem uso visto** na tela. 🟡 |
| `listOmiePurchaseSuggestionsClient` | Lê a view `omie_purchase_suggestions` (RLS), paginado, mapeia para `OmiePurchaseSuggestionItem`. 🟢 |
| `salvarLoteConfigClient` | `upsert` em `omie_purchase_lot_config` por `codigo`, `confirmado = true`. 🟢 |
| `fetchAllRows` | Paginação por `range` até a página incompleta. 🟢 |

### Tipos principais 🟢

`OmieStockPosition`, `OmieProductCost` (`custoMedio: number|null`, `fornecedor: string|null`), `OmieStockItem`, `CriarRequisicaoCompraItem/Resultado`, `OmiePurchaseSuggestionItem` (26 campos: estoque, curva, prazo, cobertura, pendente, comprado, previsão, pedidos, sugestão bruta e final, múltiplo, lote mínimo, lote confirmado, lote sugerido, estatística de histórico, pendência de revisão, datas), `OmiePurchaseOrderDetail`, `SalvarLoteInput`.

### Edge Functions (Deno, `supabase/functions/*/index.ts`)

| Função | Agenda (`pg_cron`, UTC) | Tabelas escritas | Estado de continuação |
|--------|------------------------|------------------|-----------------------|
| `sync-omie-stock` | `0 11-21 * * 1-5` (hora cheia, seg–sex, 8h–18h BRT) 🟢 | `omie_products_staging`, `omie_stock_cache`, `omie_sync_cursor` | Cursor (fase, página, início); autochamada `?continue=1` |
| `sync-omie-sales-velocity` | **não encontrada** nas migrações lidas 🔴 | `omie_velocity_staging`, `omie_sales_velocity`, `omie_velocity_cursor` | Cursor; autochamada |
| `sync-omie-purchase-orders` | `30 12 * * *` (9h30 BRT, diário) 🟢 | `omie_purchase_pending` | Sem cursor; roda inteira (até 500 páginas) |
| `sync-omie-purchase-history` | `0 6 * * 0` (domingo 3h BRT) 🟢 | `omie_purchase_order_history`, `omie_purchase_lot_config`, `settings` | Próxima página em `settings` |

### Banco 🟢 (`database/013`, `014`, `017`–`022`)

| Objeto | Tipo | Papel |
|--------|------|-------|
| `omie_stock_cache` | tabela | Estoque por produto (`codigo` chave), `cmc`, `lead_time_dias`, `unidade`, `updated_at` |
| `omie_sales_velocity` | tabela | Média mensal, curva, mínimo calculado, pendente de venda |
| `omie_purchase_pending` | tabela | Pedidos de compra em aberto por produto (JSON de pedidos) |
| `omie_purchase_pending_valid` | view | Aplica o corte de 6 meses sobre a previsão |
| `omie_purchase_lot_config` | tabela | Múltiplo, lote mínimo, `confirmado`, sugeridos, estatística do histórico, `updated_by(_name)` |
| `omie_purchase_suggestions` | view | **Versão 021**: calcula mínimo efetivo, necessidade, sugestão e flags |
| `omie_sync_cursor`, `omie_velocity_cursor` | tabelas (linha única `id = true`) | Retomada dos ciclos |
| `omie_products_staging`, `omie_velocity_staging` | tabelas | Áreas de passagem |
| `omie_purchase_order_history` | tabela | Histórico de pedidos; **criação não encontrada** em `database/*.sql` 🔴 |

## Fluxo Principal

### A. Sincronização de estoque (a cada hora útil)
1. `pg_cron` chama a Edge Function por `pg_net` com a chave `anon`. 🟢 (`013:31-43`)
2. `getOrResetCursor`: retoma o ciclo em andamento (menos de 30 min) ou reinicia, limpando a área de passagem. 🟢
3. Fase `produtos`: pagina `ListarProdutos` (100 por página), grava os não inativos em `omie_products_staging`. 🟢
4. Fase `posestoque`: pagina `ListarPosEstoque`, cruza com a área de passagem, faz `upsert` em `omie_stock_cache` (físico, reservado, disponível, mínimo, CMC, prazo). 🟢
5. Último passo: apaga do cache o que ficou sem atualizar e limpa a área de passagem; cursor volta a `idle`. 🟢
6. Se o tempo (100 s) acaba antes, a função chama a si mesma com `?continue=1` e termina. 🟢

### B. Giro e curva
1. Fase `faturamento`: soma quantidades das NFs dos últimos 4 meses (sem canceladas) na área de passagem. 🟢
2. Fase `pendentes`: soma pedidos de venda dos últimos 6 meses não faturados nem cancelados. 🟢
3. Fase `finalizando`: lê a área de passagem e o cache, calcula a curva ABC (80 %/95 %), média mensal e mínimo calculado, grava `omie_sales_velocity` em lotes de 500 e apaga o que sobrou. 🟢

### C. Pedidos em aberto e histórico
1. Pedidos: pagina `PesquisarPedCompra` com os quatro filtros de "em trânsito", agrega por produto, grava em lotes de 500 e apaga o que não foi atualizado. 🟢 (`:60-175`)
2. Histórico: grava página a página (idempotente), guarda a próxima página em `settings`, e ao final recalcula os lotes sugeridos. 🟡

### D. Tela e envio
1. A tela chama `listOmiePurchaseSuggestionsClient` (view com RLS) e guarda itens e datas. 🟢
2. Filtros, ordenação e totais em memória; lista virtualizada. 🟢
3. O comprador revisa o lote (`SugestaoCell`) → `salvarLoteConfigClient` → recarrega. 🟢
4. Seleciona linhas → diálogo com itens a enviar e ignorados → `criarRequisicaoCompraOmieClient`. 🟢
5. No servidor: por item, `ConsultarProduto` (pausa 350 ms); válidos entram, inválidos viram erro; `IncluirReq` cria 1 requisição. 🟢
6. A tela mostra toast de sucesso ou aviso com os códigos com erro, fecha o diálogo e recarrega. 🟢

### E. Consultas ao vivo (M1 e aprovação)
1. M1 chama `validateOmieProductClient`, `getOmieStockPositionClient` e `validateOmieOrderClient` (`products.tsx:503-615`); a aprovação chama `getOmieProductCostClient` (`approval.tsx:738`). 🟢
2. Cada chamada vai ao Omie com repetição por limite de consumo (até 4 tentativas). 🟢

## Fluxos Alternativos

- **Limite de consumo do Omie:** até 4 tentativas (ao vivo, espera 1,5 s × n) ou 6 (Edge, 3 s × n); depois, erro `Omie: …`. 🟢
- **Chamadas simultâneas do mesmo método:** erro do Omie tratado como "ocupado" nas Edge Functions. 🟢
- **Ciclo travado:** cursor com mais de 30 (estoque) ou 60 min (giro) é descartado e reinicia. 🟢
- **Invocação sem tempo suficiente:** retoma por autochamada; falha na autochamada só vai para `console.error`, e o ciclo fica parado até o próximo agendamento (ou até ser considerado travado). 🟢 (`sync-omie-stock/index.ts:184-188`)
- **Produto inexistente ou inativo no envio:** vai para `itensComErro`; nenhum válido gera erro geral. 🟢
- **Omie fora do ar ou resposta não JSON:** `resp.json()` lança; sem tratamento específico. 🟡
- **Falha na leitura da view:** mensagem de erro na tela, lista vazia. 🟢
- **Falha ao salvar lote (RLS ou rede):** mensagem no popover. 🟢
- **Produto sem pedido em aberto:** coluna "Aguardando entrega" mostra "—". 🟢
- **Mais de 100 páginas na lista ao vivo:** corta em silêncio. 🟢

## Dependências

- API REST do Omie (`app.omie.com.br/api/v1`), com `OMIE_APP_KEY` e `OMIE_APP_SECRET` (`getOmieEnv` no app; `Deno.env` nas funções). 🟢
- `@/lib/supabase-rest` (leitura do fornecedor pela chave de serviço), `@/lib/supabase-browser` (leituras e `upsert` com RLS). 🟢
- `@/lib/html-entities` (`decodeHtmlEntitiesDeep`). 🟢
- Supabase: `pg_cron`, `pg_net`, Edge Functions (Deno, `std@0.168.0`, `supabase-js@2` por `esm.sh`), variáveis `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_ANON_KEY`. 🟢
- `@tanstack/react-virtual` (lista virtualizada), `sonner`, componentes de UI. 🟢
- Consumidores: `routes/products.tsx` (M1), `routes/approval.tsx` (custo e fornecedor), `routes/__tests__/m1-products.test.tsx` (simulado). 🟢
- Papéis: `user_roles` para a RLS do lote. 🟢

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Cache local do Omie para a tela, em vez de consulta ao vivo | `013:1-4`; `client.ts` | 🟢 |
| Sincronização em ciclos retomáveis com cursor e autochamada, por causa do limite de ~150 s e do limite do Omie | `sync-omie-stock/index.ts:16-27`, `:174-194` | 🟢 |
| Área de passagem + limpeza no fim do ciclo (troca "atômica" do cache) | `:72`, `:153-157` | 🟢 |
| Sugestão calculada **no banco** (view), não no navegador | `database/021:61-146` | 🟢 |
| Cobertura de 90 dias + prazo de entrega, só para curva A/B/C | `021:78-83` | 🟢 |
| Arredondamento sempre para cima ("sobra custa, falta para a produção") | `020:6-11` | 🟢 |
| Lote só vale depois de confirmado pelo comprador; sugestão do histórico só com recorrência ≥ 2 | `020:13-19`; `021:20-25` | 🟢 |
| Corte de 6 meses para pedido de compra vencido ("pedido não baixado") | `018:1-10` | 🟢 |
| Duas camadas de leitura: cache (tela) e ao vivo (um produto por vez, sem esbarrar no limite) | `api.ts:160-162` | 🟢 |
| Requisição de compra única com todos os itens, categoria e preço fixos | `api.ts:349-378` | 🟢 |
| Pausas fixas entre chamadas em vez de fila ou controle de taxa | `api.ts:210`, `:283` | 🟢 |
| Paginação manual contra o corte de 1000 linhas do PostgREST | `client.ts:12-34`; `sync-omie-sales-velocity/index.ts:184-199` | 🟢 |
| `cmc` zero tratado como "sem custo" | `api.ts:190-194` | 🟢 |
| Chave pública do Supabase como credencial do agendador | `013`, `019`, `022` | 🟢 |

## Estado Interno

- **Servidor (app):** nenhum; cada chamada vai ao Omie. 🟢
- **Edge Functions:** estado nos cursores (`omie_sync_cursor`, `omie_velocity_cursor`: `phase`, `next_pagina`, `total_paginas`, `started_at`) e em `settings` (histórico). Sem trava de concorrência. 🟢
- **Tela:** itens, datas, carga, erro, busca (com atraso), filtros de cor, curva e "comprado", ordenação, seleção (conjunto de códigos), diálogo de envio. 🟢
- **Banco:** cache, velocidade, pendentes, lote e histórico (ver tabela acima). 🟢

## Observabilidade

- `console.error` nas Edge Functions (erro geral e falha da autochamada); resposta JSON com `phase` e `next_pagina`. 🟢
- A tela mostra as datas da última sincronização de estoque e de giro; **sem alerta** de defasagem. 🟢
- Sem registro de execução das sincronizações (início, fim, erros, quantidade) nem de quem enviou requisições ao Omie. 🟢

## Riscos e Lacunas

- 🔴 Server functions do Omie sem autenticação e sem papel, incluindo a criação de requisição de compra.
- 🔴 Envio sem idempotência, sem registro e com papel só na tela.
- 🔴 Edge Functions chamáveis com a chave pública; sem trava de concorrência; chave e URL em migrações.
- 🔴 Sem alerta de dado velho; falha da autochamada deixa o ciclo parado.
- 🔴 Agendamento de giro/curva e criação da tabela `omie_purchase_order_history` não encontrados em `database/*.sql` (possível aplicação direta no banco, como a migração 021 admite ter feito "via MCP").
- 🟡 `listOmieActiveStock` e `listOmieStockFromCacheClient` sem uso aparente.
- 🟡 Curva por unidades; corte de 6 meses fixo; categoria e preço fixos na requisição.
- 🟡 Chamadas ao Omie sem tempo limite; resposta não JSON não tratada.
- 🟡 Fuso do servidor nas datas de consulta e da sugestão.
- 🔴 `estoque-omie.tsx:620-811`, histórico e pedidos em aberto lidos em parte; cálculo da moda não confirmado.
