# Changelog

Histórico do que foi feito no VPRequisições, mais recente no topo. Uma
linha por entrega — para o contexto completo (logs, causa raiz, decisões),
os fixes/features mais investigativos linkam para um relatório em
`docs/reports/`.

## 2026-12-13

- feat(whatsapp): textos de aprovação revistos com o Gelson. Comprador: "✅ Compra aprovada — ticket *X*" com solicitante e a lista dos itens aprovados (código, descrição, quantidade, fornecedor; lidos de `approval_items` da última aprovação) — ele recebe muitas aprovações e precisa saber qual é. Requisitante: "Seu pedido *X* foi aprovado. ✅" / "aprovado *parcialmente*" / "reprovado", sem "pelo financeiro" (não é só o financeiro que aprova); "aguardando aprovação" no lugar de "aprovação financeira". Correção de preço não avisa mais o requisitante (fica entre comprador e aprovador).
- fix(whatsapp): lembretes de ciência/aprovação e aviso de prazo vencido ao requisitante não saem mais em feriado (pedido do Gelson). `database/042_feriados_lembretes.sql`: tabela `public.feriados` (semeada com as 39 datas 2026–2028 do `calendario_feriados` do VP HUB, mesma fonte do gi-avisos: `ativo` e `bloqueia_envio`) e `public.feriados_sincronizar(jsonb)` (só service_role; lista vazia ou inválida não apaga nada); `pending_reminders_check` e `sla_check_and_notify` retornam em feriado — o que vencer no feriado sai às 8h do próximo dia útil. O serviço `vpreq-lembretes` (VPS) relê o HUB na partida e a cada 6h e atualiza a cópia; se falhar, vale a última. As metas de prazo (horas) não mudam.
- chore(dados): "Tem compra aprovada" passa a ir só para quem compra no VPRequisições (Andreia/Talita — mesmo WhatsApp): removido o papel `comprador` de dois administradores (decisão do Gelson; acesso inalterado, admin vê tudo). Feito direto no banco, sem migração.

## 2026-12-07

- fix(whatsapp): os lembretes da `040` nunca chegaram — o banco do Supabase não alcança a Evolution do VPS (toda chamada do `pg_net` esgota o tempo de conexão, nenhum pedido chega ao VPS) e a 040 gravava `sent` sem olhar a resposta (11 "enviados" de 04 a 07/12, nenhum entregue). `database/041_lembrete_fila_vps.sql`: o banco continua decidindo quem lembrar e quando, mas grava em `whatsapp_outbox`; o serviço `vpreq-lembretes` no VPS pega a fila a cada minuto (`outbox_claim`), envia pela Evolution local e devolve o resultado (`outbox_result`), que grava o log com o status real (`sent` + `http_status` ou `error` + `error_detail`); até 3 tentativas; o que passa de 2h na fila expira. Os 11 registros antigos viram `error` e a contagem de lembretes recomeça. O aviso de SLA ao requisitante (035), que tinha o mesmo defeito, passa pela mesma fila, sem a chave da Evolution embutida na função, e agora só envia seg–sex 8h–18h (o cron de 4/4h também rodava às 21h, 1h e 5h).

## 2026-12-04

- perf(pdf): a geração do PDF esperava 300 ms fixos "para as imagens carregarem" mesmo sem imagem (≈ metade do tempo de um PDF só de texto). Agora `waitForImages` retorna na hora sem `<img>` pendente e, com imagens, espera o `load`/`error` de cada uma (teto 3 s). Medido em Chromium headless: 547 → ~230 ms (1 item), 583 → ~275 ms (15 itens); com imagem lenta, igual a antes.
- fix(cotação,M1): M1 com **1 item** e quantidade > 1 gravava o preço digitado como total (M1-000340: 10 × R$ 34,99 → R$ 34,99). O fix de 21/09 só cobria 2+ itens; o fluxo padrão agora também usa "Valor unitário" × quantidade (`src/lib/quote-total.ts`, testado) — [relatório](docs/reports/2026-12-04-m1-item-unico-total-nao-multiplicava.md)
- fix(auth): a tela de login própria deixou de aparecer em produção — quem chega sem sessão (acesso direto, sessão expirada, logout, `/login`) vai para o portal `vpsistema.com`; o destino de um deep-link (ex.: `/approval?req=` do WhatsApp) é guardado por 30 min e reaberto quando o SSO devolve o usuário à raiz; link de SSO com erro mostra aviso em vez de redirecionar sozinho. O formulário de e-mail/senha continua só em desenvolvimento. `/aprovar/<token>` e `/pedido-comando/<token>` seguem públicos.
- feat(whatsapp): lembrete de ciência e aprovação paradas (`database/040_lembrete_ciencia_aprovacao.sql`, pg_cron a cada 15 min). Pedido do Gelson: o gestor/aprovador lê o aviso e esquece (30 dias: 22 de 63 ciências e 27 de 44 aprovações passaram de 4h). Com 4h parada na etapa GESTOR ou APROVAÇÃO, reenvia a quem decide (mesma regra de destinatário das telas; aprovador ganha link novo de 1 toque, 24h); repete a cada 4h, no máximo 3; só seg–sex 8h–18h; pendências com mais de 7 dias ficam de fora. Chave da Evolution lida do Vault (`evolution_apikey`). Log: `LEMBRETE_CIENCIA`/`LEMBRETE_APROVACAO`.
- feat(compra): cada fornecedor com o seu preço — ao mover ou alocar o saldo de um item para outro pedido, o preço unitário passa a ser o que o fornecedor de destino cotou para aquele item (antes levava o preço do fornecedor de origem). Ex.: 10 rolos = 4 × R$ 5,00 + 6 × R$ 6,00 = R$ 56,00. Compra acima do aprovado continua bloqueada.
- fix(compra): quantidade fracionária dividida entre fornecedores (0,3 − 0,1 = 0,19999…) era recusada pela `confirm_purchase_orders` por comparação exata; o payload agora arredonda a 6 casas (achado do Codex no PR 139, sem mudar a migração).

