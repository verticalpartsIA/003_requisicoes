# dashboard, Design Técnico

> Spec `design.md` da unit **Dashboard**: o COMO. Regras `RN-xx` e lacunas vêm de `requirements.md` desta pasta.
> Fontes lidas por inteiro: `src/routes/index.tsx`, `src/features/dashboard/client.ts`, `src/features/dashboard/api.ts`, `src/routes/__tests__/index.test.tsx`; trechos de `src/lib/requisitions.ts`.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Interface

### Rota 🟢

| Rota | Componente | Acesso | Observação |
|------|-----------|--------|-----------|
| `/` | `Index` (`createFileRoute("/")`) | qualquer usuário logado | `head`: título "Dashboard — VPRequisições"; sem `AccessGuard` (RN-14) |

### Funções de dados 🟢

| Símbolo | Assinatura | Retorno | Observação |
|---------|-----------|---------|-----------|
| `getDashboardDataClient` | `()` | `Promise<{ modules, recentTickets }>` | usada pela tela; `supabaseBrowser` (RLS); lança o erro do Supabase |
| `getDashboardData` | server function GET, sem entrada | `{ stats, modules, recentTickets, moduleLabels }` | **sem uso**; chave de serviço (RN-17) |
| `getCount` | `(filters: Record<string,string>)` | `Promise<number \| null>` | só em `api.ts`; `HEAD` com `Prefer: count=exact` |
| `buildModuleCards` | `(counts)` | `DashboardModuleCard[]` | só em `api.ts`; descrições diferentes das do cliente (RN-07) |
| `mapRecentTickets` | `(items)` | `DashboardRecentTicket[]` | só em `api.ts`; data `dd/MM` |
| `pendencyOf` | `(status, module)` | `{ label, route, tone }` | em `lib/requisitions.ts`; usada também por Movimentações |

### Formatos 🟢

- Módulo: `{ tag: "M1"…"M6", title, desc, url, count }`.
- Ticket recente: `{ id (número do ticket), title, urgency, status, module, requester, date (pt-BR) }`.

## Fluxo Principal

1. A rota `/` monta `Index`; sem `session`, nada é buscado (RN-01). 🟢
2. Com sessão, `getDashboardDataClient()` pede ao Supabase, no navegador, todas as requisições visíveis, da mais recente para a mais antiga (RN-02, RN-03). 🟢
3. O cliente monta os seis módulos fixos e conta, por módulo, as linhas cujo status não é `CONCLUÍDO` nem `CANCELADO` (RN-04, RN-06). 🟢
4. O cliente pega as 8 primeiras linhas como tickets recentes (RN-05). 🟢
5. A tela mostra os cartões (link para criar) e a lista; cada linha traz urgência, status e a pendência de `pendencyOf` (RN-09, RN-10, RN-15). 🟢
6. Um clique numa linha vai a `/movimentacoes?ticket=<id>`; "Ver tudo em Movimentações" vai a `/movimentacoes` (RN-10, RN-11). 🟢

## Fluxos Alternativos

- **Sem sessão:** não busca; os dados ficam vazios (RN-01). 🟢
- **Sem tickets visíveis:** mostra "Nenhum ticket encontrado ainda." (RN-12). 🟢
- **Falha da consulta:** sem mensagem; grade e lista vazias; rejeição não tratada (RN-13). 🟢
- **Antes da resposta:** grade e lista vazias, sem indicador de carregamento (RN-13). 🟢
- **Status desconhecido:** `pendencyOf` devolve o próprio texto com tom `action` (RN-15). 🟢

## Dependências

- **`supabaseBrowser`:** consulta sob RLS (`features/dashboard/client.ts`). 🟢
- **`useAuth` (`auth-context`):** fornece `session` (unit `autenticacao-e-papeis`). 🟢
- **`lib/requisitions.ts`:** `pendencyOf`, `PENDENCY_TONE_CLASS` (e, na versão de servidor, `OPEN_STATUSES`, `MODULE_LABELS`). 🟢
- **TanStack Router:** `Link`, `useNavigate`, `createFileRoute`. 🟢
- **Componentes de interface:** `Card`, `Badge`, `Button` (shadcn) e ícones `lucide-react`. 🟢
- **Movimentações (`movimentacoes`):** destino dos cliques (`ticket`, `module` como parâmetros de busca). 🟢
- **Telas de módulo (`/products`… `/rental`):** destino dos cartões. 🟢
- **`supabaseRest`, `date-fns`:** só a função de servidor sem uso. 🟢

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Dados no navegador sob RLS, não por função de servidor | `index.tsx:19`, `:66`; `client.ts:23` | 🟢 |
| Contar e fatiar no cliente em vez de consultar contagens no servidor | `client.ts:30-48` | 🟢 |
| Totais agregados retirados da tela e levados a Movimentações | comentário em `index.tsx:88-89` | 🟢 |
| Pendência derivada só do status (`pendencyOf`), compartilhada com Movimentações | `requisitions.ts:129`; `index.tsx:148` | 🟢 |
| Seis módulos fixos em tabela local, sem M7 | `client.ts:13-20` | 🟢 |
| Versão de servidor mantida, mas abandonada | busca por usos de `getDashboardData` | 🟡 intenção |

## Estado Interno

- `data` (`useState`): resposta da consulta ou `null`; preenchida uma vez quando `session` existe. Não há atualização periódica nem botão de recarregar. 🟢
- Nada é guardado no navegador (sem `localStorage`). 🟢

## Observabilidade

- Nenhum log, métrica ou rastreamento de erro; falhas da consulta passam sem registro (RN-13). 🟢
- O rastro de acesso de página vem do `__root` (unit `autenticacao-e-papeis`), não do Dashboard. 🟡

## Riscos e Lacunas

- 🔴 `getDashboardData` é código morto exposto como RPC sem verificação (lacuna 1).
- 🔴 "Abertos" na tela inclui `REJEITADO` e `RASCUNHO`, ao contrário da versão de servidor (lacuna 2).
- 🟡 Consulta sem limite: baixa todas as requisições visíveis a cada visita (lacuna 3).
- 🟡 Sem carregamento nem erro (lacuna 4).
- 🟡 Teste que não exercita o componente (lacuna 7).
- 🔴 A tela não foi executada; o efeito da RLS por papel nas contagens não foi verificado (lacuna 9).
