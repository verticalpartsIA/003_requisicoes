# estoque-omie, Tarefas de Implementação

> Sequência executável para reimplementar a unit Estoque Omie (consultas ao vivo, cache, sugestão de compra, tela `/estoque-omie` e Edge Functions de sincronização) a partir do legado.
> Referências: `requirements.md` (RN/RF) e `design.md` desta pasta.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.
> Tarefas marcadas **(correção)** ou **(melhoria)** não reproduzem o legado: tratam um risco registrado e dependem de decisão.

## Pré-requisitos

- [ ] Credenciais do Omie (`OMIE_APP_KEY`, `OMIE_APP_SECRET`) no ambiente do app (`getOmieEnv`) e nas Edge Functions. 🟢
- [ ] Supabase com `pg_cron`, `pg_net`, Edge Functions e as variáveis `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_ANON_KEY`. 🟢
- [ ] Tabelas `omie_stock_cache` (com `cmc`, `lead_time_dias`, `unidade`), `omie_sales_velocity`, `omie_purchase_pending`, `omie_purchase_lot_config`, `omie_purchase_order_history`, cursores e áreas de passagem. 🟡 (a de histórico não tem criação no repositório, ver T-24)
- [ ] Views `omie_purchase_pending_valid` e `omie_purchase_suggestions` (versão 021), com `grant select` a `authenticated`. 🟢
- [ ] `lib/html-entities`, `lib/supabase-rest`, `lib/supabase-browser`, `lib/server-auth`. 🟢
- [ ] `user_roles` com `admin`, `comprador`, `almoxarife` (RLS do lote). 🟢

## Tarefas

### Banco

- [ ] T-01, Criar `omie_stock_cache` (código, descrição, físico, reservado, disponível, mínimo, CMC, prazo, unidade, data), com RLS de leitura para `authenticated`.
  - Origem no legado: `database/013:9-28`, `014:20-24`, `020:29`
  - Critério de pronto: leitura por usuário logado; sem escrita pelo navegador.
  - Confiança: 🟢

- [ ] T-02, Criar `omie_sales_velocity`, `omie_purchase_pending`, cursores (`omie_sync_cursor`, `omie_velocity_cursor`, linha única) e áreas de passagem, com RLS ligada.
  - Origem: `014:27-70`, `:152-168`, `017`
  - Critério de pronto: cursor aceita só `id = true`; tabelas sem escrita por usuário comum.
  - Confiança: 🟡 (014 e 017 lidos por termos)

- [ ] T-03, Criar `omie_purchase_lot_config` (múltiplo, lote mínimo, `confirmado`, sugeridos, histórico total e moda, autor) com RLS: leitura a autenticados, escrita a `admin`, `comprador`, `almoxarife`.
  - Origem: `020:34-73`, `021:32-39`
  - Critério de pronto: outro papel recebe erro ao gravar.
  - Confiança: 🟢

- [ ] T-04, Criar a view `omie_purchase_pending_valid` (corte de 6 meses sobre a previsão; sem previsão entra).
  - Origem: `018:10-33`
  - Critério de pronto: pedido com previsão vencida há mais de 6 meses fica fora de `qtd_aguardando`, `proxima_previsao` e `pedidos`.
  - Confiança: 🟢

- [ ] T-05, Criar a view `omie_purchase_suggestions` (versão 021): mínimo efetivo (cobertura 90 dias + prazo para A/B/C com venda), necessidade bruta, sugestão com lote confirmado, `lote_pendente_revisao`, datas.
  - Origem: `021:61-146`
  - Critério de pronto: casos de aceitação do `requirements.md` (mínimo 120; sugestão 700); tudo arredondado para cima.
  - Confiança: 🟢

- [ ] T-06, Agendar as sincronizações por `pg_cron` + `pg_net`: estoque (`0 11-21 * * 1-5`), pedidos em aberto (`30 12 * * *`), histórico (`0 6 * * 0`) e **giro/curva (9h00 BRT, não localizado no legado)**.
  - Origem: `013:31-43`, `019`, `022`
  - Critério de pronto: quatro agendamentos ativos; credencial lida de um segredo, não do SQL.
  - Confiança: 🟡 (giro sem origem; ver T-23 e T-27)

