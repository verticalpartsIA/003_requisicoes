# Fluxo 6 — Acesso, papéis e administração de usuários

> User stories derivadas das units `administracao` e `autenticacao-e-papeis` (`requirements.md`, regras `RN-xx`).
> Papéis: **Usuário** (qualquer pessoa com conta), **Admin**, **Aprovador**, **Gestor de departamento**.
> Legenda: 🟢 confirmado no código · 🟡 inferido · 🔴 lacuna. Referências **AD** = `administracao/requirements.md`; **AU** = `autenticacao-e-papeis/requirements.md`.
> Os papéis existentes são sete: `solicitante`, `cotador`, `comprador`, `aprovador`, `almoxarife`, `expedicao` e `admin`. (🟢 AD RN-13)

## Visão do fluxo

```
Conta criada no portal (SSO) → perfil + papel "solicitante" automáticos
        → admin concede papéis, alçada, aprovador, departamento, WhatsApp → usuário usa as telas que o papel libera
        → admin inativa ou exclui contas e ajusta os limites das alçadas
```

## Épico 1 — Entrar e manter a sessão

### US-01 — Entrar no sistema
**Como** usuário, **quero** entrar com e-mail e senha ou pelo portal, **para** usar as telas do meu papel.
- Critérios de aceite:
  - Dado o login, quando e-mail ou senha estão vazios, então vejo "Informe email e senha para entrar." (AU RN-23) 🟢
  - Dadas credenciais inválidas ou e-mail não confirmado, então vejo a mesma mensagem amigável de credenciais. (AU RN-23) 🟢
  - Dado o portal, então ele redireciona com o token na URL (fluxo `implicit`), e o app detecta a sessão. (AU RN-01) 🟢
  - Dado que entrei, então vou para o destino do parâmetro `redirect` (padrão `/`). (AU RN-24) 🟢
  - Dado que já tenho sessão e abro `/login`, então sou levado a `/`. (AU RN-12) 🟢
  - 🔴 O parâmetro `redirect` aceita qualquer texto, sem checar que seja um caminho interno (AU RN-24, lacuna 3).
  - 🟡 "E-mail não confirmado" aparece como credencial errada (AU lacuna 11).

### US-02 — Manter a sessão sem travar o app
**Como** usuário, **quero** que o app não recarregue sozinho ao voltar para a aba, **para** não perder o que estou fazendo.
- Critérios de aceite:
  - Dado que volto à aba (`SIGNED_IN`) ou o token é renovado (`TOKEN_REFRESHED`) com o mesmo usuário, então o app só atualiza a sessão, sem trocar a tela por "carregando". (AU RN-04) 🟢
  - Dado outro usuário entrando na mesma aba, então perfil e papéis são recarregados e resultados de busca obsoletos são descartados. (AU RN-05) 🟢
  - Dado que a sessão acaba, então perfil, papéis e alçada são zerados na hora. (AU RN-06) 🟢
  - Dada uma abertura lenta, então o app espera a sessão por no máximo 8 segundos e segue sem sessão (vai a `/login`). (AU RN-02) 🟢
  - 🟡 Se a leitura do perfil ou dos papéis falhar, fico com sessão e sem papéis ("Sem papel definido"), sem aviso de erro (AU RN-03, lacuna 14).

### US-03 — Recuperar a senha
**Como** usuário, **quero** recuperar minha senha por e-mail, **para** voltar a entrar.
- Critérios de aceite:
  - Dado "Esqueci minha senha", então informo o e-mail e recebo sempre "Se o email existir, enviaremos um link de recuperação.", sem revelar se a conta existe. (AU RN-25) 🟢
  - Dado o link, então `/reset-password` só mostra o formulário se há sessão de recuperação; senão avisa "Link de recuperação inválido ou expirado.". (AU RN-27) 🟢
  - Dada a nova senha, então precisa ter ao menos 8 caracteres e igual à confirmação; em sucesso, a sessão é encerrada e vou ao login. (AU RN-28) 🟢
  - 🟡 A rota `/forgot-password` só abre para quem já está logado; o recurso real está no diálogo do login (AU RN-14).
  - 🟡 Um evento como `TOKEN_REFRESHED` durante a troca pode zerar o indicador de recuperação e fazer o formulário sumir (AU RN-07, lacuna 4).

