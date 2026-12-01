# auditoria-e-logs

> Spec `requirements.md` da unit **Auditoria e Logs**: tradução das ações da trilha `audit_logs` (`src/lib/audit-actions.ts`) e o **Monitor SLA** (`/logs`), que lê a trilha e mostra médias por etapa, gargalos e tickets ativos.
> Fontes lidas por inteiro: `src/lib/audit-actions.ts` (67 linhas), `src/features/logs/api.ts` (430), `src/routes/logs.tsx` (414). Conferidos: `database/001` (tabela), `002` (gatilho, políticas), `src/components/app-sidebar.tsx:103`, `src/features/logs/__tests__/product-codes.test.ts` (3 casos, só a contagem).
> Fora do escopo (outras units): a escrita dos eventos (cada fluxo grava os seus), a tela de investigação `/movimentacoes` e o PDF (consumidores de `ACTION_INFO`), as metas de SLA (`analytics`).
> Legenda: 🟢 confirmado no código · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Visão Geral

A trilha de auditoria é a tabela `audit_logs` (ação, requisição, ticket, ator, detalhes JSON, data). Esta unit faz duas coisas: (1) mantém o **dicionário único** que traduz cada código de ação em rótulo em português e em etapa (`ACTION_INFO`); (2) entrega o **Monitor SLA**, uma tela de leitura que, a partir da trilha e das requisições, calcula a média real de cada etapa, lista os tickets abertos com seu andamento contra a meta e destaca os gargalos. A investigação detalhada (busca, linha do tempo, exportação) foi movida para `/movimentacoes`; o monitor só leva até lá por clique. 🟢

## Responsabilidades

- Traduzir ação → rótulo e ação → etapa (`GESTOR`, `COTAÇÃO`, `APROVAÇÃO`, `COMPRA`, `RECEBIMENTO`), numa só fonte usada por timeline, Movimentações e PDF. 🟢
- Calcular a média de horas de cada etapa a partir de instâncias concluídas, com status contra a meta. 🟢
- Listar os tickets abertos com tempo total, tempo na etapa atual, responsável e status (no prazo, em risco, excedido). 🟢
- Listar até 10 gargalos (etapa atual acima da meta), com responsável, recomendação e sinal de escalonamento. 🟢
- Montar uma linha do tempo enriquecida (descrição, etapa, ator, papel, departamento, tempo desde o evento anterior, status de SLA) e um mapa de metadados por ticket (título, solicitante, status, módulo, códigos de produto M1). 🟢
- Sintetizar o evento de criação de requisições que não têm nenhum evento. 🟢
- Atualizar o monitor sozinho a cada 60 s e levar o clique no ticket à tela de Movimentações. 🟢

## Regras de Negócio

### Dicionário de ações

- **RN-01** — `ACTION_INFO` tem **24 ações** mapeadas (21 com etapa, 3 sem: `STATUS_CHANGED`, `VPCLICK_TASK_CREATED`, `NOTES_ADDED`). 🟢 (`audit-actions.ts:25-56`)
- **RN-02** — Rótulo de ação não mapeada: o código com `_` trocado por espaço, em minúsculas como veio (ex.: `m1 items quote completed` seria o texto cru). 🟢 (`actionLabel`, `:60-62`)
- **RN-03** — **Etapa de ação não mapeada ou sem etapa: `GESTOR`.** Ou seja, `STATUS_CHANGED`, `NOTES_ADDED` e qualquer ação nova aparecem como etapa Gestor na timeline e usam a meta de 24 h. 🟢 (`actionStage`, `:65-67`); o comentário do tipo diz que essas ações "não contam pra SLA de nenhum estágio", mas o código as atribui ao Gestor. 🔴 divergência entre comentário e comportamento
- **RN-04** — `GESTOR_APPROVED` é rotulada "Ciência confirmada pelo gestor": o gestor dá ciência, não aprova valor; a aprovação financeira é da etapa APROVAÇÃO por alçada. 🟢 (comentário e rótulo, `:11-15`, `:27`). Já `GESTOR_REJECTED` continua "Reprovada pelo gestor". 🟡 vocabulário inconsistente
- **RN-05** — `APPROVAL_REQUESTED` ("Enviada para aprovação") e `QUOTATION_PRICE_CORRECTED` pertencem à etapa **COTAÇÃO**, não à APROVAÇÃO: o envio fecha a cotação. 🟢 (`:42-46`)
- **RN-06** — Os códigos usados em `audit_logs.action` por todo o código **não são conferidos** contra `ACTION_INFO`: não há teste nem tipo restrito; uma ação nova sem mapa cai no fallback silenciosamente. 🟡 (ausência de teste; `ACTION_INFO` é `Record<string, ...>`)

