# administracao

> Spec `requirements.md` da unit **Administração** (painel `/admin`: usuários, papéis, alçadas de aprovação por pessoa, limites de alçada por valor, departamento, aprovador designado, WhatsApp, gestores de departamento, inativação e exclusão de contas).
> Fontes lidas: `src/routes/admin.tsx` (1241 linhas, por inteiro), `src/features/admin/api.ts` (179), `client.ts` (167) e `server.ts` (92), por inteiro; `src/lib/approval.ts` (42), `src/lib/auth-token-client.ts` (13); `database/010`, `016` e `026` por inteiro, `004_user_roles_tier_settings.sql` (`settings`), e as chaves estrangeiras de `001`, `010`, `014`, `015`, `024` e `036` (por busca). Do `whatsapp/server.ts` só a função `getTierThresholds` (`:228-237`).
> Fora do escopo (outras units): como os papéis e a RLS valem na prática (`autenticacao-e-papeis`), o uso do aprovador designado e do gestor na etapa `GESTOR` (`gestor-departamento`), o uso da alçada na decisão (`aprovacao`) e no cálculo do nível (`cotacao`), e o envio de WhatsApp (`whatsapp-sla-links-rapidos`).
> Legenda: 🟢 confirmado no código · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Visão Geral

O painel `/admin` tem duas abas: **Usuários e Papéis** (lista, filtros, painel de detalhe por usuário, inativar e excluir) e **Alçadas de Aprovação** (dois limites de valor que definem os níveis 1, 2 e 3). Só o `admin` o vê. 🟢

Ele **não cria usuários**: as contas nascem no Supabase Auth (ou pela entrada do portal) e o gatilho `handle_new_user` cria o perfil com o papel `solicitante` (`autenticacao-e-papeis`); o painel só administra o que já existe. 🟢 (nenhuma chamada de criação de conta ou de convite nos quatro arquivos)

A segurança vem da RLS do banco (`user_roles` e `settings` gravam só `admin`; `profiles` admin ou o próprio) e, nas duas ações que usam a API de administração do Auth, de uma server function com verificação de token e de papel. 🟢

## Responsabilidades

- Listar todos os usuários com papéis, alçada, aprovador designado, departamento e situação, com busca, filtros e duas visões (tabela e por departamento). 🟢
- Conceder e retirar papéis e definir a alçada (1ª, 2ª, 3ª) de cada aprovador. 🟢
- Definir o departamento, o número de WhatsApp e o **aprovador designado** de cada colaborador. 🟢
- Designar e retirar **gestores de departamento**. 🟢
- Inativar (bloquear o login) e reativar contas; excluir contas definitivamente. 🟢
- Definir os limites de valor das alçadas e mostrar a faixa resultante. 🟢

## Regras de Negócio

### Acesso à tela

- **RN-01** — `/admin` **não usa `AccessGuard`**: enquanto a sessão carrega, mostra um indicador; sem o papel `admin`, mostra "Acesso restrito ao administrador." e **redireciona a `/`**, e a tela devolve vazio. O item do menu só aparece para o `admin`. 🟢 (`admin.tsx:133-152`, `app-sidebar.tsx:104`)
- **RN-02** — A página não relê os papéis do próprio usuário depois de uma mudança: se o admin retirar o próprio papel `admin` pela tela, continua na página até recarregar (o contexto só se atualiza em novo login ou recarga). 🟡 (`refreshProfile` não é chamado; ver `autenticacao-e-papeis`)

### Lista de usuários

