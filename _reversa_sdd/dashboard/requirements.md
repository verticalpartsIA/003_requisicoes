# dashboard

> Spec `requirements.md` da unit **Dashboard** (tela inicial `/`): atalhos para criar requisições nos módulos M1 a M6 e lista dos tickets recentes. Unit criada na **Revisão** (pergunta P12), porque o Scout não a listou.
> Fontes lidas por inteiro: `src/routes/index.tsx` (197 linhas), `src/features/dashboard/client.ts` (51), `src/features/dashboard/api.ts` (154), `src/routes/__tests__/index.test.tsx` (53). Conferidos: `src/lib/requisitions.ts` (`OPEN_STATUSES`, `MODULE_LABELS`, `pendencyOf`, `PENDENCY_TONE_CLASS`), `src/components/tickets-table.tsx` (cabeçalho e uso), busca de usos de `getDashboardData`.
> Fora do escopo: Movimentações (unit `movimentacoes`), as telas de criação (units M1 a M6) e o menu lateral (`autenticacao-e-papeis`).
> Legenda: 🟢 confirmado no código · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Visão Geral

A rota `/` mostra um cabeçalho, seis cartões de módulo ("Nova Requisição", cada um com a contagem de tickets abertos) e a lista dos 8 tickets mais recentes. Os dados vêm de **uma consulta no navegador, sob RLS**, que baixa **todas** as requisições visíveis ao usuário e calcula contagens e recentes no cliente. Existe uma versão de servidor (`getDashboardData`, com chave de serviço) que **nenhuma tela usa**. Os números "Tickets Abertos / Em Cotação / Em Aprovação / Concluídos (mês)" foram retirados da tela: ficam em Movimentações. 🟢

## Responsabilidades

- Levar o usuário à criação de uma requisição de cada módulo (M1 a M6). 🟢
- Mostrar quantos tickets abertos há em cada módulo. 🟢
- Listar os tickets recentes com urgência, status e a pendência ("o que falta"). 🟢
- Levar ao histórico do ticket em Movimentações. 🟢

## Regras de Negócio

### Dados
- **RN-01** — A busca só roda **com sessão** (`useEffect` depende de `session`). Sem sessão não há chamada. 🟢 (`index.tsx:64-67`)
- **RN-02** — A consulta é `requisitions` com `ticket_number, title, urgency, status, created_at, module, requester_name`, ordenada por `created_at` decrescente, **sem limite nem paginação**; o navegador baixa todas as linhas que a RLS deixa ver. 🟢 (`client.ts:22-30`)
- **RN-03** — A visibilidade é a da RLS: `solicitante` e `expedicao` veem só as próprias; `admin`, `comprador`, `cotador`, `aprovador` e `almoxarife` veem todas (`autenticacao-e-papeis` RN-35). Logo, **as contagens e a lista variam por usuário**. 🟢 (`client.ts:23`; RLS) 🟡 efeito exato não executado
- **RN-04** — A contagem de "abertos" por módulo é feita no navegador: conta toda linha do módulo cujo status **não é `CONCLUÍDO` nem `CANCELADO`**. Portanto **`REJEITADO` e `RASCUNHO` entram na conta**. 🟢 (`client.ts:32-38`)
- **RN-05** — A lista de recentes pega as **8** primeiras linhas; `requester` vem de `requester_name` (ou "—"); a data usa `toLocaleDateString("pt-BR")`. 🟢 (`client.ts:40-48`)
- **RN-06** — Há seis módulos fixos (M1 Produtos, M2 Viagens, M3 Serviços, M4 Manutenção, M5 Frete, M6 Locação) com descrição e rota de criação. **O M7 (Quadro de Comando) não aparece** e não entra nas contagens nem nos recentes (a consulta nem o inclui no tipo). 🟢 (`client.ts:13-20`)
- **RN-07** — Os textos de descrição dos cartões diferem entre o cliente (`client.ts`) e a versão de servidor (`api.ts`): "Deslocamento e hospedagem" × "Passagens, hotel e despesas", "Contratações e escopos" × "Consultoria, manutenção e projetos", etc. A tela usa a do **cliente**. 🟢 (`client.ts:13-20`; `api.ts:36-81`)

