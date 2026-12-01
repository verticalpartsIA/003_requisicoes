# auditoria-e-logs, Design Técnico

> Spec `design.md` da unit **Auditoria e Logs**: o COMO.
> Fontes lidas por inteiro: `src/lib/audit-actions.ts`, `src/features/logs/api.ts` (430 linhas), `src/routes/logs.tsx` (414). Conferidos: `database/001` e `002` (tabela, gatilho, políticas), `app-sidebar.tsx:103`.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Interface

### Rota

| Rota | Arquivo | Acesso | Observação |
|------|---------|--------|------------|
| `/logs` | `src/routes/logs.tsx` | Qualquer usuário logado (sem `AccessGuard`); o menu só mostra a `admin` | Título "Monitor SLA — VPRequisições"; sem `validateSearch`; estado só de filtro e dados. 🟢 |

### Server function 🟢 (`createServerFn`, `POST`, chave de serviço)

| Função | Entrada (zod) | Saída |
|--------|---------------|-------|
| `getLogsOverview` | `accessToken` (texto não vazio), `entriesLimit` (inteiro 1–2000, padrão 200) | `LogsPayload` |

### `LogsPayload`

| Campo | Conteúdo |
|-------|----------|
| `stageMetrics[5]` | `stage`, `label`, `avg` (h, 1 casa), `target`, `count`, `status` (`ok`/`warning`/`breach`) |
| `bottlenecks[≤10]` | `ticket`, `module`, `stage`, `stageLabel`, `hours`, `target`, `since`, `requester`, `title`, `responsible`, `responsibleRole`, `recommendation`, `escalation` |
| `activeTickets[]` | `ticket`, `module`, `title`, `requester`, `stage`, `stageLabel`, `createdAt`, `hoursElapsed`, `slaTargetHours` (384), `slaPct`, `slaStatus` (`on_track`/`at_risk`/`breached`), `stageHours`, `stageTarget`, `stageBottleneck`, `responsible` |
| `entries[≤entriesLimit]` | `id`, `ticket`, `module`, `action`, `description`, `stage`, `actor`, `actorRole`, `actorDept`, `createdAt`, `elapsedHours`, `slaStatus` (`ok`/`warning`/`breach`) |
| `ticketMeta` | mapa por ticket: `title`, `requester`, `status`, `module`, `productCodes[]` |
| `totalEntries`, `generatedAt` | contagem de eventos visíveis; instante do cálculo |

### Funções e módulos

| Símbolo | Assinatura | Retorno | Observação |
|---------|-----------|---------|------------|
| `ACTION_INFO` | `Record<string, {label, stage?}>` | — | 24 ações; 🟢 `audit-actions.ts:25` |
| `actionLabel` | `(action: string)` | texto | Fallback: código com `_` → espaço. 🟢 |
| `actionStage` | `(action: string)` | texto | Fallback `"GESTOR"`. 🟢 |
| `extractProductCodes` | `({items, legacy_code})` | `string[]` | Exportada; aparada, sem vazios, sem duplicados; 3 testes. 🟢 |
| `getLogsOverview` | handler | `LogsPayload` | Toda a lógica numa função de ~270 linhas. 🟢 |
| `hoursBetween`, `round1` | `(a,b)` / `(n)` | número | Auxiliares locais, não exportados. 🟢 |
| `LogsPage` | componente | JSX | Estado: `overview`, `logsLoading`, `activeStatusFilter`. 🟢 |
| `formatSla`, `formatMetricAvg`, `metricColor` | helpers da tela | texto / classe | Dois formatos de duração distintos. 🟢 |

## Fluxo Principal