### Servidor: consultas ao vivo

- [ ] T-07, Criar `omiePost` (POST ao Omie, repetição por "consumo redundante" até 4 vezes com espera 1,5 s × n, erro `Omie: …`, decodificação de entidades HTML).
  - Origem: `src/features/omie/api.ts:7-38`
  - Critério de pronto: a 4ª falha lança erro; texto com `&quot;` sai decodificado.
  - Confiança: 🟢

- [ ] T-08, `validateOmieOrder`: consultar pedido e vendedor, devolver número, nome e quantidade de itens, com os dois erros do legado.
  - Origem: `api.ts:40-69`
  - Critério de pronto: sem vendedor: "Vendedor não identificado neste pedido."
  - Confiança: 🟢

- [ ] T-09, `validateOmieProduct`: devolver código e descrição ou "Produto não encontrado no Omie."
  - Origem: `api.ts:71-90`
  - Critério de pronto: produto inexistente falha; inativo passa (como no legado, ver T-26).
  - Confiança: 🟢

- [ ] T-10, `getOmieStockPosition`: recusar produto inativo, consultar posição de hoje, disponível = físico − reservado, `quantidadeMaxima = max(0, mínimo − disponível)`.
  - Origem: `api.ts:92-143`
  - Critério de pronto: campos ausentes valem 0; inativo falha com "Este produto está inativo no Omie."
  - Confiança: 🟢

- [ ] T-11, `getOmieProductCost`: custo médio (`0` vira `null`) e fornecedor do último pedido pendente da view.
  - Origem: `api.ts:145-197`
  - Critério de pronto: `cmc = 0` devolve `null`; sem pedido em aberto, fornecedor `null`.
  - Confiança: 🟢

- [ ] T-12, `listOmieActiveStock` (GET): paginar produtos e posições (200, pausa 400 ms, máx. 100 páginas), manter só ativos, ordenar por descrição.
  - Origem: `api.ts:199-281`
  - Critério de pronto: inativos fora; ordem `pt-BR`. **Sem uso no legado: decidir se entra (T-26).**
  - Confiança: 🟡

- [ ] T-13, `criarRequisicaoCompraOmie`: validar entrada (1–200 itens), resolver cada produto (pausa 350 ms), separar válidos e erros, criar 1 requisição (categoria `2.01.01`, código interno `VP-EST-<tempo>`, preço 0, observações fixas) e devolver código, quantidade e erros.
  - Origem: `api.ts:283-378`
  - Critério de pronto: inativo vai para `itensComErro`; nenhum válido gera erro geral.
  - Confiança: 🟢

### Servidor: Edge Functions

- [ ] T-14, `sync-omie-stock`: ciclo retomável (cursor, fases `produtos` e `posestoque`, 100 por página, orçamento de 100 s, autochamada `?continue=1`, ciclo travado após 30 min), `upsert` no cache, limpeza do que não foi atualizado e da área de passagem.
  - Origem: `supabase/functions/sync-omie-stock/index.ts`
  - Critério de pronto: ciclo interrompido retoma da página certa; produto inativo some do cache ao fim.
  - Confiança: 🟢

- [ ] T-15, `sync-omie-sales-velocity`: fases `faturamento` (NFs de 4 meses, sem canceladas), `pendentes` (pedidos de 6 meses não faturados nem cancelados) e `finalizando` (curva A ≤ 80 %, B ≤ 95 %, C; D sem venda; média mensal; mínimo calculado D = 2/1 por CMC ≤ 2500, demais média × 3).
  - Origem: `sync-omie-sales-velocity/index.ts:28-264`
  - Critério de pronto: curva só entre quem vendeu; limpeza do que não foi atualizado.
  - Confiança: 🟢

- [ ] T-16, `sync-omie-purchase-orders`: paginar `PesquisarPedCompra` (quatro filtros "em trânsito", até 500 páginas), agregar `quantidade − recebida` por produto com lista de pedidos e menor previsão, gravar em lotes de 500 e apagar o que não foi atualizado.
  - Origem: `sync-omie-purchase-orders/index.ts:26-175`
  - Critério de pronto: item totalmente recebido não conta; falha no meio não apaga nada.
  - Confiança: 🟡 (lido em parte)