- **RN-03** — A lista traz **todos** os perfis (ordem por `full_name`) e **todas** as linhas de `user_roles` em duas consultas, sem paginação; cada usuário recebe seus papéis e alçadas; `active` vale `true` salvo `active = false`. 🟢 (`api.ts:22-51`)
- **RN-04** — Filtros no navegador: busca (nome, e-mail ou departamento, sem diferenciar maiúsculas), papel (os sete), situação (todos, ativos, inativos); um contador "N de M usuário(s)"; botão "Atualizar" que recarrega tudo. 🟢 (`admin.tsx:394-407`, `:497-499`)
- **RN-05** — Duas visões: **Tabela** (colunas Usuário, Papéis, Alçada, Aprovador, Departamento, Situação, Ações) e **Por Departamento** (um cartão por departamento, em ordem alfabética `pt-BR` e "Sem departamento" por último, com os gestores do departamento ou "Nenhum designado"). O agrupamento compara o texto do departamento **exatamente** com `department_managers.department`. 🟢 (`:419-431`, `:541-575`)
- **RN-06** — Falta de dado aparece como um alerta âmbar "—" (alçada de aprovador sem nível, usuário sem aprovador, sem departamento); aprovador **sem alçada** não é bloqueado pelo painel. 🟢 (`:410-414`, `:751-771`)
- **RN-07** — As ações atualizam o estado local sem recarregar a lista, para a página não "pular"; erros mostram `toast.error` com a mensagem crua do banco. 🟢 (`:233-237`, e cada `catch`)

### Papéis e alçada por pessoa

- **RN-08** — **Adicionar papel** grava uma linha em `user_roles` (`user_id`, `role`); o painel nunca envia `approval_tier` ao adicionar. Adicionar `aprovador` deixa a alçada **nula** até o admin escolhê-la. 🟢 (`api.ts:55-65`)
- **RN-09** — **Retirar papel** apaga a linha, sem confirmação, pelo ícone de lixeira no painel de detalhe. 🟢 (`api.ts:67-74`, `admin.tsx:914-920`)
- **RN-10** — **Alçada**: define a 1ª, 2ª ou 3ª, ou "Remover alçada", por `UPDATE` de `user_roles` onde `role = aprovador`. Se o usuário não tiver o papel `aprovador`, o `UPDATE` afeta zero linhas **sem erro** (o painel só oferece o menu quando o papel existe). 🟢 (`api.ts:76-86`, `admin.tsx:946-971`)
- **RN-11** — **Aprovador sem alçada não aprova nada** no banco: `can_approve_level` exige `coalesce(approval_tier, 0) >= nível`. O painel não impede nem alerta além do "—" da tabela. 🟢 (`004_approval_tiers_and_admin.sql:19`)
- **RN-12** — **O painel ativo não impõe nenhuma das proteções que existem em código morto:** não exige "pelo menos um papel", não impede o admin de **retirar o próprio papel `admin`** e não exige alçada para aprovador. Essas três regras existem só em `saveAdminUserRolesClient` (`client.ts:70-127`), que **não é chamada** por nenhuma tela. O menu "Ações" só desabilita **inativar** e **excluir** para o próprio usuário. 🟢 (busca de `saveAdminUserRolesClient`; `admin.tsx:724`, `:795`, `:814`)
- **RN-13** — O código morto usa uma lista de **cinco** papéis (sem `cotador` e `expedicao`); a tela viva usa **sete**. 🟢 (`client.ts:18`, `admin.tsx:93-101`)

### Aprovador designado

- **RN-14** — O "Aprovador" de um colaborador é qualquer **usuário** da lista (`approverCandidates = users`), inclusive o próprio colaborador, usuários inativos e quem não tem o papel `aprovador`; grava `profiles.approver_id`. "Remover aprovador" grava `null`. 🟢 (`admin.tsx:884`, `:988-1005`, `api.ts:141-147`)
- **RN-15** — A mensagem de sucesso promete que "as requisições deste colaborador irão para ele". Na verdade, o banco **carimba** o aprovador na requisição **no momento da criação** (`stamp_requisition_approver`, gatilho `BEFORE INSERT`); mudar o aprovador depois não altera as requisições já criadas, **salvo** o preenchimento retroativo da migração `016` (feito uma vez). 🟡 (`016:21-54`; o gatilho só roda na inserção)
- **RN-16** — O gatilho procura o perfil do solicitante por `requester_profile_id` **ou** por e-mail (sem diferenciar maiúsculas) e prefere o `id`. 🟢 (`016:28-35`)
- **RN-17** — Requisições sem aprovador designado seguem a regra do gestor de departamento (unit `gestor-departamento`). 🟢 (`016`, cabeçalho)