1. A tela monta, espera `session` e chama `getLogsOverview` com `entriesLimit: 1` e o token de `getAccessToken()`. 🟢 (`logs.tsx:75-86`)
2. O servidor valida o token (`verifyAccessToken`); **não checa papel**. 🟢 (`api.ts:164`)
3. Seis leituras em paralelo (`Promise.all`) por `supabaseRest`: requisições (10 000, recentes primeiro), `audit_logs` (5 000 mais recentes), perfis (1 000), papéis (5 000), cotações (10 000) e requisições M1 com `items` e `product_code` extraídos do JSON (10 000). 🟢 (`:167-180`)
4. Cria o evento de criação sintético para requisições sem nenhum evento; junta e ordena tudo por data decrescente. 🟢 (`:193-209`)
5. Monta índices: requisição por id e por ticket, perfil por id e por nome (minúsculo, aparado), comprador por requisição, papéis por usuário. 🟢 (`:211-230`)
6. Agrupa os eventos por requisição e inverte para ordem cronológica. 🟢 (`:233-240`)
7. **Médias por etapa:** para cada requisição, acha o primeiro evento de cada ação e empilha as horas das etapas concluídas; calcula média, contagem e status contra a meta. 🟢 (`:242-279`)
8. **Tickets ativos e gargalos:** para cada requisição aberta, determina etapa atual e início, horas na etapa, horas totais, `slaPct`, status, responsável; inclui nos gargalos se passou da meta. Ordena por razão `horas/meta`; corta gargalos em 10. 🟢 (`:281-366`, `:423`)
9. **Timeline:** remove `VPCLICK_TASK_CREATED`, corta em `entriesLimit`, calcula o tempo desde o evento anterior, a etapa, o status, o papel e o departamento do ator. 🟢 (`:368-404`)
10. **`ticketMeta`:** uma entrada por requisição, com códigos de produto do M1. 🟢 (`:406-419`)
11. Devolve o pacote; a tela guarda em estado, desenha cartões, gargalos e tabela, e repete a chamada a cada 60 s. 🟢 (`:421-430`, `logs.tsx:93-98`)
12. Clique em ticket ou gargalo: navega a `/movimentacoes` com `search: { ticket, module: undefined }`. 🟢 (`logs.tsx:101-103`)

## Fluxos Alternativos

- **Requisição sem eventos:** evento de criação sintético (RN-13 do requirements); não persiste. 🟢
- **Evento sem `requisition_id`:** entra na timeline, fora de durações; módulo vem do ticket ou dos 2 primeiros caracteres. 🟢
- **Etapa sem amostra:** média 0, contagem 0, status `ok`; a tela mostra "—". 🟢
- **Marco ausente na trilha** (ex.: sem `GESTOR_APPROVED`): o início da etapa cai na data de criação. 🟢 (`:286-291`)
- **Status aberto não previsto:** cai em RECEBIMENTO. 🟡 (`:291`, depende de `OPEN`)
- **Gestor sem designação:** "Gestor não designado". Comprador ausente: "Equipe de Compras". 🟢
- **Falha na chamada:** `console.error`; sem dado anterior, página só com o cabeçalho. 🟢 (`logs.tsx:87-91`)
- **Sem sessão:** a chamada não é feita (o efeito sai cedo). 🟢
- **Token inválido:** `verifyAccessToken` lança (ver unit `autenticacao-e-papeis`); a tela trata como falha genérica. 🟡

## Dependências