- [ ] T-17, `sync-omie-purchase-history`: gravar o histórico página a página (idempotente por produto, pedido e quantidade), retomar pela próxima página em `settings` e recalcular `sugerido_*` só com moda ≥ 2 pedidos, preenchendo `historico_total_pedidos` e `historico_moda_frequencia`.
  - Origem: `sync-omie-purchase-history/index.ts`; `021:20-59`
  - Critério de pronto: 350 de 1813 produtos na análise de referência mantêm sugestão; os demais ficam sem.
  - Confiança: 🟡 (cálculo não lido)

### Cliente e tela

- [ ] T-18, Clientes: envoltórios das server functions; `fetchAllRows` (páginas de 1000); `listOmiePurchaseSuggestionsClient` (26 campos, padrões `curva`, `coberturaDias` 90, datas mais recentes); `salvarLoteConfigClient` (`upsert` por código, `confirmado = true`).
  - Origem: `src/features/omie/client.ts`
  - Critério de pronto: leitura de mais de 1000 linhas completa; falha lança erro do banco.
  - Confiança: 🟢

- [ ] T-19, Rota `/estoque-omie` com carga, erro, botão "Atualizar", datas "Estoque" e "Giro/Curva", busca com atraso de 250 ms e filtros (cor, curva, comprado).
  - Origem: `src/routes/estoque-omie.tsx:26-34`, `:359-440`, `:539-619`
  - Critério de pronto: filtros combinam; erro de carga aparece na tela.
  - Confiança: 🟢

- [ ] T-20, Lista virtualizada (45 px), ordenação por sete colunas, cores de linha (vermelha, amarela, branca), `CurvaBadge`, totais dos filtrados, seleção (individual e "todos os filtrados").
  - Origem: `estoque-omie.tsx:46-111`, `:413-505`, `:620-811`
  - Critério de pronto: totais mudam com o filtro; cabeçalho mostra a seta de ordem.
  - Confiança: 🟡 (`:620-811` lido em parte)

- [ ] T-21, `SugestaoCell`: mostrar a sugestão, bolinha laranja quando há revisão pendente com sugestão > 0, editar lote só para `admin`, `comprador`, `almoxarife`, validar números ≥ 0, mensagens do histórico (com e sem recorrência), confirmar e recarregar.
  - Origem: `estoque-omie.tsx:113-210`
  - Critério de pronto: valor negativo mostra "Valores inválidos."; campos vazios viram nulos.
  - Confiança: 🟢

- [ ] T-22, `AguardandoEntregaCell` (próxima previsão e popover com pedidos) e `EnviarRequisicaoDialog` (itens a enviar, ignorados, confirmação, resultado por `toast`, recarga).
  - Origem: `estoque-omie.tsx:212-357`
  - Critério de pronto: sugestão zero é ignorada; erros por item aparecem no aviso.
  - Confiança: 🟢

## Tarefas de Teste

- [ ] TT-01, Banco: casos da view (mínimo efetivo, necessidade, múltiplo e lote mínimo, lote não confirmado, corte de 6 meses). 🟡 (não existe no legado)
- [ ] TT-02, `omiePost`: repetição por limite, erro final, decodificação de entidades. 🟡
- [ ] TT-03, `getOmieProductCost`: `cmc` zero e sem fornecedor. 🟡
- [ ] TT-04, `criarRequisicaoCompraOmie`: válidos, inativos, nenhum válido, 200 itens. 🟡
- [ ] TT-05, Edge Functions: retomada de ciclo, ciclo travado, limpeza ao fim, curva ABC (limites 80/95). 🟡
- [ ] TT-06, Tela: cores, filtros, seleção, envio, bolinha laranja, papel. 🟡
- [ ] TT-07, `fetchAllRows` com 2 500 linhas. 🟡

## Correções e melhorias (dependem de decisão)