### Departamento e gestores

- **RN-18** — **Departamento** é texto livre, aparado; vazio vira `null`. O campo oferece como sugestão (`datalist`) os departamentos já usados por outros usuários, mas aceita qualquer texto. O botão "Salvar" só aparece se o valor mudou. 🟢 (`admin.tsx:276-285`, `:1009-1036`, `api.ts:120-126`)
- **RN-19** — **Gestor de departamento**: o admin escolhe, entre os departamentos já existentes (os de `knownDepartments` que o usuário ainda não gerencia), e clica "Designar"; grava `department_managers (department, manager_user_id)`, com `UNIQUE (department, manager_user_id)`. Sem departamento escolhido: "Informe o nome do departamento." Remover apaga a linha. 🟢 (`admin.tsx:357-381`, `:1062-1114`, `010`)
- **RN-20** — O texto do departamento é a **chave de ligação** entre `profiles.department` e `department_managers.department`; uma variação de digitação ("Logistica" e "Logística") quebra o vínculo e o gestor deixa de ver e decidir as requisições do departamento, inclusive as que ele mesmo cria. O painel só mitiga com a lista de sugestões. 🟢 (comentário em `admin.tsx:874-879`)
- **RN-21** — Renomear um departamento num usuário **não** atualiza `department_managers`; as designações antigas continuam com o texto antigo. 🟡 (`setUserDepartmentClient` só mexe em `profiles`)

### WhatsApp

- **RN-22** — O número é limpo para **só dígitos** (`\D` removido); vazio vira `null`; **sem validação** de tamanho, DDI ou formato. O texto de ajuda mostra o formato `5511999999999`. A migração `026` documenta DDI+DDD+número. 🟢 (`api.ts:130-137`, `026`)
- **RN-23** — O número alimenta os avisos automáticos (ciência do líder, cotação, aprovação por alçada); sem número, o usuário não recebe aviso. 🟢 (`admin.tsx:1038-1039`, `026`)

### Inativar e reativar

- **RN-24** — **Inativar** pede confirmação com `window.confirm` ("O usuário não conseguirá mais entrar no sistema até ser reativado."); **reativar** não pede. O botão é desabilitado para o próprio usuário. 🟢 (`admin.tsx:313-321`, `:795`)
- **RN-25** — A ação chama a server function `setUserActive` com o token de acesso; o servidor valida o token, exige `admin` e, se o alvo for o próprio admin e `active = false`, recusa ("Você não pode inativar a própria conta."). 🟢 (`server.ts:34-47`)
- **RN-26** — O servidor bloqueia o login pela API de administração do Auth (`PUT /auth/v1/admin/users/<id>` com `ban_duration`: `"87600h"` para inativar, `"none"` para reativar) e **depois** grava `profiles.active`. As duas escritas não são atômicas. 🟢 (`server.ts:49-58`)
- **RN-27** — O `ban` impede **novos** logins e renovações; um token de acesso já emitido continua válido até expirar. 🟡 (comportamento do GoTrue, não executado; o login do app não consulta `profiles.active`)

### Exclusão