## 2026-12-01

- fix(cotação): não era possível salvar 2º/3º fornecedor (M1-000317, M1-000309 — "Campo obrigatório não preenchido"). `syncSuppliers` misturava linhas com `id` (já salvas) e sem `id` (novas) no mesmo `upsert` em lote; o PostgREST enviava `id: null` para as novas → NOT NULL. Agora linhas existentes vão por `upsert` e as novas por `insert`.

## 2026-11-11

- fix(erro-genérico): causa raiz do "Algo deu errado" ao salvar (Talita, M1 `?edit=`): `NotFoundError: Failed to execute 'removeChild'` — o Edge estava traduzindo a página (o HTML declarava `lang="en"`) e o React perdeu os nós ao fechar o diálogo. Agora `<html lang="pt-BR" translate="no">` + `<meta name="google" content="notranslate">`.

- fix(erro-genérico): relato da Talita — ao salvar uma cotação aparecia "Algo deu errado" e só o reload resolvia. A causa exata não é reproduzível por leitura do código (nenhum erro de render determinístico no fluxo de salvar de `/quoting` e `/products`), então a tela de erro passou a (1) mostrar o detalhe técnico e registrar `[route-error]` no console em produção (antes a mensagem só aparecia em DEV), (2) recarregar sozinha, no máx. 1x/30s, quando o erro é de bundle desatualizado (import dinâmico que falhou após deploy sobrescrever `/assets/`) e (3) fazer o "Tentar novamente" recarregar nesse caso. Pedir à usuária o "Detalhe técnico" se voltar a ocorrer.

## 2026-10-22

- ops: migração `039` aplicada em produção e conferida (2 tabelas com RLS, 4 políticas, função `confirm_purchase_orders` sem acesso para `anon`, 3 gatilhos, grafia `CONCLUÍDO` correta); nenhum dado existente alterado.

## 2026-10-15

- feat(compra): **fase 2** do [desenho multi-fornecedor](docs/reports/2026-10-15-desenho-compra-multi-fornecedor.md) — no M1 com 2+ itens, a tela de Compra monta um **pedido por fornecedor** (nº do pedido, NF, pagamento, condição, entrega, frete, desconto e observações próprios), com sugestão a partir da cotação, mover item entre fornecedores, dividir quantidade e saldo "sem fornecedor"; confirma pela função atômica `confirm_purchase_orders` (todo item aprovado 100% alocado, itens não passam do aprovado, senão corrigir preço na Cotação). `purchases` segue como resumo e a ação `PURCHASE_CONFIRMED` é mantida; PDF mostra um quadro por pedido. **Migração `039_purchase_orders.sql` aplicada em produção em 2026-10-22** (versão `20261022154820`; a tela detecta a tabela e só então oferece os pedidos por fornecedor). Testada em Postgres local (22 cenários), com 16 testes novos e numa **branch descartável do Supabase** (usuários autenticados simulados, RLS): o teste no banco real achou e corrigiu a grafia `'CONCLÍDO'` (o enum é `'CONCLUÍDO'`) e o formato de número da mensagem de erro.
- feat(cotação): fase 1 do [desenho de compra multi-fornecedor](docs/reports/2026-10-15-desenho-compra-multi-fornecedor.md) — a cotação M1 deixa de limitar a 3 fornecedores (adicionar/remover), e preço unitário muito fora das outras propostas do item (>3× a mediana) gera aviso na cotação (confirmação ao finalizar) e na aprovação rápida do WhatsApp, que agora também mostra item, quantidade e valor unitário de cada vencedor. Sem migração. Helper `price-outlier.ts` testado.
- docs: desenho da compra com vários fornecedores (pedidos de compra por fornecedor, cada um com pagamento e observações; cotação sem limite de 3; recebimento por pedido), com rascunho da migração 039 e das telas — **só proposta, nada implementado**. Origem: ticket M1-000221, reprovado por preço unitário suspeito. [Desenho](docs/reports/2026-10-15-desenho-compra-multi-fornecedor.md).
- feat(whatsapp): o solicitante passa a receber WhatsApp (`REQUISITANTE_DEVOLVIDO_INFO`) quando o comprador devolve a requisição na Cotação por falta de informação — antes o ticket ia para REJEITADO sem aviso nenhum. A mensagem traz o motivo e o link de Movimentações para corrigir e reenviar. Pendência levantada no [relatório](docs/reports/2026-10-15-links-whatsapp-ciencia-aprovacao.md).
- feat(whatsapp): link de aprovação rápida passa a valer **24 h** (era 4 h) e a página mostra data e hora do vencimento; nova migração `038` só atualiza a mensagem de erro do banco · fix(whatsapp): dois gatilhos que não avisavam ninguém — (1) correção de preço em Compra reabre a aprovação mas o aprovador não recebia o aviso/link, agora sai `APROVACAO_PENDENTE` com o novo total; (2) edição de requisição reprovada/devolvida volta para a Cotação e o cotador não recebia `COMPRADOR_COTAR`. Investigação completa (envio × leitura × uso dos links, auditoria dos gatilhos): [relatório](docs/reports/2026-10-15-links-whatsapp-ciencia-aprovacao.md).

