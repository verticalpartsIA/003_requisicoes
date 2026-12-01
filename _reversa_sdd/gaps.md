# Lacunas que permaneceram

> Gerado pelo Revisor em 2026-11-29. Índice das lacunas 🔴 e 🟡 listadas na seção "Lacunas" de cada `requirements.md`, com o texto abreviado.
> **Decisões da Revisão (`questions.md`) prevalecem:** as lacunas cobertas pelas perguntas P1 a P14 estão resolvidas por decisão (ver a seção "Decisões da Revisão" de cada unit). Seguem **sem resposta**: P15 (chave padrão e aviso de SLA) e a autoaprovação pelo link rápido.
> `doc_level = completo`: sem categorização por severidade.

## `administracao/`

1. **Proteções só em código morto (RN-12):** o admin pode retirar o próprio papel `admin`, deixar um usuário sem papéis e criar aprovador sem alçada. A tela viva deve repetir as três regras de `saveAdminUserRolesClient`?
2. **Sem auditoria administrativa (RN-42):** quem deu ou tirou um papel, mudou um limite ou excluiu uma conta não fica registrado. Há exigência de rastreabilidade?
3. **Criação de usuário (Visão Geral):** não há convite nem criação pelo painel. Quem cria as contas e define o papel inicial além de `solicitante`? O arquivo `003_assign_roles_template.sql` (não lido por inteiro; a busca mostra e…
4. **Aprovador designado versus requisições existentes (RN-15):** a mensagem de sucesso sugere efeito imediato, mas o carimbo vale na criação. Trocar o aprovador deve redirecionar requisições em `GESTOR`?
5. **Qualquer usuário como aprovador designado (RN-14):** inclui o próprio colaborador, inativos e quem não tem papel de aprovador. Há regra de elegibilidade?
6. **Texto livre de departamento (RN-18 a RN-21):** variações quebram o vínculo com o gestor; renomear não atualiza `department_managers`. Faria sentido uma tabela de departamentos?
7. **Limites que mudam (RN-37):** aprovações já criadas mantêm o nível antigo; aprovadores com alçada incompatível com o novo valor não são alertados. Qual é a regra para pendentes?
8. **Erro de leitura dos limites:** se `getTierThresholds` falhar, a aba mostra os padrões 1500 e 3500 como se fossem os reais e salvá-los os grava. 🟡 (`admin.tsx:1121-1133`, `:1135-1150`)
9. **Valor inválido em `settings`:** `Number(value)` pode dar `NaN`, e `?? padrão` não o substitui; nada impede texto não numérico no banco. 🟡
10. **Exclusão pode falhar (RN-32):** usuário com lançamentos em `omie_purchase_orders` bloqueia a exclusão do perfil. Há tratamento desejado (reatribuir, anonimizar)?
11. **Ban sem revogar sessões (RN-27):** um token já emitido segue válido até expirar; o login do app não consulta `profiles.active`. Basta?
12. **Inativar não é atômico (RN-26):** o bloqueio no Auth pode ficar feito com `profiles.active` desatualizado se a segunda escrita falhar. 🟡
13. **Papéis recém-alterados não chegam ao usuário (RN-02):** nem ao próprio admin; só no próximo login ou recarga.
14. **Alçada sem aprovador (RN-39):** nenhum nível exige aprovador; um nível sem aprovador de alçada compatível trava a aprovação, e a notificação só vai a quem tem alçada **igual** (unit `aprovacao`).
15. **Código duplicado e morto:** `api.ts` e `client.ts` repetem as funções de departamento e de gestor com nomes diferentes (`setUserDepartment`/`setUserDepartmentClient`, `listDepartmentManagers`/`listDeptManagersClient` etc.); a…
16. **Rótulos fixos de alçada:** `APPROVAL_LEVEL_LABELS` e `APPROVAL_LEVEL_SHORT_LABELS` em `lib/approval.ts` trazem "R$ 1.500" e "R$ 3.500" escritos no código; só `approvalLevelLabels(limites)` acompanha a configuração. Não verifi…
17. **Sem paginação:** a lista inteira em memória; crescimento do quadro de usuários.
18. **`window.confirm` nativo ao inativar**, e confirmação própria só na exclusão (inconsistência de interface, anotada no comentário do código).
19. **`department_managers` e `GRANT`:** a migração `010` cria as políticas e não mostra concessão explícita a `authenticated`; depende do padrão do projeto. 🟡
20. **Testes:** não há teste de `admin.tsx`, `api.ts`, `client.ts`, `server.ts` nem de `approval.ts`.
21. **Cobertura:** não li `003_assign_roles_template.sql` por inteiro, a edição de perfil pelo próprio usuário (se existir), os usos de `APPROVAL_LEVEL_*` fora de `lib/approval.ts`, nem o estado de produção das políticas (ADR-016).

## `analytics/`

1. **Acesso sem papel (RN-01, RN-02):** qualquer usuário autenticado vê, pela URL ou pela chamada direta, indicadores e valores financeiros de toda a empresa. A restrição é só o menu. Quem deve ver?
2. **Filtro de módulo sem lista fechada (RN-03):** o texto vai à consulta sem codificação; um valor com `&` pode acrescentar parâmetros. Validar `M1` a `M6` ou `Todos`.
3. **Tetos silenciosos (RN-44, RN-45):** 5 000 eventos de auditoria é pouco para o histórico; métricas de etapa e gargalos podem estar subestimados sem aviso. Qual o volume real e o horizonte desejado?
4. **Primeiro evento de cada ação (RN-16):** ciclos repetidos não contam; o tempo medido de etapas com devolução ou reenvio pode ser menor que o real.
5. **Duas definições de "aprovações por alçada" (RN-26 a RN-28):** o gráfico e o cartão podem mostrar números diferentes. Unificar?
6. **Metas duplicadas (RN-23):** `STAGE_TARGETS` e o SQL de SLA; qual é a fonte da verdade e como evitar divergência?
7. **Bases de tempo diferentes (RN-08, RN-13):** fuso do servidor no pacote e Brasília no cartão; criação versus evento nos KPIs.
8. **Etapa "COTAÇÃO" mistura `ABERTO` e `COTAÇÃO` (RN-17):** o tempo parado esperando o cotador pegar e o de cotar contam juntos. É a intenção?
9. **"Valor aprovado hoje" sem filtro de módulo (RN-38):** destoa do resto da tela com o filtro ativo.
10. **Nomes como chave (RN-32, RN-35):** compradores e fornecedores com o mesmo nome se fundem; sem identificador estável.
11. **Economia só com duas ou mais propostas (RN-34):** compras diretas e itens por cotação de itens/viagem (`QUOTATION_ITEMS`, `QUOTATION_TRIP`) ficam de fora? Não verifiquei como essas cotações gravam `quotation_suppliers`.
12. **"Excel" é texto com tabulação (RN-42):** abre mas sem formatação e com aviso do Excel; trocar por `.xlsx` ou renomear?
13. **Falhas silenciosas (RN-40, RN-42):** recarga de 60 s e exportação sem tratamento de erro.
14. **Custo de atualizar a cada 60 s (NFR):** cada aba aberta refaz sete consultas pesadas; considerar cache no servidor.
15. **Testes:** nenhum para `getAnalytics`, `stageInstances`, `currentStageInfo`, finanças nem a tela.
16. **Cobertura:** li `analytics.tsx` por amostragem (cerca de metade das 1 898 linhas); não conferi cada gráfico, os cartões de qualidade e eficiência na tela, os mapas de rótulos do feed por inteiro, nem a composição exata de cad…

## `aprovacao/`

1. **Link rápido a quem tem tier maior:** só quem tem `approval_tier` igual ao nível recebe a mensagem (RN-22). Um aprovador de tier 3 (que poderia aprovar nível 1 e 2) e o `admin` ficam sem aviso. Intencional?
2. **Link rápido e dinheiro sem login:** quem tem a mensagem aprova o ticket inteiro; não há segundo fator nem limite de valor. Há um teto de valor para o link? Há bloqueio por tentativas?
3. **Decisão parcial só pela tela:** o link decide o ticket inteiro, inclusive com itens (RN-27). O aprovador sabe que está aprovando todos os itens?
4. **Total não recalculado depois de reprovar itens (RN-17):** `approvals.total_value` e `approval_level` ficam com o valor original; relatórios e a Compra que leiam o total veem o valor cheio. Quem consome o valor aprovado?
5. **Mesma observação em todos os itens (RN-16).**
6. **Ticket inteiro sem transação (RN-11):** falha entre a aprovação e a requisição deixa a aprovação `approved` com a requisição ainda em `APROVAÇÃO`; a fila a esconde (porque `decision` não é mais `pending`) e a requisição não a…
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

## `auditoria-e-logs/`

1. 🔴 **Sem checagem de papel** (função e rota): qualquer logado recebe o panorama de todos os tickets; o menu só esconde o item. Mesmo padrão de `analytics` e `gestor-departamento`.
2. 🔴 **Inserção aberta em `audit_logs`**: um usuário logado pode gravar eventos de qualquer requisição; sem validar ação nem posse. A trilha não é confiável como prova, sobretudo se os eventos alimentam SLA.
3. 🔴 **Teto de 5 000 eventos** distorce médias, etapas e gargalos quando a base crescer, e cria "criação sintética" falsa para tickets antigos. Sem aviso.
4. 🔴 **Limiares divergentes** (`>=` x `>`; 75 % em lugares diferentes) e **etapa padrão `GESTOR`** para ação sem etapa distorcem o status dos eventos.
5. 🔴 **Falha de carga engolida** no Monitor: sem mensagem, sem "tentar de novo", sem "atualizado em".
6. 🟡 **Ator por nome**: papel e departamento do evento dependem de o nome do evento bater com o do perfil; `actor_id` existe e não é usado. Nomes iguais ou renomeados quebram.
7. 🟡 **Papel `gestor` ausente** da lista de prioridade (RN-35): o gestor aparece como "—".
8. 🟡 **Sem filtro de período** nas médias (RN-17), diferente do Analytics; os números dos dois painéis não coincidem.
9. 🟡 **Metas duplicadas** em `STAGE_TARGETS` (importadas do Analytics) e no SQL de SLA; a cópia do SQL não foi relida aqui.
10. 🟡 **Payload pesado**: `ticketMeta` de todas as requisições a cada 60 s por usuário, usado só pelo `/movimentacoes`.
11. 🟡 **Sem verificação de que cada ação gravada pelo sistema tem entrada em `ACTION_INFO`**; sem testes para rótulos, etapas, gargalos ou o evento sintético.
12. 🟡 **`on delete cascade`**: excluir uma requisição apaga a prova de auditoria; sem evidência de política de exclusão ou retenção.
13. 🔴 **Cobertura**: as ações realmente gravadas por cada fluxo (e suas `details`) não foram enumeradas aqui; a lista de 24 ações vem do dicionário, não de uma varredura das inserções. `movimentacoes.tsx` (consumidor principal) per…

## `autenticacao-e-papeis/`

1. **Vídeo de abertura sobre rotas públicas (RN-13):** a página do link rápido de aprovação e o formulário M7 esperam o vídeo acabar (até 12 s) antes de aparecer. Intencional?
2. **`/forgot-password` inalcançável (RN-14):** só abre logado; o recurso real está no diálogo do login. Remover a rota ou torná-la pública?
3. **Parâmetro `redirect` sem validação (RN-24):** aceita URL externa; risco de redirecionamento aberto depois do login. O comportamento do `navigate({ href })` frente a um endereço absoluto não foi executado aqui.
4. **`isRecoverySession` volátil (RN-07):** um evento como `TOKEN_REFRESHED` durante a troca de senha zera o indicador e faz o formulário sumir ("Link … inválido"). Não executado.
5. **Fluxo `implicit` (RN-01):** tokens na URL. Há plano de migrar o SSO para `pkce` ou para um código trocado no servidor?
6. **Chave de rastro no pacote (RN-41):** `VITE_TRACK_ACTIVITY_KEY` fica visível no navegador; a função do portal valida só essa chave? E-mail e nome saindo para o portal é coberto por política interna?
7. **Papéis sem tela (RN-19):** `solicitante` e `expedicao` não têm item de fluxo nem `AccessGuard` próprio; `expedicao` não enxerga requisições além das próprias (RN-35) e só recebe WhatsApp. Está correto?
8. **Menu versus acesso real (RN-21):** atalhos levam o não-admin a `/movimentacoes`; o gestor de departamento não vê `/approval`. Qual é a regra desejada?
9. **`admin` fora dos papéis implícitos (RN-09):** cada tela precisa listar `admin`; a aprovação não o lista no `AccessGuard` (a matriz de permissões marca "◐" no `/approval`). Esquecimentos viram bloqueio do admin.
10. **Autoedição do perfil (RN-36):** a política deixa o usuário atualizar **qualquer coluna** do próprio perfil (inclusive `department`, que alimenta o escopo do gestor, e `email`). A tela de edição de perfil não foi lida; se houv…
11. **Erro de "e-mail não confirmado" (RN-23):** exibido como credencial errada; o usuário não sabe que precisa confirmar o e-mail.
12. **Papéis múltiplos e conflito de funções:** o mesmo usuário pode cotar, aprovar, comprar e receber; sem regra de segregação (já citado em `compra`).
13. **Verificação de token sem cache (RN-31):** custo de uma ida ao GoTrue por chamada; nenhum limite de taxa.
14. **Sessão sem papel (RN-03):** o usuário vê "Sem papel definido" e nenhum aviso de que a leitura falhou ou de que falta cadastro.
15. **Contas inativas:** o login não consulta `profiles.active`; o bloqueio é do GoTrue (`ban_duration`, unit `administracao`). Uma sessão já aberta de usuário banido continua válida até o token expirar? Não verificado.
16. **RLS em produção:** várias correções foram aplicadas direto no banco (ADR-016); o repositório não reflete necessariamente o estado real. Em particular, as `004` duplicadas (`004_approval_tiers_and_admin` e `004_user_roles_tier…
17. **Cobertura:** não li `src/features/admin/client.ts` e `server.ts` além de `:1-60`, a tela de administração, `lib/version-check.ts`, a rota `index.tsx`, `002:225-352` fora do que cito, `003`, `032` e `034` além do cabeçalho, ne…
18. **Testes:** só há testes do `AuthProvider`; nada cobre `AccessGuard`, `login`, `reset-password`, o menu, `verifyAccessToken` nem as funções SQL de papéis.

## `central-eventos/`

1. 🔴 **Evento "sombra" perde captura em silêncio:** erro dentro do trigger só vira `WARNING`; sem fila de reconciliação, a comparação de 7 dias pode parecer correta com dados faltando.
2. 🔴 **Falhas definitivas e fila parada sem alerta:** `falha` (inclusive 401 por segredo errado) e acúmulo de `pendente` só se veem consultando a tabela; nenhuma tela, métrica ou aviso.
3. 🔴 **Segredo e URL fora do repositório:** o valor do segredo e a existência de `central_eventos_segredo` em produção **não são verificáveis** aqui; se faltar, a integração fica desligada sem sinal.
4. 🟡 **URL padrão fixa no código** (projeto Supabase da Central) usada quando o segredo de URL não existe.
5. 🟡 **Só um tipo de evento** (`requisicao.sla_vencida`); a captura depende de `sla_notifications`, que existe só para o SLA do WhatsApp; os demais fatos de negócio (criada, aprovada, comprada…) **não são publicados**.
6. 🟡 **Modo sombra sem critério de comparação versionado:** o corte de 7 dias úteis e a regra para trocar o WhatsApp pela Central estão no CHANGELOG, não em código ou tarefa; não há consulta pronta para cruzar `envio_legado` × ent…
7. 🟡 **Conferência e faxina acopladas ao publicar:** ambas só rodam dentro de `central_eventos_publicar`, que sai cedo sem segredo; se o segredo for removido depois, eventos em `enviando` ficam sem conferência e a faxina para.
8. 🟡 **Dependência do `pg_net` e da retenção de `net._http_response`:** resposta expurgada antes da conferência faz o evento reenviar (a idempotência da Central o descarta, mas conta tentativa); a política de retenção do `pg_net`…
9. 🟡 **Dado pessoal** (e-mail, título livre) enviado a outro sistema; base legal e retenção na Central não documentadas.
10. 🟡 **`cron.schedule` não idempotente:** reaplicar a migração com o mesmo nome atualiza o job (comportamento do `pg_cron` recente), mas em versões antigas pode duplicar; a migração também **não remove** o trigger/job ao desligar.
11. 🔴 **Cobertura:** a Central (`eventos-ingest`, contrato do corpo, validação de chave) é outro sistema; a unit é `partial`; sem teste versionado; estado real em produção (segredo cadastrado? eventos entregues?) desconhecido.

## `compra/`

1. **Número do pedido como texto livre:** quem o obtém e onde? A tela não conversa com a Omie; o valor não tem formato nem unicidade. O pedido Omie (`criarRequisicaoCompraOmie`, unit `estoque-omie`) deveria preencher este campo?
2. **Compra repetida sobrescreve (RN-17):** devolução do Recebimento ou correção de preço faz a compra voltar; o registro anterior (pedido, nota, pagamento) é perdido sem histórico, e o diálogo abre vazio. A correção de preço diz…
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

## `cotacao/`

1. **Critério de vitória:** é só um rótulo? No modo padrão não decide nada, e na fracionada só pré-seleciona sem gravar (RN-18, RN-33). Falta aplicar ou gravar?
2. **Server functions sem sessão:** `finalizeQuotation`, `saveQuotationSuppliers` e `saveQuotationProposals` continuam expostas, importadas pela rota sem chamadas. Remover? (O `code-analysis.md` L147 as lista como "em uso"; o códi…
3. **Cotador e a correção de preço:** o cotador vê a lista e o diálogo, mas as políticas não o autorizam; o resultado é uma correção parcial sem erro (tabela de NFR). Confirmar em produção.
4. **Atomicidade:** finalizar e corrigir são sequências de escritas no navegador; falha no meio deixa estado parcial. Mover para uma função no banco? (Existe `decide_approval_items_atomic` na migração 031 para a decisão, não para…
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

## `dashboard/`

1. 🔴 **`getDashboardData` é código morto e exposto:** roda com chave de serviço, sem verificação, e ninguém a chama. Remover ou proteger? (Resposta P1: "Corrigir" — ver "Decisões da Revisão".)
2. 🔴 **"Abertos" inclui `REJEITADO` e `RASCUNHO`** na tela, mas a versão de servidor os exclui; o número mostrado pode confundir quem espera "em andamento".
3. 🟡 **Baixa todas as requisições** do usuário a cada visita; custo cresce com o volume (sem limite nem contagem no servidor).
4. 🟡 **Sem carregamento nem erro:** falha silenciosa e grade vazia (rejeição não tratada).
5. 🟡 **Saudação fixa "Bom dia!"** a qualquer hora e sem o nome.
6. 🟡 **M7 ausente** da tela inicial, das contagens e dos recentes.
7. 🟡 **Teste enganoso:** `index.test.tsx` não exercita o componente (confere constantes do próprio teste); a lógica de `client.ts` e de `pendencyOf` não tem teste direto localizado.
8. 🟡 **Descrições dos cartões duplicadas e divergentes** entre `client.ts` e `api.ts`.
9. 🔴 **Cobertura:** não executei a tela; o efeito exato da RLS por papel nas contagens não foi verificado em execução.

## `deploy-e-build/`

1. 🔴 **Erro 500 com pilha no corpo** (`[DEBUG] Erro:` + `stack`): expõe caminhos e detalhes internos a qualquer visitante.
2. 🔴 **Dois deploys concorrentes** e workflow "verde" sem garantir a publicação; não há verificação de que `hbuilds/current` avançou para o commit esperado.
3. 🔴 **Credenciais de SSH por senha** em segredo do GitHub, com comandos de `reset --hard` e escrita no `.htaccess` do domínio; acesso amplo ao servidor de produção.
4. 🟡 **Origem pelo cabeçalho `Host`** quando `APP_ORIGIN` falta (links e redirecionamentos podem refletir um `Host` forjado).
5. 🟡 **Sem cabeçalhos de segurança, compressão, limite de corpo nem rota de saúde** em `server.js`; podem existir no Passenger/`.htaccess` (fora do repositório).
6. 🟡 **Variáveis críticas só falham na primeira chamada**, não na subida; site "sobe" e responde 500 em todas as páginas (incidente de 18/08/2026). Nenhuma checagem na inicialização nem no workflow.
7. 🟡 **Caminho e usuário da Hostinger fixos** em `build.mjs` e `deploy.yml`; `.env` simbólico pode apontar para arquivo inexistente.
8. 🟡 **`build-info.generated.ts` versionado e reescrito a cada build:** gera diferenças locais e risco de commit acidental; o `git reset --hard` do workflow o reverte.
9. 🟡 **Proteção de caminho por prefixo de texto** (`startsWith` sem separador) e `version.json` com cache de 300 s no servidor (o cliente contorna com `no-store` e `?t=`).
10. 🟡 **Teste de `require` só valida 3 s** e depois **edita o `.htaccess`** em caso de falha, sem backup do arquivo.
11. 🟡 **Sem testes** do build, do servidor e do workflow. (Correção feita na matriz de rastreabilidade: `version-check.test.ts` existe e cobre só `clearSiteCacheAndReload`; `startVersionCheck` e `formatBuildTimeShort` continuam sem…
12. 🔴 **Cobertura:** o painel da Hostinger, o `.htaccess`, `PassengerAppRoot`, o plugin de build (`@lovable.dev/vite-tanstack-config`, com Cloudflare só no build) e as variáveis reais em produção não estão no repositório; a unit é…

## `estoque-omie/`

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
14. 🔴 **Cobertura:** `estoque-omie.tsx:620-811` (tabela e rodapé), `sync-omie-purchase-history` (cálculo da moda), `sync-omie-purchase-orders` (início e gravação), `database/014` e `017` foram lidos só por termos; a view `omie_purc…

## `gestor-departamento/`

1. **Decisão em duas escritas sem trava (RN-25, RN-26, RN-27):** o `PATCH` não confere `status = GESTOR` nem as linhas afetadas, e não há transação com a auditoria. Duas decisões simultâneas ou uma falha de auditoria deixam o esta…
2. **Segregação de funções (RN-05):** o solicitante pode decidir a própria requisição quando é seu aprovador designado, `admin` ou gestor do departamento. Deve haver bloqueio?
3. **Nome na auditoria vem do navegador (RN-04, RN-29):** `gestorName` não é verificado e `actor_id` não é gravado; quem decidiu não é provado no registro. Gravar o ator pelo token?
4. **Departamento como texto (RN-01, RN-10, RN-11):** variação de digitação ou aspas no nome tira a requisição da fila do gestor e o impede de decidir; sem aprovador nem gestor casando, só o `admin` decide ("Nenhum gestor designad…
5. **Aprovador ausente ou inativo:** não se verifica se o aprovador designado está ativo ou tem número de WhatsApp; a requisição pode ficar parada até o `admin` agir (a unit só oferece a visão, sem aviso automático além do SLA).
6. **Regra em três cópias (RN-06):** `assertCanDecide`, `resolveLiderUserIds` e `resolveGestorUserIds` precisam andar juntas; os avisos não incluem o `admin`, que pode decidir sem ter sido avisado.
7. **Erros de carga engolidos (RN-08, RN-13):** falha no escopo trata o usuário como não gestor (pode perder o acesso sem aviso); falha na fila esconde a seção.
8. **Avisos disparados pela tela (RN-20, RN-23):** se o navegador fechar logo após a decisão, o status muda e os avisos não saem; não há reenvio.
9. **Reprovação do gestor é definitiva (RN-24):** só um novo pedido resolve; há intenção de permitir correção e reenvio como nas outras reprovações?
10. **Sem paginação nem limite (NFR):** a visão de admin e a fila carregam tudo.
11. **Testes:** nenhum para `api.ts`, `client.ts` nem para as duas seções de `approval.tsx`.
12. **Cobertura:** o gatilho `audit_logs_set_actor` e o comportamento de erro de `supabaseRest` foram conferidos depois (RN-27, RN-29); não li a parte de `approval.tsx` fora das seções do gestor; a migração que criou o valor `GESTO…

## `movimentacoes/`

1. 🔴 **Sem checagem de papel** na rota e no pacote de eventos; o menu só esconde o item. Qualquer logado vê a lista e os metadados de todos os tickets.
2. 🔴 **Excluir apaga a trilha** (cascata) sem registrar quem excluiu, e o diálogo não avisa; sem trava de status; id sem codificação no servidor.
3. 🔴 **Editar/duplicar sem regra nesta tela:** a trava de status e de dono não é conferida aqui; falta confirmar nas telas de módulo.
4. 🔴 **Falhas engolidas** na lista (aparece "Nenhum registro") e no painel (aparece "Ticket não encontrado").
5. 🔴 **"Exportar todos" exporta só o carregado**; **lista só com os eventos carregados**; **cartões contam todos**: três números que podem divergir.
6. 🟡 **`maybeSingle()`** em tabelas que podem ter mais de uma linha por requisição: blocos somem em silêncio.
7. 🟡 **Corrida no painel** ao trocar de ticket rápido (sem cancelamento).
8. 🟡 **Duas funções de descrição de evento** (servidor e `mapActionToDescription`), com textos diferentes; "Tempo na etapa" é na verdade "tempo desde o evento anterior".
9. 🟡 **Busca não cobre código de produto nem status**, embora o pacote traga o código.
10. 🟡 **Formatos misturados nas exportações** (valores e datas); a opção "incluir metadados" não tem efeito.
11. 🔴 **Injeção de fórmula em CSV:** confirmada a ausência de proteção em `csvField`; campos de texto livre vão direto ao arquivo.
12. 🟡 **Arquivo de 2 422 linhas** com lógica de exportação, filtros, carga e tela juntas; sem testes visíveis.
13. 🔴 **Cobertura:** `ModuleDataSection` (blocos de M2, M3, M4, M6, M7), as seções V3 a V5 do painel e a interface do diálogo de exportação foram lidos por amostragem; o tratamento do clique nos cartões de resumo e o conteúdo de `s…

## `pdf/`

1. 🔴 **Sem escape de HTML** em `buildHtml`, com escrita num iframe de mesma origem e sem `sandbox`: XSS armazenado, executado com a sessão de quem gera o PDF.
2. 🔴 **Política de Storage aberta**: qualquer autenticado lê e substitui qualquer PDF; o nome do arquivo é o número do ticket.
3. 🟡 **PDF em imagem de página única**: sem texto pesquisável, sem paginação, risco de imagem cortada ou em branco em tickets longos e de arquivo acima de 10 MB.
4. 🟡 **Blocos por módulo não acompanham os formulários**; M3, M4 e M7 imprimem chaves técnicas; rótulos duplicados em três arquivos.
5. 🟡 **Só a aprovação mais recente** e `.maybeSingle()` em outras tabelas: histórico incompleto quando há várias linhas.
6. 🟡 **Erros das leituras secundárias engolidos**: seções somem sem aviso.
7. 🟡 **Detalhes da trilha** impressos sem filtro (objetos viram `[object Object]`; pode expor dado interno); `VPCLICK_TASK_CREATED` aparece.
8. 🟡 **Retenção sem prazo** de PDFs com dados pessoais; nome de arquivo sem data ou versão.
9. 🟡 **Fotos buscadas em série** (lento com muitos itens); falha de foto silenciosa.
10. 🟡 **Teste só de M2 e M5**; dados do teste usam status que não existe no sistema (`COMPLETED`).
11. 🔴 **`approver_name`**: campo usado na seção V3 não encontrado no esquema lido; pode nunca aparecer.
12. 🔴 **Cobertura:** `comando/pdf-template.ts` (PDF do M7) não lido aqui; a `approvals` pode ter colunas não conferidas; limite real do canvas não medido.

## `quadro-comando-m7/`

1. **Rota pública da WhatsApp sem sessão:** `enviarWhatsAppComando` aceita qualquer telefone e texto sem login, usa o número da empresa e traz URL e chave padrão no código. Quem deve poder chamá-la? A chave padrão ainda é válida e…
2. **RLS aberta:** qualquer usuário autenticado lê e apaga todos os pedidos de todos os vendedores. É intencional (equipe de engenharia pequena) ou deveria filtrar por `created_by` ou por papel?
3. **Papel de acesso:** quem pode ver `/comando`? Hoje qualquer perfil autenticado.
4. **Validação no servidor:** as respostas não são validadas no servidor (RN-09); o PDF e o detalhe confiam no JSON.
5. **Escape no PDF:** o template interpola valores do cliente sem escape. Confirmar a execução em um teste (a unit `pdf` define o iframe).
6. **Rascunho do cliente:** perder o preenchido ao fechar a página é aceitável num formulário de 8 etapas e dezenas de campos?
7. **Evento `criado`:** o tipo e o rótulo existem, mas ninguém grava. Gravar na criação?
8. **`requisition_id`:** o campo existe e a ideia parece ser ligar o pedido a uma requisição. Há plano? Hoje o pedido não entra em Cotação, Aprovação nem Compra.
9. **Renovação do prazo:** reenviar não renova `expires_at` (RN-05); o vendedor reenvia um link já vencido sem perceber.
10. **Link do formulário:** `comandoPublicUrl` cai em `https://maroon-dove-178367.hostingersite.com` fora do navegador; confirmar o domínio atual.
11. **Anexos:** o servidor não valida tipo; o bucket aceita só JPG, PNG, WEBP e PDF, mas o formulário diz "PNG · JPG · WEBP" e o PDF só mostra miniatura de imagem. Arquivo de outro tipo falha no Storage com erro bruto. 🟡
12. **Exclusão:** sem tela de exclusão, pedidos de teste não saem. É intencional?
13. **Rótulos no PDF e no detalhe:** valores crus (`sim`, `nao`, `gearless`) e chaves camelCase mal separadas (RN-38). Falta ou escolha? 🟡
14. **Testes:** não há teste de M7 (nenhum arquivo `*.test.*` cita `comando`).
15. **Cobertura:** não li o JSX dos campos das etapas 2 a 8 de `pedido-comando.$token.tsx` (linhas 840 a 1582), nem o fim de `pdf-template.ts`; há campos e textos de ajuda ali que esta spec não descreve. `JsonValue` é importado de…

## `recebimento/`

1. **Aviso de chegada em recebimento não conforme (RN-27):** a expedição e o requisitante recebem "chegou material" mesmo com a entrega recusada por avaria. Intencional, ou o aviso deveria variar com a conformidade?
2. **Tarefa do VP Click concluída em não conformidade (RN-25):** `V5` conclui a tarefa de "Receber" mesmo quando a requisição volta à Compra; ao receber de novo, a tarefa não é recriada (a compra cria uma nova só se `V4` com receb…
3. **Marcações por item depois de uma devolução (RN-21):** os itens seguem marcados como recebidos quando a requisição volta a `RECEBIMENTO`. O que deve ocorrer com um lote recusado?
4. **Recebimento parcial sem desfecho parcial (RN-10, RN-11):** não dá para fechar o ticket com parte dos itens, nem devolver só os itens avariados; a avaria vale para o ticket inteiro e exige todos os itens marcados. Como o almox…
5. **Sem quantidade recebida (RN-12):** o item é recebido por inteiro ou não; a quantidade conferida não existe, nem comparação com a quantidade comprada ou com a NF.
6. **Itens só em M1 e só com 2+ itens (RN-02):** M2 a M6 e M1 de item único são "tudo ou nada". M3 (serviço) e M4 (manutenção) normalmente não chegam a V5 (`defaultV5 = false` na Compra). Há política para eles?
7. **Recibo sobrescrito (RN-20):** receber de novo apaga o recibo anterior (condição, motivo, entregador); só `audit_logs` guarda o histórico. Há necessidade de manter cada ocorrência?
8. **`receipts.received_by` regravado a cada recebimento (RN-16, RN-20):** a coluna é preenchida pelo padrão `auth.uid()`; como o `upsert` não a envia, em uma **regravação** o valor anterior permanece (o padrão só vale em `INSERT`…
9. **Sem transação (RN-19):** falha entre as escritas deixa o recibo gravado com a requisição em `RECEBIMENTO`.
10. **Marcação por item aberta a qualquer autenticado (RN-32):** a política de `UPDATE` de `requisition_items` não filtra papel; quem não é almoxarife pode, em tese, marcar itens como recebidos pelo cliente da API.
11. **Comprador pode mudar a requisição em `RECEBIMENTO` (RN-31):** a política `requisitions_update_comprador` inclui esse estado; é necessário, ou herança?
12. **Erro cru ao gravar (RN-23):** sem tradução de erro (permissão, duplicidade, chave estrangeira), ao contrário de V4; o almoxarife pode ver o texto do Postgres.
13. **Server functions sem sessão:** `registerReceipt` e `listPendingReceipts` escrevem e leem com service role sem checar papel; a rota não as chama. `listPendingReceipts` traz `receiptId` real, enquanto a versão do cliente devolv…
14. **Sem anexo, foto ou assinatura:** a conformidade é uma declaração sem evidência. É suficiente para avaria e divergência?
15. **Notas em "Em ordem" (RN-14):** observações digitadas antes de trocar para "Em ordem" são gravadas.
16. **Testes:** não há teste de `receipts` nem de `/receipt` (as menções a `RECEBIMENTO` em `m1-products.test.tsx`, `modules.test.tsx` e `tickets-table.test.tsx` tratam de outras unidades).
17. **Cobertura:** não li `lib/requisitions.ts`, `logs/api.ts`, `analytics` nem `movimentacoes` em relação a `RECEIPT_REGISTERED` (unidades vizinhas), nem o trigger de auditoria além do citado em `002`, nem se há função SQL de rece…

## `requisicoes-m1-produtos/`

1. **Pedido de venda em `revenda`**: o envio é bloqueado quando o pedido não foi verificado no Omie? A leitura do código não achou essa trava.
2. **Limite de 5 links de referência**: é regra de negócio ou só do dicionário de dados? Não há trava visível na rota.
3. **Limite de 3 propostas por item** na cotação: vem de M1 ou da unit `cotacao`? Tratar em `cotacao`.
4. **Autorização da edição**: `updateRequisition` não valida quem edita nem o dono do ticket. Existe checagem em outra camada (rota, `beforeLoad`, trigger)? Em `deleteRequisition` o token de acesso é enviado, em `updateRequisition…
5. **Cobertura parcial**: o Arqueólogo marcou M1 como `partial`. Os trechos de edição e duplicação (`products.tsx:260-340`) foram lidos só em parte.

## `requisicoes-m2-viagens/`

1. **Proteção dos documentos pessoais:** quem lê o bucket `travel-docs` e o JSON de viajantes? Há RLS no storage? Há política de retenção (LGPD)?
2. **Autorização da edição:** igual à unit M1 (`updateRequisition` sem token).
3. **Edição de M2 e `requisition_items`:** se o ticket voltar à Cotação com `hotel`/`carro` marcados ou desmarcados na edição, os itens não são recriados nem removidos. Isso é intencional? 🟡
4. **`LOW`:** M2 nunca gera `LOW`. É decisão de produto ou omissão?
5. **Regra dos 5 dias:** usa a data do navegador do usuário (`new Date()`), não a do servidor. Confirmar se é aceitável.
6. **Foto obrigatória e rascunho (RN-06a):** confirmar em teste manual se recarregar na Revisão permite enviar sem foto, e se isso é aceitável.
7. **Limite de 5 MB (RN-06b):** a regra existe só no texto da tela. Definir se deve ser imposta (e no bucket).
8. **Cobertura:** o render (`trips.tsx:700-1377`) foi lido por amostragem, mas o passo "Revisão" e o `Stepper` (`components/ui/stepper.tsx`) foram lidos. Resta sem leitura o miolo dos passos 2 e 3 (campos de voo, hotel e objetivo).
9. **Testes:** não encontrei teste de rota para M2 em `src/routes/__tests__`. 🔴

## `requisicoes-m3-servicos/`

1. **Uso de `milestones` e `pre_negotiated_price`:** nenhum código lê esses campos fora da rota. Quem os consome? Cotador, aprovador e Compra enxergam isso? Se não, os marcos são apenas informativos.
2. **Urgência sem regra:** em M2 a urgência é calculada e escalona o aprovador. Em M3 qualquer pessoa pode marcar `URGENT` sem consequência extra. Intencional?
3. **Percentual do marco:** validar faixa 0–100 e valores inteiros? Hoje só os atributos HTML limitam (RN-10).
4. **Prazo mínimo de 3 dias:** é regra de negócio ou só conveniência de interface? Não é revalidada no envio nem na edição.
5. **Autorização da edição:** igual ao M1 (`updateRequisition` sem token).
6. **Passo de Revisão:** M3 não tem tela de conferência, ao contrário de M1 e M2. Intencional?
7. **Auditoria no cliente:** igual ao M2.
8. **Testes:** não há teste de rota para M3 em `src/routes/__tests__`. 🔴
9. **Cobertura:** a unit está `partial`. Lidos: lógica, validações, criação, edição e duplicação. Não lidos linha a linha: render do passo "Prazo" e o rascunho (`services.tsx:151-175`, `:227-267`).

## `requisicoes-m4-manutencao/`

1. **Máquina parada e urgência:** a regra deveria impedir baixar a urgência enquanto `machine_down` estiver ligado? E desligar deveria restaurar a urgência anterior? Hoje nenhuma das duas coisas acontece.
2. **Escalonamento:** em M2 viagem urgente dispara `GESTOR_URGENT`. Uma máquina parada, que costuma ser mais crítica, não dispara nada em M4. Intencional?
3. **Sem data desejada:** `desired_date = null` em todo M4. Os relatórios, o SLA e a Cotação toleram `null`? Não verifiquei.
4. **Quem usa `machine_down`, `equipment_tag` e `maintenance_type`?** Nenhum código fora da rota os lê. Analytics, Cotação e Aprovação mostram essa informação?
5. **Título com o enum cru:** `— CORRETIVA` no título e nas notificações é intencional, ou o rótulo "Corretiva" era o desejado?
6. **Autorização da edição:** `updateRequisition` sem token (igual M1 a M3).
7. **Auditoria no cliente:** igual a M2 e M3.
8. **Edição que não se desliga ao cancelar:** o `resetForm` de M4 (`:230-242`) também não limpa `editMode`/`editReqId`; mesmo padrão registrado em M1 a M3. Não reproduzido. 🟡
9. **Testes:** não há teste de rota para M4 em `src/routes/__tests__`. 🔴
10. **Cobertura:** `maintenance.tsx` foi lido por inteiro. Falta ler como a Cotação, a Aprovação e o PDF tratam M4.

## `requisicoes-m5-frete/`

1. **Prazo de 7 dias:** deve bloquear em vez de só avisar? O aviso também aparece (como toast) em edições. Intencional?
2. **Datas inconsistentes:** a descarga só é limitada pelo calendário. Mudar a coleta para depois da descarga já escolhida passa sem erro. Revalidar no envio?
3. **Valor declarado e seguro:** o `<input type="number">` entrega `"1234.567"` e `parseBRLNumber` lê um ponto seguido de 3 dígitos como milhar (vira 1234567). Quem digita três casas decimais ganha um valor mil vezes maior. 🟡 Não…
4. **Seguro de 0,5%:** a taxa é fixa no código. Vem de contrato ou política? O valor é usado por alguém além da tela? (busca em `src/` só acha `insurance_cost` no PDF.)
5. **Campos que sobram (RN-11 e RN-22):** limpar `elevatorItems`, serviço de transporte e Munck quando o interruptor ou o tipo é desfeito?
6. **Fotos:** falha de upload silenciosa, limite de 5 MB não validado, sem remoção na edição, arquivos órfãos se o `INSERT` falhar, mesmo bucket de documentos de viagem. Qual política de retenção e de acesso vale?
7. **Nome do campo `cargo_photo_path`:** guarda a foto do **local de descarga**. Manter o nome ou renomear?
8. **Resumo para Cotação:** o cotador não vê valor declarado, fragilidade, datas, horários, restrições, prefeitura nem fotos. É falta ou escolha?
9. **Autorização da edição:** `updateRequisition` sem token (igual M1 a M4).
10. **Auditoria no cliente:** igual a M2 a M4.
11. **Edição que não se desliga ao cancelar:** o `resetForm` de M5 (`:564-616`) também não limpa `editMode`/`editReqId`/`editEdition`; mesmo padrão de M1 a M4. Não reproduzido. 🟡
12. **Telefone do recebedor:** sem máscara, sem validação, e é o contato usado por quem faz a entrega.
13. **Testes:** não há teste de rota para M5. Há teste do bloco M5 do PDF (`template.test.ts:100`); não achei teste de `getM5SummaryItems`. 🔴
14. **Cobertura:** `freight.tsx` e `m5-freight-summary.ts` foram lidos por inteiro. Falta ler o uso do resumo dentro de `quoting.tsx`, `approval.tsx` e `purchasing.tsx`, e como a Cotação trata M5 além do resumo.
15. **`code-analysis.md` L7:** corrigir a nota de que `additional_equipment` não aparece (RN-39).

## `requisicoes-m6-locacao/`

1. **ART:** a seção é "opcional" e a situação nasce como "precisamos emitir". Quem trata a ART depois (Compras? Segurança do trabalho)? O valor padrão é intencional? A lista `ART_REQUIRED_CATEGORIES` (5 itens) é a política vigente…
2. **Indução de segurança só com ART:** a pergunta "a obra exige indução?" aparece apenas se há equipamento com ART. Uma betoneira numa obra com indução obrigatória não registra isso.
3. **Revisão incompleta:** o passo de Revisão não mostra ART, indução nem norma. Intencional?
4. **Locação longa:** o aviso fala em "contrato especial"; algum processo trata `long_rental`? Ninguém lê o campo fora da rota (busca em `src/`). 🟡
5. **0 dia(s):** locação de um único dia (início = término) grava `rental_days = 0` e título "0 dia(s)". Contar o dia inicial era o desejado?
6. **PDF e Movimentações com categorias cruas:** `GUINDASTE + ANDAIME` em vez de "Guindaste + Andaime Tubular"; o PDF não traz obra, ART, indução nem norma. Falta ou escolha?
7. **Cotação, Aprovação e Compra sem resumo de M6:** o cotador vê categorias, período e ART? (M5 tem resumo próprio, M6 não.)
8. **Autorização da edição:** `updateRequisition` sem token (igual M1 a M5); a regra de 50 caracteres e o prazo de término só valem na tela.
9. **Auditoria no cliente:** igual a M2 a M5.
10. **Norma do cliente:** falha de upload silenciosa; sem limite de tamanho; arquivo órfão se `needsArt` virar falso (RN-13) ou se o `INSERT` falhar; sem remoção na edição; mesmo bucket dos documentos de viagem. Qual política vale?
11. **Quantidade única:** um pedido de "2 guindastes + 1 gerador" vira quantidade 2 para tudo? Como o comprador sabe?
12. **Efeito de carga com a sessão:** o efeito que carrega o ticket para edição/duplicação depende de `session` (`:268`). Se a sessão for renovada com `?edit=` ainda na URL, o efeito pode rodar de novo e reabrir o diálogo, sobrescr…
13. **Testes:** não há teste de rota para M6; `modules.test.tsx:67` só confere o formato do número do ticket. 🔴
14. **Cobertura:** `rental.tsx` foi lido por inteiro. Falta ler como Cotação, Aprovação e Compra tratam M6, e o restante de `movimentacoes.tsx`.

## `vpclick/`

1. 🔴 **Função sem autenticação**, com chaves de serviço de dois projetos: qualquer um cria tarefas no VP Click ou muda o status de tarefas reais; depende da mesma abertura da página pública do link rápido.
2. 🔴 **Chave de serviço do VP Click** com poder total sobre outro projeto; escopo e rotação desconhecidos.
3. 🔴 **Falha invisível:** sem chave, sem lista, sem e-mail correspondente ou com VP Click fora do ar, nada é criado e ninguém é avisado; o status devolvido é sempre `ok`.
4. 🟡 **Corrente quebrável:** se uma tarefa não for criada, as etapas seguintes não acham a anterior; reabertura e reenvio criam tarefas novas sem fechar as antigas.
5. 🟡 **Eventos sem ator na trilha de auditoria** (e dentro do teto de 5 000 eventos do Monitor/Movimentações); aparecem no PDF.
6. 🟡 **Aprovação sem alçada:** `V2` avisa **todos** os aprovadores, não só os da alçada do valor (o WhatsApp usa a alçada); `V1` usa `comprador` enquanto o WhatsApp usa `cotador`.
7. 🟡 **Padrões fixos** (URL, lista, base de links) e cache de lista até reiniciar; escolha da "primeira lista" sem ordem.
8. 🟡 **Entrada sem limite de tamanho** e `requisitionId` sem formato de uuid.
9. 🟡 **Status em texto** com acento precisam existir no VP Click; sem verificação.
10. 🔴 **Cobertura:** o VP Click é outro sistema (esquema das tabelas `workspaces`, `lists`, `tasks`, `profiles` não está no repositório); não há testes; o estado real em produção (chave configurada? tarefas sendo criadas?) é descon…

## `whatsapp-sla-links-rapidos/`

1. 🔴 **Função de avisos sem autenticação**: qualquer um envia mensagens pelo número da empresa, com texto livre, e dispara emissão de links. Corrigir exige outra forma de autorizar a página pública.
2. 🔴 **Aviso de SLA com chave vazia no SQL**: o repositório marca "PREENCHER"; se a produção não tiver sido ajustada, os avisos só são "pulados" e os tickets marcados como notificados. Estado real desconhecido.
3. 🔴 **Credenciais e endereços fixos no código/SQL** (IP em HTTP sem TLS, instância, bases de URL diferentes entre app e SQL).
4. 🟡 **Avisos dependem do navegador**: perder a conexão ou fechar a página após a ação cancela o aviso; sem fila nem reenvio.
5. 🟡 **Autoaprovação possível pelo link** (a função não compara aprovador e solicitante) e links antigos continuam válidos quando outro é emitido.
6. 🟡 **Três cópias das regras** (metas de SLA, limites de alçada, "24 horas") e **definição de vencido diferente** entre Monitor e SQL.
7. 🟡 **Sem deduplicação** dos avisos; `sent` do SLA não confirma entrega; telefone sem código do país.
8. 🟡 **Conteúdo sem escape ou limite** (título, motivo, nome) nas mensagens.
9. 🟡 **Nenhum aviso de atraso ao responsável** (gestor, cotador, comprador, aprovador), só ao solicitante; atraso maior que 7 dias nunca avisa.
10. 🟡 **Nome `COMPRADOR_COTAR` envia ao papel `cotador`**; um usuário sem esse papel não recebe.
11. 🔴 **Testes**: só as duas montagens de mensagem têm; `quick-link.server.test.ts` não foi aberto; a função de decisão e o SLA em SQL não têm teste.
12. 🔴 **Cobertura**: a unit `aprovacao` cobre o lado do V3 do link; a emissão de links só no `APROVACAO_PENDENTE`; o conteúdo exato das chamadas em cada tela (`approval.tsx` com 12 chamadas) não foi lido aqui.

> Total de itens listados: 314.