- **RN-28** — **Excluir** abre um diálogo de confirmação ("Esta ação é irreversível…") e chama `deleteUserAccount`; o botão é desabilitado para o próprio usuário. 🟢 (`admin.tsx:339-355`, `:632-675`)
- **RN-29** — O servidor valida token e `admin`, recusa excluir a própria conta ("Você não pode excluir a própria conta."), solta `profiles.approver_id` que apontam para o alvo, apaga as designações de gestor do alvo e exclui o usuário no Auth (`DELETE /auth/v1/admin/users/<id>`), o que apaga o perfil e os papéis em cascata. 🟢 (`server.ts:63-92`, `001:58`, `:68`)
- **RN-30** — Os dois passos de limpeza antes da exclusão são **redundantes** com as chaves estrangeiras (`profiles.approver_id` é `ON DELETE SET NULL`; `department_managers.manager_user_id` é `ON DELETE CASCADE`). 🟢 (`016:10`, `010:5`)
- **RN-31** — O que **sobrevive** à exclusão, por chave estrangeira `SET NULL`: as requisições (`created_by`, `requester_profile_id` ficam nulos; `requester_name` continua), cotações (`buyer_id`), aprovações (`approver_id`), compras (`buyer_id`), recibos (`received_by`), itens recebidos e a auditoria (`actor_id` fica nulo, `actor_name` permanece). Os **links rápidos de aprovação** do usuário são apagados (`ON DELETE CASCADE`). 🟢 (`001`, `024`, `036`, `015`)
- **RN-32** — **Pode falhar** se o usuário criou lançamentos de "comprado" no Omie: `omie_purchase_orders.created_by` referencia `profiles(id)` **sem** `ON DELETE`, e a exclusão do perfil (em cascata a partir do Auth) violaria a chave estrangeira. O erro chega ao `toast` como texto do Auth. 🟡 (`014:76`; não executado)
- **RN-33** — Depois de excluir, a lista e os gestores locais são atualizados sem recarregar. 🟢 (`admin.tsx:346-347`)

### Limites de alçada

- **RN-34** — Dois valores em `settings` (`tier1_max`, `tier2_max`, texto numérico); padrões **1500** e **3500** na leitura quando a chave não existe e na migração. Nível 1: até `tier1_max`; nível 2: acima dele até `tier2_max`; nível 3: acima. A comparação usa `<=`. 🟢 (`api.ts:90-103`, `approval.ts:35-42`, `004_user_roles_tier_settings.sql:44-47`)
- **RN-35** — Salvar valida `tier1_max > 0` e `tier2_max > tier1_max` ("O limite da 2ª alçada deve ser maior que o da 1ª."), e grava as duas chaves por `upsert` com `updated_at`. 🟢 (`admin.tsx:1135-1150`, `api.ts:105-116`)
- **RN-36** — A tela mostra a faixa de cada alçada; a 2ª começa em `tier1_max + 0,01`. 🟢 (`admin.tsx:1171-1188`)
- **RN-37** — **Mudar os limites não recalcula** o nível das aprovações já criadas: o nível é gravado em `approvals.approval_level` quando a cotação é finalizada. 🟡 (`quotations/client.ts:481`, `:880`, `:1033` calculam e gravam; as aprovações pendentes não foram relidas)
- **RN-38** — Os limites são lidos em vários pontos: cotação (cálculo do nível, em quatro trechos), tela de aprovação (rótulos) e, por **cópia própria** da leitura, no servidor de WhatsApp (`getTierThresholds` com chave de serviço e os mesmos padrões). 🟢 (busca)
- **RN-39** — O aviso na tela ("Certifique-se de que há ao menos um aprovador cadastrado em cada alçada") é só texto; nada verifica. 🟢 (`admin.tsx:1230-1237`)

### Escrita e segurança