### Acesso

- **RN-07** — A rota `/logs` **não tem `AccessGuard`**. O item "Monitor SLA" só aparece no menu para `admin`; o endereço abre para qualquer usuário logado. 🟢 (`logs.tsx` sem guarda; `app-sidebar.tsx:103`)
- **RN-08** — `getLogsOverview` exige **token válido** (`verifyAccessToken`) mas **não verifica papel**. Roda com chave de serviço (ignora RLS): qualquer usuário autenticado recebe nomes de solicitantes, títulos, responsáveis, SLA e códigos de produto de **todas** as requisições da empresa. 🟢 (`api.ts:164`, comentário `:161-163`). A política RLS da tabela (`audit_logs_select_authorized`) limita o acesso direto a `admin` ou a quem pode ver a requisição, mas a server function a contorna. 🟢 (`database/002:349-356`)
- **RN-09** — O comentário do servidor trata como corrigido o acesso **sem sessão**; o acesso **sem papel** é a lacuna que sobra. 🟢

### Leitura de dados

- **RN-10** — Leituras com chave de serviço e tetos fixos: 10 000 requisições, **5 000 eventos** (os mais recentes), 1 000 perfis, 5 000 papéis, 10 000 cotações, 10 000 requisições M1 (códigos). Estourar o teto **não gera aviso**. 🟢 (`api.ts:167-180`)
- **RN-11** — **Efeito do teto de 5 000 eventos:** requisições cujos eventos são todos mais antigos que a janela dos 5 000 mais recentes ficam "sem eventos" e recebem o evento de criação sintético; e etapas que dependem de eventos antigos (ex.: `APPROVAL_GRANTED` de um ticket em COMPRA) deixam de ser encontradas, caindo na data de criação como início. Médias, tempos de etapa e gargalos ficam distorcidos à medida que a base cresce. 🟡 (decorre de `:172`, `:193-206`, `:284-291`) 🔴 sem medição do volume real
- **RN-12** — As leituras usam `supabaseRest`, que lança erro se a chamada falhar; a função usa `?? []` por segurança, mas falha de rede derruba a chamada inteira (sem resultado parcial). 🟢 (`:182-185`; ver unit `autenticacao-e-papeis`/`supabase-rest`)
- **RN-13** — **Evento de criação sintético:** para toda requisição **sem nenhum evento** com `requisition_id`, cria-se em memória `REQUISITION_CREATED` com ator = solicitante e data = criação. Não grava nada no banco. Motivo: M2–M6 gravam a requisição e o evento em dois inserts HTTP sem transação; se o segundo falha, o ticket sumiria de Movimentações. 🟢 (`:187-206`)
- **RN-14** — Eventos sem `requisition_id` (só `ticket_number`) entram na timeline mas **não** entram em durações nem em tempos de etapa. 🟢 (`:234-238`, `:371-376`)

### Médias por etapa