### US-04 — Sair do sistema
**Como** usuário, **quero** sair, **para** encerrar minha sessão.
- Dado o botão "Sair", então vejo "Sessão encerrada com sucesso." (ou o erro) e sou levado a `/login`. (AU RN-10) 🟢

## Épico 2 — O que cada papel enxerga

### US-05 — Ver só o que meu papel permite
**Como** usuário, **quero** um menu e telas adequados ao meu papel, **para** não me perder.
- Critérios de aceite:
  - Dado qualquer usuário com ao menos um papel, então os módulos M1 a M7 aparecem. (AU RN-18) 🟢
  - Dados os fluxos, então `admin` vê todos; `/quoting` para `comprador` ou `cotador`; `/purchasing` para `comprador`; `/approval` para `aprovador`; `/receipt` para `almoxarife`. (AU RN-19) 🟢
  - Dado o sistema, então Dashboard vale para todos; Analytics para `admin`, `comprador` ou `aprovador`; Monitor SLA, Movimentações e Admin só para `admin`; Estoque Omie para `admin`, `comprador` ou `almoxarife`. (AU RN-20) 🟢
  - Dado uma tela sem permissão, então vejo o cartão "Acesso restrito" ("Seu perfil não possui permissão para acessar esta área do sistema."), sem redirecionamento. (AU RN-15) 🟢
  - Dado o rodapé, então vejo meu nome, meus papéis (ou "Sem papel definido"), "Sair" e a hora da última atualização do pacote. (AU RN-22) 🟢
  - 🟡 O `admin` não vale por todos os papéis: cada tela precisa listá-lo (AU RN-09); `solicitante` e `expedicao` não têm item de fluxo (AU RN-19).
  - 🔴 O menu não esconde o acesso por URL ou atalho (por exemplo, `/movimentacoes` a partir de V4 e V5); a proteção real vem da RLS do banco (AU RN-16, RN-21).

### US-06 — Receber o papel de solicitante ao nascer
**Como** novo usuário, **quero** já poder pedir requisições, **para** não depender de um admin para começar.
- Dado um novo usuário no Auth, então o banco cria o perfil (nome do metadado, senão o e-mail; departamento; e-mail) e dá o papel `solicitante`. (AU RN-33) 🟢

### US-07 — Ver só as requisições que me cabem
**Como** responsável, **quero** que a visibilidade seja imposta pelo banco, **para** que ninguém veja o que não deve.
- Critérios de aceite:
  - Dada uma requisição, então vê quem a criou, quem a solicitou ou quem tem `admin`, `comprador`, `cotador`, `aprovador` ou `almoxarife`. (AU RN-35) 🟢
  - Dados `solicitante` e `expedicao`, então veem só as próprias requisições. (AU RN-35) 🟢
  - Dados `profiles` e `user_roles`, então cada um lê o próprio; o `admin` lê todos; só o `admin` grava `user_roles`. (AU RN-36) 🟢
  - 🔴 A política deixa o usuário atualizar **qualquer coluna** do próprio perfil, inclusive `department` (que alimenta o escopo do gestor) e `email` (AU lacuna 10).

## Épico 3 — O admin gerencia usuários

### US-08 — Ver e filtrar os usuários
**Como** admin, **quero** ver todos os usuários com papéis, alçada, aprovador, departamento e situação, **para** administrar.
- Critérios de aceite:
  - Dado `/admin`, quando não sou `admin`, então vejo "Acesso restrito ao administrador." e sou redirecionado a `/`. (AD RN-01) 🟢
  - Dada a lista, então vejo todos os perfis (por `full_name`) e seus papéis, sem paginação; `active` vale `true` salvo `active = false`. (AD RN-03) 🟢
  - Dados os filtros, então busco por nome, e-mail ou departamento, filtro por papel e por situação (todos, ativos, inativos), com o contador "N de M usuário(s)". (AD RN-04) 🟢
  - Dadas as visões, então alterno entre "Tabela" e "Por Departamento" (um cartão por departamento, com "Sem departamento" por último). (AD RN-05) 🟢
  - 🟡 Falta de dado aparece como alerta âmbar "—" (alçada, aprovador, departamento); aprovador sem alçada não é bloqueado pelo painel (AD RN-06).
  - 🟡 Retirar meu próprio papel `admin` não me tira da página até recarregar (AD RN-02).