## 2026-10-09

- feat(central-eventos): o aviso de SLA passa a ser publicado também na Central de Eventos (vpsistema.com/eventos) como `requisicao.sla_vencida`, **em modo sombra**: o WhatsApp do SLA (035) continua saindo exatamente como antes; a Central só registra e simula, para comparar durante 7 dias úteis antes de qualquer troca. `database/037_central_eventos_outbox.sql`: trigger em `sla_notifications` copia cada aviso para a caixa de saída `central_eventos_outbox` (nunca falha o job de SLA); `private.central_eventos_publicar()` (pg_cron, a cada minuto) assina (HMAC-SHA256 de `timestamp.corpo`) e envia via `pg_net` à API `eventos-ingest`, confere as respostas e tenta de novo com espera crescente (até 8 vezes; 400/401/403/404/413 são definitivos). O evento leva ticket, título, etapa, e-mail do requisitante e o resultado do envio legado; telefone não sai. **Desligada até configurar o segredo** (`select vault.create_secret('<segredo>', 'central_eventos_segredo')`, mesmo valor cadastrado na Central como `eventos_hmac_vprequisicoes`). Testada em branch descartável do Supabase com a função real da Central: evento entregue e gravado; chave com acento rejeitada com erro legível (corrigida no trigger).

## 2026-10-06

- feat(analytics): novo cartão "Aprovações por Nível" na aba Executivo de `/analytics` — quantas requisições o Nível 1, 2 e 3 aprovaram (e reprovaram) e o valor delas, com filtro de datas livre (De/Até + atalhos) e respeitando o filtro de módulo. Nível = `approval_level` (alçada exigida pelo valor); cada requisição conta uma vez, pela decisão mais recente no período; datas em horário de Brasília. Agregação em `src/features/analytics/approvals-by-level.ts` (testada) e função de servidor `getApprovalsByLevel`.
- security: removidos do código a chave e o segredo do Omie que estavam como valor padrão (`src/features/omie/api.ts` e as 4 Edge Functions `sync-omie-*`). Agora `OMIE_APP_KEY`/`OMIE_APP_SECRET` são obrigatórias e a ausência gera erro claro (`getOmieEnv()` em `src/lib/env.ts`). **Antes de publicar:** configurar as duas variáveis no painel Node.js da Hostinger e como secrets das Edge Functions; e rotacionar a chave no Omie, pois os valores antigos continuam no histórico do git.
- fix(auth/M1): dois achados do Codex no PR #126. (1) o `AuthProvider` marcava o usuário como carregado antes de perfil/papéis chegarem; uma falha de rede deixava a pessoa sem papéis até F5, pois os eventos seguintes eram ignorados — agora só marca após o sucesso e tenta de novo no próximo evento. (2) abrir `?edit=`/`?duplicate=` restaurava o rascunho antigo (`editingIdx`, campos do item), podendo sobrescrever item errado ou estourar índice — agora o rascunho não é restaurado nesses links e o item em edição é zerado ao carregar o ticket.
- fix(M1): removida a trava de quantidade na requisição de Estoque. O app limitava o pedido a `mínimo − disponível`, tratando o estoque mínimo como teto, mas no Omie ele é piso (nível de reposição) e não bloqueia nada — um item com mínimo 5 não podia ser pedido em 10. Agora o campo aceita qualquer quantidade; o "faltam X para o mínimo" virou só referência. Valores mostrados (físico/reservado/disponível/mínimo) conferidos com o Omie para VPER-1064n: batem.
- fix(auth): formulários/popups fechavam e perdiam o que foi digitado ao trocar de aba e voltar. O `supabase-js` reemite `SIGNED_IN`/`TOKEN_REFRESHED` ao voltar para a aba, e o `AuthProvider` ligava `isLoading` a cada evento, fazendo `__root.tsx` trocar o app inteiro pela tela de boot (desmontando a rota). Agora eventos do mesmo usuário só atualizam a sessão. Também passa a persistir em `sessionStorage` o item em edição do M1 (campos `draft*`, validações Omie/estoque). Ver `docs/reports/2026-10-06-formularios-perdem-estado-ao-trocar-aba.md`