- **RN-15** — Instâncias concluídas por requisição, usando o **primeiro** evento de cada ação (`find` em ordem cronológica): GESTOR = criação → `GESTOR_APPROVED`; COTAÇÃO = `GESTOR_APPROVED` → `APPROVAL_REQUESTED`; APROVAÇÃO = `APPROVAL_REQUESTED` → `APPROVAL_GRANTED` **ou** `APPROVAL_REJECTED` (o que existir, preferindo o aprovado); COMPRA = `APPROVAL_GRANTED` → `PURCHASE_CONFIRMED`; RECEBIMENTO = `PURCHASE_CONFIRMED` → `RECEIPT_REGISTERED`. 🟢 (`:242-265`)
- **RN-16** — Ciclos repetidos (devolução, reprovação seguida de reenvio) contam só o primeiro evento de cada ação. 🟡 (decorre de `find`)
- **RN-17** — **Sem filtro de período:** a média usa todas as requisições lidas, ao contrário do Analytics, que recorta por janela. O comentário diz "mesma regra do Analytics", mas só a lógica de instâncias é igual. 🟢 (`:252-265`; comparar `analytics`)
- **RN-18** — Média em horas com uma casa; sem amostra, média `0`, contagem `0` e status `ok` (a tela mostra "—"). 🟢 (`:266-279`, `logs.tsx:144-146`)
- **RN-19** — Status da média: `breach` se média `>=` meta; `warning` se `>=` 75 % da meta; senão `ok`. Metas vêm de `STAGE_TARGETS` (do Analytics): 24/72/72/48/168 h. 🟢 (`:270-277`)
- **RN-20** — **Limiares inconsistentes:** a média e a linha do tempo usam `>=` meta; o gargalo e o status do ticket usam `>` meta. O 75 % também varia (`>=` na média e na linha do tempo, `>` no ticket). 🟢 (`:273-275`, `:320`, `:325`, `:381`)

### Tickets ativos e gargalos

- **RN-21** — Tickets abertos: `status` em `GESTOR`, `ABERTO`, `COTAÇÃO`, `APROVAÇÃO`, `COMPRA`, `RECEBIMENTO`. 🟢 (`:282`)
- **RN-22** — Etapa atual e início: `GESTOR` → criação; `ABERTO`/`COTAÇÃO` → etapa COTAÇÃO, início em `GESTOR_APPROVED` (ou criação); `APROVAÇÃO` → `APPROVAL_REQUESTED`; `COMPRA` → `APPROVAL_GRANTED`; qualquer outro status aberto → `RECEBIMENTO`, início em `PURCHASE_CONFIRMED`. Início ausente cai na data de criação. 🟢 (`:283-292`)
- **RN-23** — Meta total do ciclo = soma das metas das etapas (**384 h**). `slaPct` = horas desde a criação ÷ 384 × 100, com uma casa; mostrado sem casas decimais e com barra limitada a 100 %. 🟢 (`:142`, `:319`, `logs.tsx:327`)
- **RN-24** — Status do ticket: **excedido** se a etapa atual passou da meta **ou** o ciclo total chegou a 100 %; **em risco** se a etapa passou de 75 % **ou** o ciclo chegou a 75 %; senão **no prazo**. 🟢 (`:320-327`)
- **RN-25** — **Gargalo** = ticket aberto cuja etapa atual passou da meta; **escalonamento** quando passou do **dobro** da meta. A lista é ordenada por `horas/meta` decrescente e cortada em **10**. A tela mostra "N tickets" com o total devolvido (no máximo 10), sem informar quantos foram cortados. 🟢 (`:347-366`, `:423`)
- **RN-26** — A lista de tickets ativos vem ordenada por `horas na etapa / meta` decrescente e **não tem limite**. 🟢 (`:365`)
- **RN-27** — **Responsável por etapa:** GESTOR = o aprovador da requisição (`approver_id`), ou "Gestor não designado"; COTAÇÃO e COMPRA = o comprador da cotação, ou "Equipe de Compras"; APROVAÇÃO = "Aprovador da alçada" (texto fixo, não resolve pessoa); RECEBIMENTO = "Almoxarifado". 🟢 (`:294-309`)
- **RN-28** — Recomendação fixa por etapa (lembrar gestor, cobrar propostas, lembrar aprovador, concluir compra, confirmar entrega). Texto estático; **não dispara ação** nem notificação. 🟢 (`:17-23`, `logs.tsx:231-234`)
- **RN-29** — O "escalonamento necessário" é só um selo visual; nada notifica ou encaminha. 🟡 (nenhum envio nesta unit; ver `whatsapp-sla-links-rapidos` para o aviso real)
- **RN-30** — A chave de linha e de lista é o **número do ticket**; em tickets duplicados (se existissem) a tela repetiria chave. 🟡 (`logs.tsx:180`, `:305`)