### Tela
- **RN-08** — O título é fixo: "Bom dia! 👋" e "Acompanhe suas requisições e fluxos de compra.", a qualquer hora e sem o nome do usuário. 🟢 (`index.tsx:84-85`)
- **RN-09** — Cada cartão de módulo é um link para a tela de criação do módulo (`/products`, `/trips`, `/services`, `/maintenance`, `/freight`, `/rental`) sem `edit` nem `duplicate`, e mostra a etiqueta (M1…), o título, a descrição e "N abertos". 🟢 (`index.tsx:94-121`)
- **RN-10** — Cada linha de ticket recente mostra o número, o título (truncado), a urgência (Urgente/Alta/Média/Baixa, com cor), o status (com cor) e a pendência (`pendencyOf`); em telas pequenas a pendência some. Clicar abre `/movimentacoes?ticket=<número>`. 🟢 (`index.tsx:147-186`)
- **RN-11** — "Ver tudo em Movimentações" leva a `/movimentacoes` sem filtros. 🟢 (`index.tsx:131-143`)
- **RN-12** — Sem tickets visíveis: "Nenhum ticket encontrado ainda." 🟢 (`index.tsx:187-191`)
- **RN-13** — Não há estado de carregamento nem de erro: até a resposta chegar, a grade de módulos e a lista aparecem **vazias**; e a promessa não tem `catch`, então uma falha de rede ou de RLS fica sem aviso (rejeição não tratada). 🟢 (`index.tsx:62-70`, `:66`)
- **RN-14** — A rota não usa `AccessGuard`: qualquer usuário logado a abre (a exigência de sessão vem do `__root`, ver `autenticacao-e-papeis` RN-11). 🟢 (`index.tsx:23-34`)

### Pendência de cada ticket (`pendencyOf`)
- **RN-15** — A pendência depende só do status: `GESTOR` "Falta ciência do gestor"; `ABERTO` "Falta iniciar a cotação"; `COTAÇÃO` "Falta concluir a cotação"; `APROVAÇÃO` "Falta aprovação da alçada"; `COMPRA` "Falta efetivar a compra"; `RECEBIMENTO` "Falta receber o material"; `REJEITADO` "Reprovada — revisar e reenviar"; `CANCELADO` "Cancelada"; `RASCUNHO` "Falta enviar a requisição"; `CONCLUÍDO` "Concluído — nada pendente"; outro valor devolve o próprio texto do status. 🟢 (`requisitions.ts:129-165`)
- **RN-16** — O tom é `action` (âmbar, com relógio), `done` (verde, com marca) ou `blocked` (vermelho, com alerta); só `REJEITADO` e `CANCELADO` são `blocked`, e só `CONCLUÍDO` é `done`. 🟢 (`requisitions.ts:129-175`; `index.tsx:176-181`)

### Versão de servidor (sem uso)
- **RN-17** — `getDashboardData` (GET, chave de serviço, sem verificação de sessão) calcula, em consultas de contagem (`HEAD` com `count=exact`): tickets abertos (`OPEN_STATUSES`: GESTOR, ABERTO, COTAÇÃO, APROVAÇÃO, COMPRA, RECEBIMENTO), em cotação, em aprovação, concluídos no mês (por `completed_at` desde o dia 1) e abertos por módulo, mais os 5 tickets mais recentes. **Nenhum arquivo a importa ou chama**; é código morto. 🟢 (`api.ts:94-154`; busca por usos)
- **RN-18** — A versão de servidor **conta "abertos" de outro jeito**: só os seis estados de `OPEN_STATUSES`, excluindo `REJEITADO`, `RASCUNHO`, `CONCLUÍDO` e `CANCELADO`. A tela mostra a conta do cliente (RN-04), que inclui `REJEITADO` e `RASCUNHO`. As duas **discordam**. 🟢 (`api.ts:99`; `client.ts:36`)

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Atalhos de criação para M1 a M6 com a contagem de abertos | Must | RN-04, RN-06, RN-09 |
| RF-02 | Listar os 8 tickets mais recentes com urgência, status e pendência | Must | RN-05, RN-10, RN-15 |
| RF-03 | Abrir o histórico do ticket em Movimentações | Should | RN-10, RN-11 |
| RF-04 | Respeitar a visibilidade da RLS por usuário | Must | RN-03 |
| RF-05 | Mostrar totais de tickets abertos, em cotação, em aprovação e concluídos no mês | Won't | retirado da tela (RN-17); só existe no código morto |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Desempenho | Baixa **todas** as requisições visíveis a cada visita à tela para contar e pegar 8 | `client.ts:22-30` | 🟢 |
| Segurança | Dados filtrados pela RLS (sessão do usuário), não pela chave de serviço | `client.ts:23` | 🟢 |
| Segurança | A função de servidor sem verificação é código morto, mas segue exposta como RPC | `api.ts:94`; busca | 🟢 |
| Usabilidade | Sem carregamento e sem erro; grade vazia até a resposta | `index.tsx:62-70` | 🟢 |
| Testabilidade | O único teste da rota **não importa o componente**: confere dados fixos escritos no próprio teste | `__tests__/index.test.tsx:1-53` | 🟢 |