### US-09 — Conceder e retirar papéis
**Como** admin, **quero** dar e tirar papéis, **para** definir quem faz o quê.
- Critérios de aceite:
  - Dado "adicionar papel", então uma linha é gravada em `user_roles`; o painel não envia alçada ao adicionar. (AD RN-08) 🟢
  - Dada a retirada, então a linha é apagada pela lixeira, sem confirmação. (AD RN-09) 🟢
  - 🔴 O painel ativo não impõe as três proteções que existem em código morto: exigir ao menos um papel, impedir o admin de tirar o próprio papel `admin` e exigir alçada para aprovador (AD RN-12).
  - 🔴 Nenhuma ação do painel grava auditoria (papéis, alçada, aprovador, inativação, exclusão, limites) (AD RN-42).

### US-10 — Definir a alçada do aprovador
**Como** admin, **quero** definir a 1ª, 2ª ou 3ª alçada de cada aprovador, **para** ele decidir o nível certo.
- Critérios de aceite:
  - Dado um aprovador, então escolho a alçada ou "Remover alçada" (`UPDATE` em `user_roles` onde `role = aprovador`). (AD RN-10) 🟢
  - Dado um aprovador **sem alçada**, então ele não aprova nada no banco (`can_approve_level` exige `coalesce(approval_tier, 0) >= nível`). (AD RN-11) 🟢
  - Dado que o usuário não tem o papel `aprovador`, então a atualização afeta zero linhas, sem erro; o painel só oferece o menu a quem o tem. (AD RN-10) 🟡
  - Dado o usuário, então sua alçada é o maior `approval_tier` entre as linhas de `aprovador`, ou nula. (AU RN-08) 🟢

### US-11 — Designar o aprovador de um colaborador
**Como** admin, **quero** definir quem aprova as requisições de cada colaborador, **para** a ciência ir à pessoa certa.
- Critérios de aceite:
  - Dado o colaborador, então escolho qualquer usuário da lista como aprovador (inclusive ele mesmo, inativos e quem não tem papel de aprovador) ou removo a designação. (AD RN-14) 🟡
  - Dada a designação, então o banco carimba o aprovador na requisição **no momento da criação**; requisições já criadas não mudam, apesar de a mensagem de sucesso sugerir o contrário. (AD RN-15) 🟢 🔴
  - Dada uma requisição sem aprovador designado, então segue a regra do gestor de departamento (fluxo 1). (AD RN-17) 🟢

### US-12 — Definir departamento, gestor e WhatsApp
**Como** admin, **quero** manter o departamento, os gestores e o WhatsApp de cada usuário, **para** os avisos e a ciência funcionarem.
- Critérios de aceite:
  - Dado o departamento, então é texto livre, aparado, vazio vira nulo, com sugestão dos já usados. (AD RN-18) 🟢
  - Dado o gestor, então escolho entre os departamentos existentes e clico "Designar", gravando `department_managers`. (AD RN-19) 🟢
  - Dado o WhatsApp, então o número é limpo para só dígitos, sem validação de tamanho, DDI ou formato; sem número o usuário não recebe aviso. (AD RN-22, RN-23) 🟢
  - 🔴 O texto do departamento é a chave de ligação com o gestor: "Logistica" e "Logística" quebram o vínculo, e renomear não atualiza `department_managers` (AD RN-20, RN-21).

### US-13 — Inativar e reativar contas
**Como** admin, **quero** bloquear o acesso de quem saiu, **para** proteger o sistema.
- Critérios de aceite:
  - Dada a inativação, então peço confirmação ("O usuário não conseguirá mais entrar no sistema até ser reativado."); reativar não pede. O botão é desabilitado para o próprio usuário. (AD RN-24) 🟢
  - Dada a ação, então o servidor valida o token, exige `admin` e recusa inativar a própria conta. (AD RN-25) 🟢
  - Dada a inativação, então o Auth bloqueia o login por 87600 h e depois grava `profiles.active`; as duas escritas não são atômicas. (AD RN-26) 🟢 🟡
  - 🔴 O bloqueio impede novos logins e renovações; um token já emitido segue válido até expirar, e o login do app não consulta `profiles.active` (AD RN-27, lacuna 11).