### Linha do tempo enriquecida

- **RN-31** — A timeline exclui `VPCLICK_TASK_CREATED` (ruído técnico) mas `totalEntries` conta só as visíveis. 🟢 (`:369`, `:427`)
- **RN-32** — Limite de eventos: `entriesLimit` inteiro de 1 a 2000, padrão 200. O Monitor pede **1** (não usa a lista). 🟢 (`:157`, `logs.tsx:84`)
- **RN-33** — Tempo decorrido de um evento = diferença para o evento anterior **da mesma requisição** (ou para a criação se for o primeiro), mínimo 0; status de SLA do evento compara esse tempo com a meta da **etapa da ação**: `breach` se `>=` meta, `warning` se `>=` 75 %. Ações sem etapa usam a meta do GESTOR (RN-03). 🟢 (`:370-382`)
- **RN-34** — O ator é um **nome** (`actor_name`); papel e departamento vêm de **casar o nome com `profiles.full_name`** ignorando caixa e espaços. Nomes repetidos pegam o último perfil carregado; nomes diferentes dos do perfil resultam em "—". Ausência de ator = "Sistema". 🟢 (`:214-216`, `:383-399`); o `actor_id` do evento **não é usado**. 🔴
- **RN-35** — Papel exibido = o de maior prioridade entre admin, aprovador, comprador, almoxarife, solicitante; qualquer outro papel (como o `gestor`) não aparece e vira "—". 🟢 (`:144-151`, `:225-230`)
- **RN-36** — Descrição = rótulo da ação, mais " — N fornecedores" quando `details.suppliers_count` é numérico. Outros campos de `details` são ignorados. 🟢 (`:386-395`)
- **RN-37** — Módulo do evento: o da requisição; se não existir, os **2 primeiros caracteres do número do ticket** (ou `??`). 🟡 (`:393`)
- **RN-38** — `ticketMeta` traz **todas** as requisições lidas (até 10 000), mesmo quando o chamador não usa; os códigos de produto vêm só do M1 (`items[].product_code` ou, no formato antigo, `product_code` na raiz), sem vazios nem duplicados. 🟢 (`:130-135`, `:406-419`; `product-codes.test.ts`)

### Tela

- **RN-39** — Atualização: carrega ao entrar e depois **a cada 60 s**, silenciosamente (sem spinner); cancela ao sair. 🟢 (`logs.tsx:75-99`)
- **RN-40** — **Falha de carga é engolida:** um erro só vai para `console.error`; sem dados anteriores, a tela fica com o cabeçalho e **nenhuma mensagem de erro nem botão de tentar de novo**; com dados anteriores, mostra os antigos sem aviso de defasagem. 🟢 (`logs.tsx:87-91`)
- **RN-41** — Filtro de status (todos, no prazo, em risco, excedido) é local; clique em ticket ou gargalo abre `/movimentacoes?ticket=<número>`. 🟢 (`logs.tsx:101-107`)
- **RN-42** — Formatação: `formatSla` mostra "X dias Yh" (cartões de ticket e gargalo) e `formatMetricAvg` mostra "Xd Yh" (média por etapa). Horas `0` aparece como "0h". 🟢 (`logs.tsx:43-58`)
- **RN-43** — A tela não mostra "última atualização" apesar de o servidor devolver `generatedAt`. 🟢
- **RN-44** — Datas usam `toLocaleString`/`toLocaleDateString` com `pt-BR` no **fuso do navegador**; as horas decorridas são calculadas no servidor em tempo absoluto (sem fuso). 🟢