- **RN-40** — As gravações do painel (exceto inativar e excluir) vão **direto do navegador** sob RLS: `user_roles` (só `admin` grava), `settings` (só `admin` grava), `profiles` (admin ou o próprio), `department_managers` (`admin_all_dept_managers`; o gestor lê as próprias linhas). Não passam por server function. 🟢 (`api.ts`, `client.ts`, `002`, `004`, `010`)
- **RN-41** — As server functions de administração usam a chave de serviço **depois** de `verifyAccessToken` e de `assertIsAdmin`; o token vai no corpo do `POST`. 🟢 (`server.ts:7-14`, `:43-44`, `:72-73`)
- **RN-42** — **Nenhuma ação do painel grava auditoria** (concessão ou retirada de papel, alçada, aprovador, inativação, exclusão, mudança de limites): não há `audit_logs` nesses arquivos. 🟢 (busca)

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Listar usuários com papéis, alçada, aprovador, departamento e situação | Must | RN-03 a RN-06 |
| RF-02 | Buscar, filtrar e agrupar por departamento | Should | RN-04, RN-05 |
| RF-03 | Conceder e retirar papéis | Must | RN-08, RN-09 |
| RF-04 | Definir a alçada de cada aprovador | Must | RN-10, RN-11 |
| RF-05 | Designar o aprovador de cada colaborador | Must | RN-14 a RN-17 |
| RF-06 | Definir departamento e WhatsApp | Should | RN-18, RN-22, RN-23 |
| RF-07 | Designar e retirar gestores de departamento | Must | RN-19 a RN-21 |
| RF-08 | Inativar e reativar contas | Must | RN-24 a RN-27 |
| RF-09 | Excluir contas | Should | RN-28 a RN-33 |
| RF-10 | Definir os limites das alçadas | Must | RN-34 a RN-39 |
| RF-11 | Restringir o painel ao `admin` | Must | RN-01, RN-40, RN-41 |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Segurança | Gravar papéis, limites e perfis só como `admin` (RLS), no navegador | `002:164-200`, `004_user_roles_tier_settings:26-38`, `010:12-16` | 🟢 |
| Segurança | Inativar e excluir contas exigem token válido e papel `admin` verificado no servidor; o `id` do chamador nunca vem do corpo | `server.ts:7-14`, `:43-44`, `:72-73` | 🟢 |
| Segurança | O painel é só-`admin` na tela, mas sem `AccessGuard`: o conteúdo já está no pacote do navegador | `admin.tsx:133-152` | 🟢 |
| Segurança | Não há trava contra o admin retirar o próprio papel nem deixar um usuário sem papéis | `admin.tsx:914-920`, `client.ts:77-83` (código morto) | 🟢 |
| Integridade | Inativar grava o bloqueio no Auth e depois o perfil, sem atomicidade | `server.ts:49-58` | 🟢 |
| Integridade | O vínculo gestor–departamento depende de texto idêntico | `010:3-7`, `admin.tsx:874-879` | 🟢 |
| Integridade | Limites validados só na tela (`> 0` e `tier2 > tier1`); o banco aceita qualquer texto em `settings.value` | `admin.tsx:1136`, `004_user_roles_tier_settings:9-13` | 🟢 |
| Auditoria | Nenhuma ação administrativa deixa rastro em `audit_logs` | busca por `audit_logs` nos quatro arquivos | 🟢 |
| Desempenho | Lista completa em memória: duas consultas sem paginação, filtros no navegador | `api.ts:22-51`, `admin.tsx:394-407` | 🟢 |
| Usabilidade | Atualizações locais sem recarregar; confirmação forte na exclusão; menu de ações; detalhes num painel lateral | `admin.tsx:233-237`, `:335-355`, `:605-629` | 🟢 |
| Testabilidade | Nenhum teste da unit | busca em `__tests__` | 🟢 |

> Inferido a partir do código. Validar com TI, RH e compras.

## Critérios de Aceitação