## 2026-10-01

- fix(auth): SSO do portal vpsistema.com continuava quebrado após o fix anterior (PR #103) — aquele fix presumia que portal e VPRequisições usavam o mesmo projeto Supabase (são dois projetos diferentes, confirmado via API) e trocou o client para `@supabase/ssr`, cujo `flowType` padrão "pkce" ignora o `#access_token=` gerado pelo mecanismo de SSO que o portal já tinha (`sso-proxy` + `generateLink`/magiclink). Revertido para `createClient` simples com `flowType: "implicit"`. Ver `docs/reports/2026-10-01-sso-portal-flowtype-regressao.md`

## 2026-09-30

- feat(approval,whatsapp): aviso de aprovação pendente agora traz link de **aprovação com 1 toque** (`/aprovar/<token>`, página pública sem login) — token aleatório (só o hash SHA-256 no banco), exclusivo de cada aprovador, uso único, validade de 4h, alçada revalidada na decisão; decide o ticket inteiro (aprovar tudo/reprovar tudo com motivo), item a item segue no fluxo logado. `database/036_approval_quick_links.sql` (tabela sem policies + função `quick_decide_approval` só para service_role, já aplicada em produção e testada com rollback). Se o link não puder ser emitido, o aviso cai no link normal.
- fix(whatsapp): "solicitante:" saía em branco no aviso de aprovação (a finalização da cotação manda `requesterName: ""`) — o servidor agora resolve o nome direto da requisição quando vier vazio; `VPREQ_BASE_URL` com barra no final não gera mais `//` nos links.

## 2026-09-24

- feat(approval,whatsapp): links de WhatsApp de Ciência do Gestor e Aprovação por alçada (níveis 1/2/3) agora são deep-link — `/approval?req=<requisitionId>` abre direto o modal de decisão do item certo, sem precisar procurar na lista. Cobre quem decide pelo celular sem abrir o app primeiro. Se o item já foi decidido por outra pessoa antes do clique, mostra aviso em vez de tela vazia. Corrigido também o redirect de sessão expirada (`__root.tsx`/`login.tsx`) para preservar a querystring — antes perdia o `?req=...` e mandava pra lista genérica depois do login. Escopo intencionalmente restrito a Ciência/Aprovação; Cotação e Compra ficam de fora por decisão do usuário
- feat(whatsapp,sla): aviso automático de requisição vencida pro requisitante — `database/035_sla_breach_notifications.sql` roda via `pg_cron` a cada 4h, detecta tickets vencidos direto em SQL (mesma regra de metas por etapa do Monitor SLA/Analytics: `GESTOR` 24h, `COTAÇÃO` 72h, `APROVAÇÃO` 72h, `COMPRA` 48h, `RECEBIMENTO` 168h) e dispara WhatsApp via `pg_net`/Evolution API direto do Postgres, sem depender do app Node estar de pé. Repete a cada ~20h enquanto o ticket continuar vencido na mesma etapa (nova tabela `sla_notifications` evita duplicar aviso); ticket vencido há mais de 168h além da meta nunca entra (achamos 25 vencidos ao ligar em produção, alguns com 1000+h — não faz sentido avisar retroativamente de algo de meses atrás). Migração já aplicada em produção (`EVOLUTION_APIKEY` preenchida direto no banco, nunca commitada no arquivo)
- feat(whatsapp,receipt): novo estágio `EXPEDICAO_RECEBIMENTO` — toda vez que um recebimento é registrado em V5 (`receipt.tsx`), quem tiver o papel `expedicao` recebe aviso de WhatsApp com ticket, título, fornecedor e solicitante. Por decisão explícita, dispara para **toda** requisição recebida (não só entrega na empresa) — não há hoje um campo estruturado de local de entrega para diferenciar isso; `delivery_location` é texto livre por módulo
- feat(admin): novo papel `expedicao` (enum `database/034_expedicao_role.sql`, aplicado em produção), disponível em `/admin` para o admin designar quem recebe o aviso de chegada/expedição de produto
- feat(whatsapp,admin): novo papel `cotador`, separado de `comprador` — permite parametrizar quem recebe o gatilho de WhatsApp da etapa de Cotação (`COMPRADOR_COTAR`) independentemente de quem recebe o de Compra (`COMPRA_APROVADA`). A mesma pessoa pode ter os dois papéis; numa ausência (ex.: férias), basta trocar o papel em `/admin` para redirecionar o gatilho, sem mexer em código. RLS estendida em `database/033_cotador_role_rls.sql` (mesmo acesso do comprador às tabelas de cotação, sem estender a `purchases`/status de compra) e enum em `database/032_cotador_role.sql` — migrações já aplicadas em produção; testado atribuindo `cotador` à Andreia Oliveira (mantendo `comprador`)

## 2026-09-23

- feat(version-check): o botão "Atualizar agora" do aviso de nova versão agora limpa o cache deste site antes de recarregar — apaga o Cache Storage e service workers da origem e rebusca a página com `cache: "reload"`, com um aviso "Limpando o cache…" enquanto roda. Escopo restrito a vprequisicoes: não toca em cookies/localStorage/sessionStorage (login SSO via vpsistema.com) e, por isso, não usa `Clear-Site-Data` (alguns navegadores aplicam ao domínio registrável inteiro)
- feat(approval,whatsapp): reprovação parcial na Aprovação (V3) agora avisa o requisitante de quais itens ficaram de fora — nova etapa `REQUISITANTE_APROVADO_PARCIAL`, com a lista dos itens reprovados (`[código] descrição — qtd.`, até 15, o resto resumido), quantos seguiram para compra e o motivo. Antes ele recebia a mesma mensagem da aprovação total e só descobria no recebimento. Texto em `src/features/whatsapp/partial-approval.ts`
- feat(approval): aprovação em massa na decisão por item da Aprovação (V3) — M1 multi-itens e M2. Botões "Aprovar todos"/"Reprovar todos", seleção por caixinha com ação em lote, filtro por fornecedor, contador aprovados/reprovados/pendentes com valores e confirmação final com resumo. Motivo passa a ser obrigatório quando há item reprovado (vai ao requisitante). A gravação saiu do navegador (até ~30 chamadas HTTP sem transação — queda no meio deixava o ticket meio decidido) para a função `decide_approval_items` (`database/031_decide_approval_items_atomic.sql`, SECURITY INVOKER, respeita as policies de RLS existentes), que grava itens, aprovação, status e auditoria numa única transação. Migração 031 já aplicada em produção
- fix(omie,M1): descrições de produto vindas da Omie chegam com entidades HTML (`1/4"` → `1/4&quot;`) e eram gravadas cruas em `title`/`description`/`module_data` — apareciam como `&quot;` na tela, no PDF e na exportação. `omiePost` agora decodifica toda resposta da Omie (`src/lib/html-entities.ts`); registros já gravados (5 tickets M1) são limpos pela migração `database/030_decode_omie_html_entities.sql`, que precisa ser aplicada
- fix(movimentacoes): exportação CSV da auditoria não escapava campos — um título/descrição com `;`, aspas ou quebra de linha deslocava as colunas no Excel. Todas as linhas passam por `csvRow()` (`src/lib/csv.ts`), que envolve o campo em aspas e dobra aspas internas
- feat(movimentacoes,logs): exportação de auditoria (CSV/JSON) passa a incluir o código do produto (chave do ERP/Omie) ao lado do ticket — coluna "Codigo Produto" no CSV da lista filtrada e no CSV por ticket, e campo `codigos_produto` (array) no JSON. Tickets M1 com vários itens trazem os códigos separados por vírgula; módulos sem produto (M2-M7) ficam com "—". Os códigos vêm de `module_data.items[].product_code` (e do `product_code` da raiz no formato antigo), buscados em `getLogsOverview` via caminho JSON do PostgREST para não trazer o `module_data` inteiro

## 2026-09-21

- feat(freight,pdf): wizard M5 (Frete) reformulado com campos estruturados — Cliente/Projeto, Tipo de Carga (com lista de elevadores: modelo/capacidade/paradas/passageiros/caixas/peso/volume), Serviço de Transporte e Locação de Munck como toggles independentes (capacidade/comprimento do veículo, tonelagem/lança/tempo de uso do Munck) e checklist de Equipamento Adicional (paleteira, paleteira elétrica, cinta de elevação, ganchos, ajudante, outros) com quantidade/especificação — desenhado a partir do histórico de 8 tickets M5 reais e do procedimento oficial de cotação de transporte/Munck da área de Compras. De quebra, corrigido o bloco de PDF do M5 em `template.ts`, que só imprimia local de descarga e foto — origem, destino, veículo, cliente e nº do projeto nunca apareciam no documento gerado. Cotação fracionada por serviço (Transporte × Munck × Ajudantes com fornecedores diferentes e mínimo de 3 propostas por item) fica para uma próxima rodada — ver [relatório](docs/reports/2026-09-21-m5-frete-formulario-estruturado.md)
- fix(approval,omie): correção anterior (`cmc ?? null`) não bastava — a Omie devolve `cmc` como `0` (não `null`/ausente) quando não há custo calculável, então "R$ 0,00" continuava aparecendo mesmo após o fix. Ajustado para `cmc || null`, tratando 0 igual a "sem histórico" (nenhum produto recebido tem custo real zero) — ver atualização no [relatório](docs/reports/2026-09-21-omie-custo-medio-zero-sku-novo.md)
- fix(approval,omie): "Custo Omie (ao vivo)" mostrava "R$ 0,00" pra produtos sem nenhum histórico de compra/entrada na Omie (SKU novo, nunca comprado antes) — investigado direto na Omie via MCP e confirmado que não há custo médio calculável pra esses casos (não é bug de leitura). Distingue agora "sem histórico" de "custo zero": `custoMedio` passou a `number | null` e a tela mostra "Sem histórico de compra na Omie" em vez de R$ 0,00 — [relatório](docs/reports/2026-09-21-omie-custo-medio-zero-sku-novo.md)
- feat(quoting,M1): cotação fracionada do M1 (2+ produtos) ganhou comparação de até 3 fornecedores POR ITEM — antes era atribuição direta (1 fornecedor/item, sem comparar propostas). Agora tem 3 fases (Fornecedores → Propostas por Item → Vencedor por Item), com vencedores diferentes por item na mesma cotação (ex.: 2 vencem em prazo, 1 vence em preço). Exige aplicar a migração `database/029_quotation_suppliers_multi_bid_per_item.sql` antes do deploy — [relatório](docs/reports/2026-09-21-m1-multi-vencedor-por-item.md)
- fix(quoting,M1): cotação fracionada (M1 com 2+ produtos) gravava o "Valor (R$)" digitado por item como se já fosse o total da linha, sem multiplicar pela quantidade — subestimava o total visto em Aprovação (V3) e o nível de alçada calculado sempre que o comprador digitava o preço unitário. Campo renomeado para "Valor unitário", com subtotal exibido, e a multiplicação por quantidade agora acontece antes de persistir — [relatório](docs/reports/2026-09-21-m1-fractioned-quote-quantity-bug.md)

## 2026-09-18

- fix(analytics,logs): `getAnalytics` e `getLogsOverview` rodavam com service-role key sem nenhuma checagem de sessão — chamada HTTP direta ao endpoint, sem estar logado, devolvia dados financeiros e o audit trail completo da empresa. Varredura dos módulos restantes não achou o padrão de id confiável dos itens abaixo em nenhum outro lugar. Ver seção "Varredura dos módulos restantes" no [relatório](docs/reports/2026-09-18-admin-server-fn-privilege-escalation.md)
- fix(admin,gestor,requisitions): server functions de inativar/excluir usuário (`/admin`), decidir/listar fila de gestor e excluir requisição confiavam num id de usuário (`adminId`/`managerId`/`actorId`) enviado direto no corpo da requisição, sem verificar contra a sessão real de quem chamava — escalonamento de privilégio, permitia agir como qualquer admin/gestor sabendo o UUID dele. Agora essas funções recebem o access token e o servidor resolve o id verificando-o junto ao Supabase Auth (`src/lib/server-auth.ts`) — [relatório](docs/reports/2026-09-18-admin-server-fn-privilege-escalation.md)

## 2026-09-16

- fix(auth): SSO do portal vpsistema.com não era respeitado — usuário já logado no portal ainda caía em `/login` ao entrar via card "Requisições", porque a sessão do Supabase ficava presa em `localStorage`, isolado por origem. Trocado para `@supabase/ssr` `createBrowserClient` com cookie escopado a `.vpsistema.com`. Requer réplica equivalente no repo do portal (`vpsistema`) para funcionar de ponta a ponta. Ver `docs/reports/2026-09-16-sso-portal-vpsistema.md`
- feat(whatsapp): tentativas de envio de WhatsApp (LIDER_CIENCIA, COMPRADOR_COTAR, APROVACAO_PENDENTE, COMPRA_APROVADA) agora gravam um registro em `whatsapp_notification_log` (sucesso, erro HTTP, ou pulado por falta de apikey/número) — antes o único rastro era `console.warn`, inacessível fora do processo Node na Hostinger, o que impediu diagnosticar por que os disparos pararam de sair em 15/09

## 2026-09-15 (5)

- fix(db): comprador sem permissão para finalizar cotação fracionada de um M1 reaberto após reprovação do aprovador ("Sem permissão para realizar esta ação") — a policy RLS `approvals_reopen_comprador` só cobria `decision = 'approved'`, nunca `'rejected'`, um gap deixado pela correção anterior que passou a reabrir reprovações. Ver `docs/reports/2026-09-15-edicao-pos-reprovacao-aprovador-nao-reabria.md`

## 2026-09-15 (4)

- fix(build): build de validação da Hostinger falhava com panic do `rayon-core` (Rust) mesmo com `GOMAXPROCS` limitado — `GOMAXPROCS` só controla os binários nativos em Go (esbuild); o Vite 7 também usa Rust (lightningcss/oxc) via `rayon`, que só respeita `RAYON_NUM_THREADS`. Adicionado em `scripts/build.mjs`

## 2026-09-15 (3)

- fix(ui): botão "Ver histórico completo do ticket" (ícone de papiro/ScrollText) em Aprovação, Cotação, Compra e Recebimento abria `/movimentacoes` em nova aba (`target="_blank"`), o que sempre força um carregamento completo (nunca navegação instantânea do app) e some sem feedback quando o navegador bloqueia pop-up. Removido o `target="_blank"` nos 4 lugares — agora navega na mesma aba, instantâneo

Para arquitetura e convenções do projeto, ver `CLAUDE.md`. Para o histórico
de PRs com diff completo, ver a aba *Pull requests* do repositório.

## 2026-09-15 (2)

- fix(requisitions): editar uma requisição M1 reprovada pelo aprovador ficava presa em `REJEITADO` para sempre — devolve agora para a fila de Cotação (`ABERTO`), e a quantidade editada passa a sincronizar de fato em `requisition_items` (antes só o `module_data` mudava, a cotação continuava lendo a quantidade antiga). Ver `docs/reports/2026-09-15-edicao-pos-reprovacao-aprovador-nao-reabria.md`

## 2026-09-15

- feat(approval): campo "Custo Omie (ao vivo)" na tela de aprovação, só para módulo M1 — busca ao vivo (por produto, não em lote) o custo médio contábil (`cmc`, via `estoque/consulta`) e o fornecedor do pedido pendente mais recente (cache `omie_purchase_suggestions`); quando o código não existe no Omie, mostra "Produto não encontrado no Omie" em vez de quebrar a tela


## 2026-09-15

- feat(whatsapp): notificações automáticas por WhatsApp nas etapas de decisão — líder direto avisado na criação da requisição (ciência), comprador avisado após a ciência (cotar), aprovador da alçada certa avisado ao finalizar a cotação, e comprador avisado de volta quando aprovado; usa a instância Evolution API `pv360` e reaproveita a mesma resolução de líder/departamento já usada em `gestor/api.ts`. Cadastro do número de WhatsApp por colaborador adicionado no Admin (`profiles.whatsapp_number`, migração `026`)

## 2026-09-14

- fix(m1-produtos): requisição de **Estoque** ficava travada em produtos sem estoque mínimo configurado no Omie (`estoque_minimo = 0`) — a quantidade máxima calculada (`max(0, mínimo - disponível)`) dava 0 e o campo Quantidade ficava desabilitado, sem deixar adicionar o item; agora o teto só é aplicado quando há um mínimo de fato configurado, e sem ele a quantidade é informada livremente

## 2026-08-25

- feat(requisicoes): botão "Duplicar" em Movimentações cria uma requisição nova pré-preenchida a partir de qualquer ticket, inclusive CANCELADO/CONCLUÍDO — diferente de "Editar" (que atualiza o ticket original e só funciona em RASCUNHO/ABERTO/REJEITADO), duplicar sempre gera um ticket novo via `?duplicate=<ticket>` nos 6 módulos (M1-M6)

- feat(cotacao): permite corrigir o preço de uma cotação já aprovada (V3) — reabre a aprovação (`decision` volta para `pending`, requisição volta para `APROVAÇÃO`) em vez de editar valores livremente, forçando reaprovação com o total certo — [relatório](docs/reports/2026-08-25-correcao-preco-cotacao-pos-aprovacao.md)

## 2026-08-19

- fix(movimentacoes): tickets de M2-M6 (Viagem, Serviço, Manutenção, Frete, Locação) podiam sumir de Movimentações e ficar sem status visível quando criados sem nenhum evento em `audit_logs` — corrige a causa raiz (M2-M6 agora logam a criação, como M1 já fazia) e adiciona rede de segurança (evento sintético pra qualquer ticket sem log nunca mais desaparecer da lista) — [relatório](docs/reports/2026-08-19-movimentacoes-tickets-invisiveis.md) (#88)
- feat(aprovacao): seção "Aguardando Gestor" em `/approval`, visível só para admin — mostra todas as requisições do sistema travadas na etapa de ciência do gestor (não só a fila do usuário logado), com "Falta aprovação: Gestor `<nome>`" indicando quem está travando cada ticket
- chore(dados): corrige administrativamente 2 requisições do Danilo (M4-000147, M3-000148) que ficaram no limbo em GESTOR desde antes da regra existir — [relatório](docs/reports/2026-08-18-gestor-autoaprovacao-departamento.md#correção-administrativa-de-tickets-em-limbo-2026-08-19)

## 2026-08-18

- chore(dados): limpa designações de gestor órfãs (Expedição, VerticalParts) e o approver_id do Gelson — Diego e Gelson já tinham todos os papéis (poder máximo já concedido via `user_roles`) — [relatório](docs/reports/2026-08-18-gestor-autoaprovacao-departamento.md)
- fix(admin): gestor não via/decidia as próprias requisições por incompatibilidade de texto entre `department_managers` e `profiles.department` — não havia bloqueio proposital de autoaprovação — [relatório](docs/reports/2026-08-18-gestor-autoaprovacao-departamento.md) (#84)
- fix(pdf): rótulos da seção "Viagem — Dados da Viagem" alinhados aos usados na tela de `trips.tsx` (#82)
- fix(pdf): PDF da requisição M2 (Viagem) omitia quase todos os dados da viagem — [relatório](docs/reports/2026-08-18-pdf-m2-viagem-dados-completos.md) (#81)
- diag(deploy): variáveis de ambiente ausentes identificadas como causa do 500 em produção (#80)
- diag(deploy): captura do corpo real do erro (`HTTPError`) e do console.log do app que o Passenger de fato serve (#79)
- diag(deploy): descoberta de que `hbuilds/current` (painel Node.js da Hostinger) é um deploy independente do nosso `deploy.yml` (#78)
- fix(deploy): build quebrado não derruba mais produção — backup/restore de `dist/`, `GOMAXPROCS=2`, workflow falha visivelmente — [relatório do incidente](docs/reports/2026-08-18-deploy-outage-esbuild-envvars.md) (#77)
- feat(comando): baixar o formulário do Quadro de Comando (M7) respondido em PDF (#76)
- docs: reorganização de documentação — `CLAUDE.md`, este `CHANGELOG.md`, `docs/reports/`, relatórios antigos movidos e atualizados

## 2026-08-14

- feat(cotacao): comprador pode devolver requisição por falta de informação (#74)

## 2026-07-28

- feat(admin): visão "Por Departamento" na lista de usuários
- fix(gestor): corrige terminologia — Gestor dá Ciência, não Aprovação
- fix(m1-m6): corrige data voltando 1 dia ao reabrir requisição para edição
- feat(m2): escalona automaticamente aprovador quando viagem é urgente
- feat(m1): código VPCON opcional em Uso e Consumo
- feat(m1): recebimento por item para compras fracionadas entre fornecedores

## 2026-07-25

- feat: rastreamento de atividade cross-sistema (entrada/saída) para a timeline do vpsistema (#67)

## 2026-07-22 – 2026-07-23

- feat(m2,m5,m6): campo obrigatório Número da Obra quando aplicável
- perf(estoque-omie): virtualização da tabela de 1000 linhas, corrige gargalos
- feat(m1-m7): validação inline por campo em todos os wizards; Stepper compartilhado
- feat(m1,m2,m6): etapa de Revisão antes do envio
- feat(m1): grade estilo planilha (Excel style) reutilizável; grade organizada de itens
- fix(gestor): mostra itens (produto/qtd) da requisição M1 na tela do gestor
- Admin: tabela filtrável de usuários com ações destrutivas isoladas
- Analytics: drill-down de métrica até os tickets em Movimentações; corrige zerar histórico pré-período
- V2→V5: filtros consistentes e link direto pro histórico do ticket
- M1 multi-itens: renderiza produtos em tabela no PDF e no painel de detalhe
- feat: tela "Movimentações" dedicada à busca; `/logs` vira "Monitor SLA"
- Permite fracionar cotação/aprovação do M1 multi-itens entre fornecedores
- Diversos fixes de UX: data mínima bloqueando hoje/amanhã, botão "Atualizar agora" inclicável, truncamento silencioso no Estoque Omie, dialogs sem título/descrição acessível
- Aviso de atualização com vídeo de abertura; corrige loop de horário repetido (#55, #58, #59)

## 2026-07-06 – 2026-07-10 — Estoque Omie, Sugestão de Compra e M7

- feat: **módulo Estoque Omie** (`/estoque-omie`) — cache de estoque no Supabase com sync horário, giro de vendas, Curva ABC/D
- feat: **Sugestão de Compra confiável** — arredondamento, lote mínimo/múltiplo com confirmação do comprador, cobertura parametrizada por lead time — [relatório](docs/reports/2026-07-10-sugestao-compra-omie.md) (issue #35)
- feat: seleção em massa e envio de Requisição de Compra ao Omie; ordenação de colunas; filtro "Comprado"
- feat: **M7 — Quadro de Comando** — schema, painel interno, formulário público `/pedido-comando/$token`, envio por WhatsApp
- feat(m2): número do projeto (Obra), dias de carro alugado, opções de voo
- feat(m5): Nº Projeto, recebedor da carga, prazo de descarga, fotos da carga
- feat(m6): seção opcional de Segurança e Documentação (ART)
- fix: remove dependência do reportgen.io — PDF passa a ser gerado no navegador (jsPDF + html2canvas) e salvo no Supabase Storage
- fix(deploy): série de correções no pipeline Hostinger (binário do vite corrompido/sem permissão após install incremental, top-level await quebrando o Passenger/LiteSpeed) — culminou no workflow atual em `.github/workflows/deploy.yml`
- feat: Analytics e Logs com dados 100% reais do banco (sem mock)
- feat(admin): aprovador por colaborador, inativar/excluir usuário
- feat: Dashboard com coluna Pendência e linhas clicáveis
- fix: aprovação respeita as faixas de alçada configuradas no Admin
- docs: relatório da issue #35 e análise da issue #36 (relacionamento ambíguo no MCP) — ambos revisados e movidos para `docs/reports/` em 18/08

## Antes de 2026-07 — Construção inicial

Build inicial do produto via Lovable + integração Supabase completa
(Auth, Postgres, RLS, Storage), formulários V1-V5 (requisição → cotação →
aprovação → compra → recebimento), módulos M1-M6, dashboard, analytics,
painel Admin, deploy Node.js na Hostinger (`server.js`/`boot.cjs` para
compatibilidade com Phusion Passenger), suíte inicial de testes (Vitest +
Testing Library), integração VPClick. O histórico granular desse período
(centenas de commits incrementais, muitos sem mensagem descritiva) fica só
no `git log` — não vale a pena reproduzir aqui linha a linha.