### Trilha de auditoria (tabela)

- **RN-45** — `audit_logs` tem `requisition_id` com **`on delete cascade`**: apagar uma requisição apaga sua trilha. 🟢 (`database/001:170`)
- **RN-46** — `actor_id` e `actor_name` são **preenchidos por gatilho** (`set_audit_actor`) a partir do usuário da sessão; `actor_id` referencia `auth.users` com `on delete set null`. 🟢 (`database/002:148-152`)
- **RN-47** — A política de **inserção** permite a qualquer autenticado inserir evento com `actor_id` nulo ou igual ao seu id, **sem checar** que o `requisition_id` seja de uma requisição que ele possa ver nem que a ação seja uma das conhecidas. Qualquer usuário logado pode, em princípio, gravar eventos falsos em qualquer requisição (que passam a aparecer no monitor e na timeline). 🟢 (`database/002:358-364`) 🟡 impacto prático
- **RN-48** — Não há política de `update` nem `delete` para usuários e o `grant` é só `select, insert`: a trilha é de acréscimo apenas, para o navegador. A chave de serviço pode alterar. 🟢 (`database/002:27`) 🟡 sem prova de que nenhuma server function altera

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Traduzir ação em rótulo e etapa por uma única fonte | Must | Timeline, Movimentações e PDF mostram o mesmo texto para a mesma ação |
| RF-02 | Calcular média por etapa com contagem e status | Must | Cinco cartões; sem amostra mostram "—" |
| RF-03 | Listar tickets abertos com tempo total e da etapa, responsável e status | Must | Tabela ordenada pelo mais atrasado na etapa |
| RF-04 | Destacar gargalos com recomendação e escalonamento | Must | Etapa acima da meta aparece; acima do dobro mostra "Escalonamento necessário" |
| RF-05 | Filtrar tickets ativos por status | Should | Os quatro botões filtram sem nova chamada |
| RF-06 | Levar do ticket à tela de Movimentações | Should | Clique abre `/movimentacoes` já filtrada no ticket |
| RF-07 | Atualizar sozinho a cada 60 s | Should | Dados mudam sem recarregar; erro não derruba a tela |
| RF-08 | Sintetizar evento de criação ausente | Must | Requisição sem eventos aparece com "Requisição criada" |
| RF-09 | Devolver a linha do tempo enriquecida com limite configurável | Should | `entriesLimit` de 1 a 2000; `VPCLICK_TASK_CREATED` não aparece |
| RF-10 | Devolver metadados por ticket (título, solicitante, status, módulo, códigos de produto) | Should | `ticketMeta[ticket]` completo; M1 traz os códigos únicos |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Segurança | Token obrigatório na server function | `api.ts:164` | 🟢 |
| Segurança | **Sem checagem de papel** na função e na rota; dados de todos os tickets a qualquer logado | `api.ts:160-164`; `logs.tsx` | 🟢 |
| Segurança | Inserção em `audit_logs` aberta a qualquer autenticado, sem checar a requisição | `database/002:358-364` | 🟢 |
| Integridade | Trilha só de acréscimo para o navegador (`select, insert`) | `database/002:27` | 🟢 |
| Integridade | Exclusão da requisição apaga a trilha (`cascade`) | `database/001:170` | 🟢 |
| Performance | Seis leituras em paralelo; tudo calculado em memória por chamada | `api.ts:167` | 🟢 |
| Performance | Monitor repete a chamada completa a cada 60 s, por usuário, e recebe `ticketMeta` que não usa | `logs.tsx:94`; `api.ts:410-419` | 🟢 |
| Escalabilidade | Tetos 5 000 eventos / 10 000 requisições distorcem os números quando a base crescer | `api.ts:169-179` | 🟡 |
| Disponibilidade | Falha de qualquer uma das leituras derruba a chamada; a tela só registra no console | `api.ts:167`; `logs.tsx:87-91` | 🟢 |
| Observabilidade | Sem aviso de dados cortados, sem "atualizado em" | `api.ts:421-429` | 🟢 |
| Testabilidade | Só a extração de códigos de produto tem teste; cálculo de etapas, gargalos e rótulos não | `__tests__/product-codes.test.ts` | 🟢 |