> Inferido a partir do código. Validar com o negócio.

## Critérios de Aceitação

```gherkin
Dado um usuário logado
Quando abre a rota "/"
Então vê seis cartões de módulo (M1 a M6) com "N abertos" e a lista dos 8 tickets mais recentes

Dado um módulo com tickets em RASCUNHO e REJEITADO
Quando o cartão do módulo é calculado
Então ambos entram em "abertos" (apenas CONCLUÍDO e CANCELADO ficam de fora)   # comportamento atual, ver lacuna 2

Dado um usuário com papel solicitante
Quando abre o Dashboard
Então as contagens e a lista refletem só as requisições que a RLS lhe permite ver

Dado uma linha de ticket recente
Quando o usuário clica nela
Então vai para /movimentacoes com o ticket selecionado

Dado nenhum ticket visível
Quando a consulta termina
Então aparece "Nenhum ticket encontrado ainda."

Dado uma falha na consulta
Quando o Dashboard carrega
Então nenhuma mensagem é mostrada e a tela permanece vazia   # comportamento atual, ver lacuna 4
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Atalhos de criação M1 a M6 | Must | Principal entrada para criar requisições |
| Tickets recentes com pendência | Must | Resumo de acompanhamento na tela inicial |
| Link para Movimentações | Should | Atalho para o histórico |
| Totais agregados (versão de servidor) | Won't | Código morto, retirado da tela |

## Lacunas e Riscos

1. 🔴 **`getDashboardData` é código morto e exposto:** roda com chave de serviço, sem verificação, e ninguém a chama. Remover ou proteger? (Resposta P1: "Corrigir" — ver "Decisões da Revisão".)
2. 🔴 **"Abertos" inclui `REJEITADO` e `RASCUNHO`** na tela, mas a versão de servidor os exclui; o número mostrado pode confundir quem espera "em andamento".
3. 🟡 **Baixa todas as requisições** do usuário a cada visita; custo cresce com o volume (sem limite nem contagem no servidor).
4. 🟡 **Sem carregamento nem erro:** falha silenciosa e grade vazia (rejeição não tratada).
5. 🟡 **Saudação fixa "Bom dia!"** a qualquer hora e sem o nome.
6. 🟡 **M7 ausente** da tela inicial, das contagens e dos recentes.
7. 🟡 **Teste enganoso:** `index.test.tsx` não exercita o componente (confere constantes do próprio teste); a lógica de `client.ts` e de `pendencyOf` não tem teste direto localizado.
8. 🟡 **Descrições dos cartões duplicadas e divergentes** entre `client.ts` e `api.ts`.
9. 🔴 **Cobertura:** não executei a tela; o efeito exato da RLS por papel nas contagens não foi verificado em execução.

## Rastreabilidade de Código

| Arquivo | Função / Objeto | Cobertura |
|---------|-----------------|-----------|
| `src/routes/index.tsx` | `Index`, `urgencyColor`, `statusColor`, `urgencyLabel` | 🟢 |
| `src/features/dashboard/client.ts` | `getDashboardDataClient`, `moduleMeta` | 🟢 |
| `src/features/dashboard/api.ts` | `getDashboardData`, `getCount`, `buildModuleCards`, `mapRecentTickets` (código morto) | 🟢 |
| `src/routes/__tests__/index.test.tsx` | testes com dados fixos (não importam a tela) | 🟢 |
| `src/lib/requisitions.ts` | `OPEN_STATUSES`, `MODULE_LABELS`, `pendencyOf`, `PENDENCY_TONE_CLASS` | 🟢 |
| `src/components/tickets-table.tsx` | usado por M1 a M6, não pelo Dashboard (ver as units de módulo) | 🟡 só conferido o uso |