- [ ] T-23 **(correção, prioritária)**, **Exigir `verifyAccessToken` e papel** (`admin`, `comprador`, `almoxarife`) em todas as server functions do Omie; no mínimo no envio da requisição de compra. Passar o token do cliente como nas demais features.
  - Origem: RN-01, RN-03; `api.ts:40-378`
  - Critério de pronto: chamada sem token ou com papel indevido é recusada; M1 e aprovação continuam funcionando (papéis de quem preenche o M1: `solicitante`).
  - Confiança: 🟡 · decisão: papéis por função (validação de produto no M1 deve valer para solicitantes; envio de compra só compradores).

- [ ] T-24 **(correção, prioritária)**, Tornar o envio seguro e rastreável: guardar cada envio (quem, quando, itens, código devolvido), trava contra duplo clique e contra reenvio dos mesmos itens em curto prazo, código interno determinístico por lote, e tratar a falha após `IncluirReq` (consultar antes de repetir).
  - Origem: RN-19, RN-20; `api.ts:358-371`
  - Critério de pronto: dois envios idênticos seguidos geram 1 requisição ou pedem confirmação; envio fica registrado.
  - Confiança: 🟡 · decisão: tabela de registro (nova migração) e janela de bloqueio.

- [ ] T-25 **(correção, prioritária)**, Proteger as Edge Functions: exigir segredo próprio do agendador (cabeçalho validado), tirar URL e token das migrações (usar segredo do banco/Vault) e adicionar trava de concorrência por ciclo (linha de trava com tempo).
  - Origem: RN-05, RN-28; `database/013`, `019`, `022`; `getOrResetCursor`
  - Critério de pronto: chamada só com a chave pública é recusada; duas invocações simultâneas não processam a mesma página.
  - Confiança: 🟡 · decisão: como guardar o segredo no `pg_cron`.

- [ ] T-26 **(correção)**, Decidir e alinhar o tratamento de produto inativo (`validateOmieProduct` aceita, as demais recusam) e remover o que não tem uso (`listOmieActiveStock`, `listOmieStockFromCacheClient`) ou documentá-los.
  - Origem: RN-10, RN-13; `api.ts:71-90`, `:212-281`; `client.ts:44`, `:70`
  - Critério de pronto: regra única de inativo; sem código morto.
  - Confiança: 🟡

- [ ] T-27 **(correção)**, Registrar no repositório o que está só no banco: o agendamento do giro/curva e a criação de `omie_purchase_order_history` (e do `settings` usado), em migrações.
  - Origem: RN-21; lacuna 5 do `requirements.md`; `design.md` (Banco)
  - Critério de pronto: banco novo reproduz o ambiente apenas com as migrações.
  - Confiança: 🔴 · decisão: extrair o estado real do banco (`sb_list_migrations`/dump) antes de escrever.

- [ ] T-28 **(correção)**, Alertar dado velho: mostrar na tela aviso quando a última sincronização passa de um limite (por exemplo, 3 h em horário útil ou 36 h) e registrar execução das funções (início, fim, erros, quantidade).
  - Origem: RN-39; `estoque-omie.tsx:526-535`; `design.md` (Observabilidade)
  - Critério de pronto: sincronização parada gera aviso visível; falha da autochamada aparece num registro.
  - Confiança: 🟡

- [ ] T-29 **(correção)**, Tempo limite e tratamento de resposta não JSON nas chamadas ao Omie (app e Edge), e aviso quando a listagem ao vivo passa de 100 páginas.
  - Origem: RN-07, RN-14; `api.ts:21-26`, `:209`
  - Critério de pronto: chamada travada falha após o limite; página 101 gera erro, não corte silencioso.
  - Confiança: 🟢

- [ ] T-30 **(melhoria)**, Seleção só dos itens visíveis (limpar a seleção ao filtrar, ou mostrar contagem "N fora do filtro") e confirmação mostrando o total.
  - Origem: RN-38; `estoque-omie.tsx:440-481`
  - Critério de pronto: o envio nunca inclui item que o usuário não vê sem aviso.
  - Confiança: 🟡