> Inferido a partir do código. Validar com a operação e com quem administra o banco.

## Critérios de Aceitação

```gherkin
Dado uma requisição M3 criada sem nenhum evento na trilha
Quando o Monitor ou a timeline é carregado
Então aparece "Requisição criada" no momento da criação, feito pelo solicitante
  E nada é gravado no banco

Dado um ticket em COMPRA há 60 horas (meta 48)
Quando o Monitor é carregado
Então ele aparece em Gargalos, com "+25% acima da meta"
  E não mostra "Escalonamento necessário" (menos de 96 horas)

Dado um ticket em COTAÇÃO há 150 horas (meta 72)
Quando o Monitor é carregado
Então "Escalonamento necessário" aparece no gargalo

Dado uma ação nova sem entrada em ACTION_INFO
Quando ela aparece na timeline
Então o rótulo é o código com espaços e a etapa mostrada é GESTOR

Dado um usuário logado sem papel de admin
Quando ele abre /logs pelo endereço
Então hoje a tela abre e mostra os dados de toda a empresa   # comportamento atual, ver lacuna 1

Dado que a chamada ao servidor falha
Quando o Monitor carrega pela primeira vez
Então hoje a tela fica sem conteúdo e sem mensagem   # comportamento atual, ver lacuna 5
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Dicionário único de ações | Must | Evita rótulo e etapa divergentes em três telas |
| Médias, tickets ativos e gargalos | Must | Razão de ser do monitor |
| Evento de criação sintético | Must | Impede ticket "sumir" quando o segundo insert falha |
| Atualização automática | Should | Conveniência; sem ela o usuário recarrega |
| Filtro de status, clique para Movimentações | Should | Navegação |
| Códigos de produto no `ticketMeta` | Should | Atende a busca em Movimentações |
| Escalonamento com ação real | Could | Hoje só visual |

> Prioridade inferida por posição no fluxo e pelo uso nas telas vizinhas.

## Lacunas e Riscos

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
13. 🔴 **Cobertura**: as ações realmente gravadas por cada fluxo (e suas `details`) não foram enumeradas aqui; a lista de 24 ações vem do dicionário, não de uma varredura das inserções. `movimentacoes.tsx` (consumidor principal) pertence a outra unit.

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `src/lib/audit-actions.ts` | `ACTION_INFO`, `actionLabel`, `actionStage` | 🟢 |
| `src/features/logs/api.ts` | `getLogsOverview` (leituras, evento sintético, médias, ativos, gargalos, timeline, `ticketMeta`) | 🟢 |
| `src/features/logs/api.ts` | `extractProductCodes`, `hoursBetween`, `round1`, `primaryRole`, `currentStageOf`, `responsibleFor` | 🟢 |
| `src/routes/logs.tsx` | `LogsPage`, `formatSla`, `formatMetricAvg`, `metricColor` | 🟢 |
| `src/features/logs/__tests__/product-codes.test.ts` | casos de `extractProductCodes` | 🟡 (só a contagem) |
| `database/001_initial_schema.sql`, `002_auth_roles_rls.sql` | tabela, gatilho `set_audit_actor`, políticas | 🟢 |
| `src/components/app-sidebar.tsx` | visibilidade do menu (só admin) | 🟢 |