```gherkin
Cenário: Acesso do administrador
  Dado um usuário com o papel "admin"
  Quando abre "/admin"
  Então vê as abas "Usuários e Papéis" e "Alçadas de Aprovação"

Cenário: Acesso negado
  Dado um usuário sem o papel "admin"
  Quando abre "/admin"
  Então vê "Acesso restrito ao administrador."
  E é levado a "/"

Cenário: Filtrar usuários
  Dado a lista de usuários
  Quando o admin filtra pelo papel "comprador" e a situação "ativos"
  Então a lista mostra só compradores ativos
  E o contador mostra "N de M usuário(s)"

Cenário: Conceder o papel de aprovador
  Dado um usuário sem o papel "aprovador"
  Quando o admin adiciona "Aprovador"
  Então o papel é gravado com alçada nula
  E a tabela mostra o alerta "—" na coluna Alçada

Cenário: Definir a alçada
  Dado um usuário com o papel "aprovador"
  Quando o admin escolhe "2ª Alçada"
  Então a alçada 2 é gravada
  E aparece "Alçada 2 atribuída."

Cenário: Designar o aprovador de um colaborador
  Dado um colaborador sem aprovador
  Quando o admin escolhe um aprovador
  Então "approver_id" é gravado
  E novas requisições do colaborador são carimbadas com ele

Cenário: Salvar o departamento
  Dado o campo de departamento alterado
  Quando o admin clica em "Salvar"
  Então o departamento é gravado aparado
  E aparece "Departamento atualizado."

Cenário: Designar um gestor
  Dado um departamento existente
  Quando o admin escolhe o departamento e clica em "Designar"
  Então a designação é gravada
  E aparece 'Usuário designado como gestor de "<departamento>".'

Cenário: Gestor sem departamento escolhido
  Dado nenhum departamento selecionado
  Quando o admin clica em "Designar"
  Então vê "Informe o nome do departamento."

Cenário: WhatsApp com máscara
  Dado o número "+55 (11) 99999-9999"
  Quando o admin salva
  Então só os dígitos "5511999999999" são gravados

Cenário: Inativar um usuário
  Dado um usuário ativo que não é o próprio admin
  Quando o admin confirma "Inativar"
  Então o login é bloqueado
  E o perfil fica inativo
  E aparece "Usuário inativado. O login foi bloqueado."

Cenário: Inativar a si mesmo
  Dado o próprio admin na lista
  Quando abre o menu de ações
  Então "Inativar" e "Excluir" estão desabilitados

Cenário: Excluir um usuário
  Dado um usuário que não é o próprio admin
  Quando o admin confirma "Excluir Definitivamente"
  Então a conta é apagada com perfil e papéis
  E as requisições dele permanecem no histórico

Cenário: Limites inválidos
  Dado o limite da 2ª alçada menor ou igual ao da 1ª
  Quando o admin clica em "Salvar alterações"
  Então vê "O limite da 2ª alçada deve ser maior que o da 1ª."

Cenário: Salvar limites
  Dado limites válidos
  Quando o admin salva
  Então as duas chaves são gravadas em "settings"
  E aparece "Alçadas atualizadas com sucesso."
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Papéis e alçada por pessoa | Must | Base da RLS e da aprovação |
| Limites das alçadas | Must | Define o nível de cada compra |
| Aprovador designado e gestores | Must | Etapa `GESTOR` depende deles |
| Inativar e reativar | Must | Único meio de bloquear acesso |
| Lista, busca, filtros e visão por departamento | Should | Operação diária |
| WhatsApp e departamento | Should | Alimentam avisos e vínculo do gestor |
| Excluir conta | Should | Raro e irreversível |
| `saveAdminUserRolesClient`, `listAdminUsersClient` | Won't | Sem chamador |
| Funções de departamento e gestor duplicadas em `api.ts` | Won't | Sem chamador |

> Prioridade inferida por posição no fluxo e por regras explícitas no código. 🟡

## Lacunas (🔴) para validação humana

1. **Proteções só em código morto (RN-12):** o admin pode retirar o próprio papel `admin`, deixar um usuário sem papéis e criar aprovador sem alçada. A tela viva deve repetir as três regras de `saveAdminUserRolesClient`?
2. **Sem auditoria administrativa (RN-42):** quem deu ou tirou um papel, mudou um limite ou excluiu uma conta não fica registrado. Há exigência de rastreabilidade?
3. **Criação de usuário (Visão Geral):** não há convite nem criação pelo painel. Quem cria as contas e define o papel inicial além de `solicitante`? O arquivo `003_assign_roles_template.sql` (não lido por inteiro; a busca mostra e-mails fixos) é o roteiro manual?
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
15. **Código duplicado e morto:** `api.ts` e `client.ts` repetem as funções de departamento e de gestor com nomes diferentes (`setUserDepartment`/`setUserDepartmentClient`, `listDepartmentManagers`/`listDeptManagersClient` etc.); a tela mistura os dois arquivos. `listAdminUsersClient`, `saveAdminUserRolesClient`, `setUserDepartment` e as três funções `*DepartmentManager*` de `api.ts` não têm chamador. 🟢
16. **Rótulos fixos de alçada:** `APPROVAL_LEVEL_LABELS` e `APPROVAL_LEVEL_SHORT_LABELS` em `lib/approval.ts` trazem "R$ 1.500" e "R$ 3.500" escritos no código; só `approvalLevelLabels(limites)` acompanha a configuração. Não verifiquei quais telas usam os fixos. 🟡
17. **Sem paginação:** a lista inteira em memória; crescimento do quadro de usuários.
18. **`window.confirm` nativo ao inativar**, e confirmação própria só na exclusão (inconsistência de interface, anotada no comentário do código).
19. **`department_managers` e `GRANT`:** a migração `010` cria as políticas e não mostra concessão explícita a `authenticated`; depende do padrão do projeto. 🟡
20. **Testes:** não há teste de `admin.tsx`, `api.ts`, `client.ts`, `server.ts` nem de `approval.ts`.
21. **Cobertura:** não li `003_assign_roles_template.sql` por inteiro, a edição de perfil pelo próprio usuário (se existir), os usos de `APPROVAL_LEVEL_*` fora de `lib/approval.ts`, nem o estado de produção das políticas (ADR-016).

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `src/routes/admin.tsx` | `AdminPage`, `UsersTab`, `UsersTableHead`, `UserRow`, `UserDetailContent`, `TiersTab` | 🟢 |
| `src/features/admin/api.ts` | `listUsersWithRoles`, `addUserRole`, `removeUserRole`, `updateApprovalTier`, `getTierThresholds`, `saveTierThresholds`, `setUserDepartment`, `setUserWhatsapp`, `setUserApprover`, `listDepartmentManagers`, `addDepartmentManager`, `removeDepartmentManager` | 🟢 |
| `src/features/admin/client.ts` | `listAdminUsersClient`, `saveAdminUserRolesClient` (sem chamador), `setUserDepartmentClient`, `listDeptManagersClient`, `addDeptManagerClient`, `removeDeptManagerClient` | 🟢 |
| `src/features/admin/server.ts` | `assertIsAdmin`, `authAdminRequest`, `setUserActive`, `deleteUserAccount` | 🟢 |
| `src/lib/approval.ts` | `getApprovalLevelForValue`, `approvalLevelLabels`, `DEFAULT_TIER_THRESHOLDS`, rótulos fixos | 🟢 |
| `src/lib/auth-token-client.ts` | `getAccessToken` | 🟢 |
| `database/010_department_managers.sql` | tabela e políticas de gestor | 🟢 |
| `database/016_collaborator_approver.sql` | `profiles.approver_id`, `profiles.active`, `requisitions.approver_id`, gatilho de carimbo | 🟢 |
| `database/026_profiles_whatsapp_number.sql` | `profiles.whatsapp_number` | 🟢 |
| `database/004_user_roles_tier_settings.sql` | tabela `settings`, políticas, padrões | 🟢 |
| `src/features/whatsapp/server.ts` | `getTierThresholds` (cópia, `:228-237`) | 🟡 |

## Decisões da Revisão (2026-11-29)

> Respostas do usuário à Revisão (`questions.md`). Registradas aqui; o código não foi alterado.

- **P9 — Corrigir (parcial).** O painel deve **auditar** as ações administrativas (papel, alçada, aprovador, departamento, gestor, limites, inativar, excluir). As três proteções do painel ficam **como estão** (decisão confirmada).
- **P10 — Corrigir (parcial).** Corrigir só a **mensagem de sucesso** do aprovador designado (não prometer que 'as requisições deste colaborador irão para ele'); limites e aprovador seguem sem reprocessar o que já existe.