- [ ] T-31 **(melhoria)**, Lote: não gravar `confirmado = true` com os dois campos vazios sem confirmação explícita; gravar `updated_by` no servidor (ou por gatilho) a partir do token.
  - Origem: RN-40; `client.ts:247-261`
  - Critério de pronto: autor não vem do cliente.
  - Confiança: 🟡

- [ ] T-32 **(melhoria)**, Curva ABC por **valor** (quantidade × custo) ou por família de unidade; tornar parâmetros (4 e 6 meses, 80/95 %, 2.500, 90 dias, 6 meses de corte, categoria `2.01.01`) configuráveis em tabela.
  - Origem: RN-25, RN-29, RN-30, RN-34; constantes em `sync-omie-sales-velocity/index.ts:28-37`; `021:81`; `018`; `api.ts:360`
  - Critério de pronto: mudar um parâmetro não exige novo deploy.
  - Confiança: 🔴 · decisão de negócio (compras).

- [ ] T-33 **(melhoria)**, Datas em fuso fixo (Brasília) nas consultas e na data da sugestão, e atualização otimista após o envio (marcar os itens como "requisitados" até a próxima sincronização).
  - Origem: RN-41; `api.ts:123-124`, `:349-350`
  - Critério de pronto: resultado igual com o servidor em qualquer fuso; item enviado não volta como "vermelho" na hora.
  - Confiança: 🟡

## Ordem sugerida

1. Banco T-01 a T-05, depois T-06 (sem o giro até T-27).
2. Consultas ao vivo T-07 a T-13; Edge Functions T-14 a T-17 (T-14 antes de T-15, que lê o cache).
3. Cliente e tela T-18 a T-22, depois de T-05.
4. Testes junto de cada bloco (TT-01 depois de T-05).
5. Correções: **T-23, T-24 e T-25 primeiro**. T-23 muda a assinatura das funções (passar o token), então fazer junto com `m1` (`products.tsx`) e `aprovacao` (`approval.tsx`). T-27 antes de qualquer banco novo. T-28 e T-29 em seguida.
6. T-30 a T-33 por último; T-32 só depois de a regra ser decidida.

## Decisões pendentes que bloqueiam tarefas

| Decisão | Bloqueia | Quem decide |
|---------|----------|-------------|
| Papéis por função do Omie (M1, aprovação, envio) | T-23 | Compras / admin |
| Registro de envios e janela anti-duplicidade | T-24 | Compras / arquitetura |
| Onde guardar o segredo do agendador | T-25 | Infraestrutura |
| Estado real do banco (giro agendado? tabela do histórico?) | T-06, T-27 | Quem opera o Supabase |
| Regra de produto inativo | T-26 | Compras |
| Limite de "dado velho" | T-28 | Compras |
| Critério da curva e parâmetros configuráveis | T-32 | Compras |

## Lacunas Pendentes (🔴)

- Agendamento de giro/curva e criação de `omie_purchase_order_history`/`settings` não estão em `database/*.sql`. Bloqueiam T-06 e T-27.
- Cálculo da moda em `sync-omie-purchase-history` e a primeira parte de `sync-omie-purchase-orders` lidos em parte. Afetam T-16 e T-17.
- `estoque-omie.tsx:620-811` lido em parte (tabela e rodapé). Afeta T-20.
- `database/014` e `017` lidos por termos; a definição completa de `omie_purchase_pending` não foi vista.
- `verify_jwt` das Edge Functions não confirmado (sem `config.toml`). Afeta o risco real de T-25.
- Alcance externo das server functions sem autenticação não foi testado. Afeta a gravidade de T-23.

## Decisões da Revisão (2026-11-29)

> Tarefas decididas na Revisão (`questions.md`). Não reproduzem o legado: tratam riscos confirmados pelo usuário.

- [ ] TR-01 **(correção, P1)** — Verificar token e papel nas 6 funções do Omie; `criarRequisicaoCompraOmie` só para `comprador` e `admin`.
  - Origem: decisão do usuário em `questions.md` (P1); ver `requirements.md` desta pasta.
  - Critério de pronto: comportamento novo coberto por teste; sem regressão nos critérios de aceitação existentes.
  - Confiança: 🟢 (decisão do usuário)