- `@tanstack/react-start` (`createServerFn`) e `zod`: contrato e validação. 🟢
- `@/lib/supabase-rest`: leituras com chave de serviço; lança erro se a chamada falha. 🟢
- `@/lib/server-auth` (`verifyAccessToken`): valida o token. 🟢
- `@/features/analytics/api` (`STAGE_TARGETS`): metas por etapa. **Importa um módulo de servidor de outra feature só para uma constante**; a mudança de meta no Analytics muda o monitor. 🟢
- `@/lib/audit-actions`: rótulo e etapa. Também consumido por `routes/movimentacoes.tsx` e `features/pdf/template.ts`. 🟢
- `@/features/auth/auth-context` (`useAuth`) e `@/lib/auth-token-client` (`getAccessToken`): sessão e token na tela. 🟢
- Tabelas: `requisitions`, `audit_logs`, `profiles`, `user_roles`, `quotations`. 🟢
- Componentes UI (`Card`, `Badge`, `Button`) e ícones `lucide-react`. 🟢

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Dicionário único de ações, depois de três cópias divergentes | `audit-actions.ts:1-9` | 🟢 |
| Tudo calculado em memória, a cada chamada, sem cache nem visão no banco | `api.ts:167-430` | 🟢 |
| Servidor com chave de serviço para ler tudo, em vez de RLS | `api.ts:161-164` | 🟢 |
| Sintetizar o evento de criação na leitura (curar na saída, não na entrada) | `api.ts:187-206` | 🟢 |
| Tempo de etapa reconstruído da trilha, não de colunas de data | `api.ts:242-265` | 🟢 |
| Primeiro evento de cada ação como marco (ignora ciclos repetidos) | `findIn` (`:243`) | 🟢 |
| Tela de monitor separada da de investigação (`/movimentacoes`) | `logs.tsx:20-23` | 🟢 |
| Polling de 60 s em vez de tempo real | `logs.tsx:94` | 🟢 |
| Metas reaproveitadas do Analytics | `api.ts:4`, `:142` | 🟢 |
| Responsável por etapa por regra fixa, sem tabela de atribuição | `api.ts:294-309` | 🟢 |
| Papel do ator por casamento de nome | `api.ts:214-216`, `:383-399` | 🟢 |
| Trilha só de acréscimo para o navegador (`select, insert`) | `database/002:27` | 🟢 |

## Estado Interno

- **Servidor:** nenhum; cada chamada reconstrói tudo. 🟢
- **Tela:** `overview` (último pacote), `logsLoading` (só na primeira carga), `activeStatusFilter` (`all` por padrão). Nada vai para armazenamento local nem para a URL. 🟢
- **Banco:** `audit_logs` (`id`, `requisition_id` com `cascade`, `ticket_number`, `action`, `old_status`, `new_status`, `actor_id` com `set null`, `actor_name`, `details` JSONB, `created_at`); gatilho `audit_logs_set_actor` antes de inserir; RLS ativo (leitura: `admin` ou quem vê a requisição; inserção: autenticado, `actor_id` nulo ou o próprio). 🟢 `old_status`/`new_status` existem na tabela e **não são lidos** nesta unit. 🟡

## Observabilidade

- Um `console.error("[logs]", err)` no cliente; nenhum log, métrica ou rastreio no servidor. 🟢
- `generatedAt` vai no pacote e não é exibido. 🟢
- Nenhum aviso quando os tetos de leitura são atingidos. 🟢

## Riscos e Lacunas

- 🔴 Sem checagem de papel na função e na rota (ver requirements, lacuna 1).
- 🔴 Política de inserção em `audit_logs` aberta; trilha forjável por qualquer logado.
- 🔴 Tetos de leitura (5 000 eventos) mudam os números em silêncio e geram criações sintéticas falsas.
- 🔴 Falha de carga sem retorno visual no Monitor.
- 🟡 Limiares `>=` e `>` divergentes; ação sem etapa vira `GESTOR`.
- 🟡 Acoplamento com `analytics/api` só por `STAGE_TARGETS`; arriscado se o módulo de servidor do Analytics puxar dependências pesadas para este bundle.
- 🟡 `getLogsOverview` concentra leitura, regra e montagem; sem testes (só `extractProductCodes`), o que dificulta mudar as regras com segurança.
- 🟡 Papel do ator por nome; `actor_id`, `old_status` e `new_status` ficam sem uso.
- 🔴 Cópia da meta em SQL (migração `035`) não relida aqui.
- 🔴 Ações realmente gravadas por cada fluxo não foram enumeradas; o dicionário pode estar incompleto ou ter ações sem uso.
