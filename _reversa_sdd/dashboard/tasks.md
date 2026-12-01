# dashboard, Tarefas de Implementação

> Sequência executável para reimplementar o Dashboard (`/`) a partir do legado.
> Referências: `requirements.md` (RN/RF) e `design.md` desta pasta.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.
> Tarefas marcadas **(correção)** ou **(melhoria)** não reproduzem o legado: tratam um risco registrado e dependem de decisão.

## Pré-requisitos

- [ ] Sessão de usuário disponível (`useAuth().session`) e cliente Supabase do navegador. 🟢
- [ ] Tabela `requisitions` com as colunas `ticket_number, title, urgency, status, created_at, module, requester_name` e RLS por papel (`autenticacao-e-papeis` RN-35). 🟢
- [ ] Telas de criação de M1 a M6 e Movimentações com os parâmetros de busca `ticket` e `module`. 🟢
- [ ] `lib/requisitions.ts` com `pendencyOf` e `PENDENCY_TONE_CLASS`. 🟢

## Tarefas

### Dados

- [ ] T-01, `getDashboardDataClient`: buscar as requisições visíveis (campos da RN-02) por `created_at` decrescente, lançando o erro do Supabase.
  - Origem no legado: `src/features/dashboard/client.ts:22-30`
  - Critério de pronto: usuário `solicitante` recebe só as próprias linhas; `admin` recebe todas.
  - Confiança: 🟢

- [ ] T-02, Montar os seis módulos fixos (M1 a M6) com título, descrição e rota de criação, e contar as linhas do módulo cujo status não é `CONCLUÍDO` nem `CANCELADO`.
  - Origem: `client.ts:13-20`, `:32-38`
  - Critério de pronto: `REJEITADO` e `RASCUNHO` entram na conta (comportamento atual); `CONCLUÍDO` e `CANCELADO` não.
  - Confiança: 🟢

- [ ] T-03, Montar os 8 tickets mais recentes (`id`, `title`, `urgency`, `status`, `module`, `requester` com "—" se vazio, `date` em pt-BR).
  - Origem: `client.ts:40-48`
  - Critério de pronto: lista com 8 itens ordenados do mais novo para o mais antigo.
  - Confiança: 🟢

### Tela

- [ ] T-04, Rota `/`: título da página, cabeçalho ("Bom dia! 👋" fixo), grade de seis cartões (etiqueta, título, descrição, "N abertos") com link para a criação sem `edit` nem `duplicate`.
  - Origem: `src/routes/index.tsx:23-34`, `:80-123`
  - Critério de pronto: cada cartão abre a tela do módulo correspondente.
  - Confiança: 🟢

- [ ] T-05, Lista de tickets recentes: número, título truncado, urgência e status coloridos, pendência (`pendencyOf`, escondida em telas pequenas), data; clique abre `/movimentacoes?ticket=<id>`; botão "Ver tudo em Movimentações"; mensagem "Nenhum ticket encontrado ainda." quando vazio.
  - Origem: `index.tsx:125-194`; `lib/requisitions.ts:129-175`
  - Critério de pronto: o tom da pendência (`action`, `done`, `blocked`) muda cor e ícone.
  - Confiança: 🟢

- [ ] T-06, Buscar os dados só com sessão e guardá-los em estado local.
  - Origem: `index.tsx:62-70`
  - Critério de pronto: sem sessão não há chamada.
  - Confiança: 🟢

### Correções e melhorias (dependem de decisão)

- [ ] T-07, **(correção, P1)** `getDashboardData` (código morto): remover, ou proteger com verificação de token se alguma tela passar a usá-la.
  - Origem: lacuna 1; `src/features/dashboard/api.ts:94-154`
  - Critério de pronto: nenhuma função de servidor do Dashboard acessível sem verificação.
  - Confiança: 🟢 (decisão do usuário sobre as funções sem verificação)

- [ ] T-08, **(melhoria)** Mostrar estado de carregamento e de erro e tratar a rejeição da consulta.
  - Origem: lacuna 4; `index.tsx:66`
  - Critério de pronto: falha de rede mostra mensagem; enquanto carrega, aparece indicador.
  - Confiança: 🟡

- [ ] T-09, **(melhoria)** Alinhar o conceito de "abertos" (hoje o cliente inclui `REJEITADO` e `RASCUNHO`; a versão de servidor não) e decidir se contam no cartão.
  - Origem: lacuna 2; `client.ts:36`; `api.ts:99`
  - Critério de pronto: uma definição única de "aberto", usada na tela.
  - Confiança: 🟡

- [ ] T-10, **(melhoria)** Limitar a consulta (por exemplo, contagens no servidor e só os 8 recentes) em vez de baixar todas as requisições.
  - Origem: lacuna 3; `client.ts:22-30`
  - Critério de pronto: a tela não depende do total de requisições para carregar.
  - Confiança: 🟡

- [ ] T-11, **(melhoria)** Saudação por horário e com o nome do usuário; incluir o M7 se fizer sentido.
  - Origem: lacunas 5 e 6; `index.tsx:84`
  - Critério de pronto: saudação coerente com a hora e com o nome do perfil.
  - Confiança: 🟡

## Tarefas de Teste

- [ ] TT-01, Dashboard com usuário `admin`: seis cartões com contagens e 8 recentes (ver `requirements.md`, Critérios de Aceitação).
- [ ] TT-02, Dashboard com usuário `solicitante`: só as próprias requisições nas contagens e na lista.
- [ ] TT-03, Contagem de "abertos": `CONCLUÍDO` e `CANCELADO` ficam de fora; `REJEITADO` e `RASCUNHO` entram.
- [ ] TT-04, `pendencyOf` para todos os status (incluindo status desconhecido) e os três tons.
- [ ] TT-05, Clique numa linha navega a `/movimentacoes` com `ticket`; "Ver tudo em Movimentações" navega sem filtros.
- [ ] TT-06, Falha da consulta e estado vazio ("Nenhum ticket encontrado ainda.").
- [ ] TT-07, Substituir o teste atual (`index.test.tsx`), que não importa o componente, por um que o renderize.

## Tarefas de Migração de Dados

Não se aplica: a unit só lê `requisitions` e não guarda dados.

## Ordem Sugerida

1. **T-01 a T-03** (dados): sem eles a tela não tem o que mostrar.
2. **T-06, depois T-04 e T-05** (tela): dependem dos dados.
3. **T-07** (código morto): independente, pode ser feita a qualquer momento; é a de maior efeito de segurança.
4. **T-08 a T-11** (melhorias): só após decisão do negócio.

## Lacunas Pendentes (🔴)

1. 🔴 Definição de "aberto" no cartão: incluir ou não `REJEITADO` e `RASCUNHO` (T-09).
2. 🔴 A tela não foi executada; confirmar em execução o efeito da RLS por papel nas contagens.

## Decisões da Revisão (2026-11-29)

> Tarefas decididas na Revisão (`questions.md`). Não reproduzem o legado: tratam riscos confirmados pelo usuário.

- **P1 — Corrigir.** `getDashboardData` não verifica quem chama; como não tem uso, a decisão se resolve pela tarefa T-07 acima (remover ou proteger).
- **P12 — Gerar.** Esta unit foi criada por pedido do usuário durante a Revisão.