### US-14 — Excluir contas
**Como** admin, **quero** excluir uma conta, **para** remover quem nunca mais vai usar.
- Critérios de aceite:
  - Dada a exclusão, então um diálogo avisa "Esta ação é irreversível…"; o botão é desabilitado para o próprio usuário. (AD RN-28) 🟢
  - Dada a ação, então o servidor valida token e `admin`, recusa excluir a própria conta e remove o usuário no Auth. (AD RN-29) 🟢
  - Dada a exclusão, então requisições, cotações, aprovações e compras sobrevivem, com os campos de responsável nulos e `requester_name` mantido. (AD RN-31) 🟢
  - 🔴 A exclusão pode falhar se o usuário criou lançamentos "comprado" no Omie (`omie_purchase_orders.created_by` sem `ON DELETE`) (AD RN-32).

## Épico 4 — Limites das alçadas

### US-15 — Configurar os limites de aprovação
**Como** admin, **quero** definir até quanto cada alçada aprova, **para** o dinheiro ir ao nível certo.
- Critérios de aceite:
  - Dado os limites, então há dois valores (`tier1_max` e `tier2_max`); padrões 1500 e 3500 quando a chave não existe. Nível 1 vai até `tier1_max`, nível 2 até `tier2_max`, e nível 3 acima. (AD RN-34) 🟢
  - Dado "Salvar", então exijo `tier1_max > 0` e `tier2_max > tier1_max` ("O limite da 2ª alçada deve ser maior que o da 1ª."). (AD RN-35) 🟢
  - Dada a tela, então mostra a faixa de cada alçada; a 2ª começa em `tier1_max + 0,01`. (AD RN-36) 🟢
  - 🔴 Mudar os limites **não recalcula** o nível das aprovações já criadas; e aprovadores com alçada incompatível com o novo valor não são alertados (AD RN-37, lacuna 7).
  - 🟡 Se a leitura dos limites falhar, a aba mostra os padrões como se fossem os reais, e salvar os grava (AD lacuna 8).
  - 🟡 O aviso "Certifique-se de que há ao menos um aprovador em cada alçada" é só texto; nada verifica (AD RN-39).

## Épico 5 — Segurança das chamadas ao servidor

### US-16 — Identificar quem chama o servidor
**Como** responsável pelo sistema, **quero** que as funções de servidor confiem só em quem o token prova, **para** ninguém se passar por admin.
- Critérios de aceite:
  - Dado o `POST`, então o token de acesso vai no corpo e `verifyAccessToken` o valida no GoTrue; o identificador de quem chama nunca vem do corpo. (AU RN-29; AD RN-41) 🟢
  - Dadas as ações de administração, então o servidor valida o token e o papel `admin` antes de usar a chave de serviço. (AD RN-41) 🟢
  - 🟡 `analytics` e `logs` conferem só a identidade, sem papel (AU RN-30).
  - 🟡 Não há cache da validação nem limite de taxa: cada chamada vai ao GoTrue (AU RN-31, lacuna 13).
  - 🔴 Várias funções de outras etapas não verificam nada (ver `openapi/server-functions.yaml` e `permissions.md`).

## Lacunas deste fluxo

1. 🔴 Proteções de administração existem só em código morto; o painel ativo deixa o admin tirar o próprio papel, deixar usuário sem papel e criar aprovador sem alçada (AD RN-12).
2. 🔴 Nenhuma ação administrativa é auditada (AD RN-42).
3. 🔴 Mudar limites não afeta aprovações já criadas (AD RN-37); trocar o aprovador designado não afeta requisições existentes (AD RN-15).
4. 🔴 Departamento como texto livre quebra o vínculo com o gestor (AD RN-20, RN-21).
5. 🔴 Conta inativada continua com token válido até expirar (AD RN-27); exclusão pode falhar com lançamentos Omie (AD RN-32).
6. 🔴 `redirect` sem validação no login; usuário edita qualquer coluna do próprio perfil (AU RN-24, lacuna 10).
7. 🟡 Não há criação nem convite de usuário no painel: contas nascem no portal e recebem `solicitante` (AU RN-33; AD lacuna 3).
8. 🟡 O estado real da RLS em produção pode diferir do repositório (AU lacuna 16, ADR-016).
9. 🟡 Escrevi as histórias a partir dos `requirements.md`; conferi só as regras que citei, e não reli o código das telas nem as migrações.
