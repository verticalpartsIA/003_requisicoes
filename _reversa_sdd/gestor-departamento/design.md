# gestor-departamento, Design Técnico

> Spec `design.md` da unit **Gestor de Departamento**: o COMO.
> Fontes lidas: `src/features/gestor/api.ts` (`:1-311`) e `client.ts` (`:1-44`), por inteiro; `src/routes/approval.tsx` (`GestorSection` `:132-408`, `AguardandoGestorSection` `:410-570`, escopo e montagem `:681-774`, `:1085-1135`); `src/lib/server-auth.ts`, `src/lib/supabase-rest.ts` (`:1-60`); `database/002` (gatilho `set_audit_actor`, `:126-151`); `whatsapp/server.ts:141-160`, `vpclick/server.ts:150-172`.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Interface

### Onde vive

Não há rota própria. A unit é um conjunto de server functions (`features/gestor/api.ts`), um adaptador de navegador (`client.ts`) e duas seções dentro da rota `/approval` (`src/routes/approval.tsx`). 🟢

### Tipos 🟢 (`api.ts:6-52`)

| Tipo | Campos |
|------|--------|
| `GestorRequisition` (interno) | `id`, `ticket_number`, `module`, `title`, `justification`, `requester_name`, `requester_department`, `requester_profile_id`, `urgency`, `created_at`, `module_data` |
| `GestorQueueProductItem` | `productCode`, `productName`, `quantity` |
| `GestorQueueItem` | `requisitionId`, `ticketNumber`, `module`, `title`, `justification`, `requesterName`, `requesterDepartment` ("—" se vazio), `requesterProfileId`, `urgency`, `createdAt` (texto `pt-BR`), `items?` (só M1) |
| `GestorScope` | `departments: string[]`, `isApproverOfSomeone: boolean` |
| `GestorPendingItem` | `GestorQueueItem` + `pendingManagerNames: string[]` |

### Server functions 🟢 (`createServerFn`, `POST`, chave de serviço, todas começam por `verifyAccessToken`)

| Função | Entrada (zod) | Efeito |
|--------|---------------|--------|
| `getManagerScope` | `accessToken` | Duas consultas em paralelo: `department_managers` do usuário e um `profiles` com `approver_id = usuário` (`limit 1`); devolve `GestorScope` |
| `listGestorQueue` | `accessToken` | Lê os departamentos do usuário; monta o filtro `or`; lê `requisitions` em `GESTOR` por `created_at` crescente; converte em `GestorQueueItem[]` |
| `listAllGestorPending` | `accessToken` | Exige `admin`; lê todas as `requisitions` em `GESTOR` (com `approver_id`) e toda a `department_managers`; busca nomes em `profiles`; devolve `GestorPendingItem[]` |
| `gestorApprove` | `requisitionId` (UUID), `accessToken`, `gestorName` (texto, sem limite), `notes` (até 500, padrão `""`) | `assertCanDecide`; `PATCH` do status para `ABERTO`; `INSERT` em `audit_logs` (`GESTOR_APPROVED`); `{ ok: true }` |
| `gestorReject` | `requisitionId` (UUID), `accessToken`, `gestorName`, `reason` (1 a 500) | `assertCanDecide`; `PATCH` para `REJEITADO`; `INSERT` em `audit_logs` (`GESTOR_REJECTED`); `{ ok: true }` |

Função interna `assertIsAdmin(userId)`: lê `user_roles` com `role=eq.admin` e `limit=1`; lança "Apenas administradores podem ver esta lista." (cópia de `admin/server.ts`, com outra mensagem). 🟢

### Adaptador do navegador 🟢 (`client.ts`)

`getManagerScopeClient`, `listGestorQueueClient`, `listAllGestorPendingClient`, `gestorApproveClient(requisitionId, gestorName, notes?)`, `gestorRejectClient(requisitionId, gestorName, reason)`. Cada uma obtém o token com `getAccessToken()` (sem sessão: "Sessão expirada. Faça login novamente.") e chama a server function. 🟢

### Modelo de dados lido e escrito 🟢

| Tabela | Uso |
|--------|-----|
| `requisitions` | Lê `status`, `approver_id`, `requester_department`, `requester_profile_id`, `module_data` (só `items` do M1); escreve `status` |
| `department_managers` | Lê `department`, `manager_user_id` |
| `profiles` | Lê `approver_id` (escopo) e `full_name`, `email` (nomes) |
| `user_roles` | Lê `role = admin` |
| `audit_logs` | Escreve `GESTOR_APPROVED` ou `GESTOR_REJECTED` com `old_status`, `new_status`, `actor_name`, `details` |

## Fluxo Principal

### A. Entrar em `/approval`

1. `ApprovalPage` chama `getManagerScopeClient()` quando há usuário; com sucesso, `isGestor = departamentos > 0 || isApproverOfSomeone`; com erro, `deptsLoaded = true` e `isGestor` fica `false`. (`approval.tsx:764-770`)
2. `canAccess = admin || aprovador || isGestor`; sem acesso, renderiza `AccessGuard` (papel "aprovador"). (`:774`, `:1085-1091`)
3. Renderização em ordem: `AguardandoGestorSection` (só `admin`), separador, `GestorSection` (só `isGestor`), separador, seção V3 (admin ou aprovador). (`:1109-1135`)

### B. Fila do gestor (`GestorSection`)

1. Ao ter `user`, `listGestorQueueClient()` preenche `gestorQueue` e liga `loaded`. Sem `.catch`. (`:151-156`)
2. `listGestorQueue` monta `filters = ["approver_id.eq.<id>"]` e, se há departamentos, `and(approver_id.is.null,requester_department.in.("A","B"))` (aspas duplas removidas dos nomes); a lista é unida por vírgula num `or=(...)` codificado e combinada com `status=eq.GESTOR`, `order=created_at.asc`. (`api.ts:94-102`)
3. Para M1, `module_data.items` vira `items` com `product_code`, `product_name`, `quantity`; outros módulos não trazem itens. (`api.ts:104-126`)
4. Se a URL trouxe `?req=`, depois de `loaded` a seção procura a requisição na fila e abre o diálogo (uma vez), informando à página se achou (`onDeepLinkChecked`). (`approval.tsx:160-171`)
5. "Analisar" abre o diálogo com justificativa, tabela de itens (produto e quantidade) e o campo de observações. (`:322-405`)

### C. Dar ciência

1. `handleApprove` liga `isSaving` e chama `gestorApproveClient(requisitionId, gestorName, notes)`. (`:179-184`)
2. Servidor: `verifyAccessToken` → `assertCanDecide` → `PATCH requisitions` (`status: ABERTO`, `Prefer: return=minimal`) → `INSERT audit_logs`. (`api.ts:246-272`)
3. Navegador, em sucesso: `toast.success`; dispara sem esperar `notifyVpClickClient` (`GESTOR_APPROVED`) e `notifyWhatsappClient` (`COMPRADOR_COTAR` e `REQUISITANTE_CIENCIA_OK`), cada um com `.catch(console.warn)`; fecha o diálogo, zera as observações e recarrega a fila. Erro: `toast.error` com a mensagem recebida. `finally` desliga `isSaving`. (`:182-219`)

### D. Reprovar

1. `handleReject` recusa observações em branco com `toast.error("Informe uma justificativa para reprovar.")` antes de qualquer chamada. (`:221-224`)
2. `gestorRejectClient(requisitionId, gestorName, notes)` envia as observações **sem aparar**; o servidor aceita 1 a 500 caracteres. (`:228`, `api.ts:281`)
3. Servidor: `assertCanDecide` → `PATCH` para `REJEITADO` → `INSERT audit_logs` (`GESTOR_REJECTED`, `details.reason`). (`api.ts:284-310`)
4. Navegador: VP Click `GESTOR_REJECTED` e WhatsApp `REQUISITANTE_REPROVADO_GESTOR` (`rejectionReason`, `requesterId`), mesmo padrão sem esperar. (`approval.tsx:228-254`)

### E. `assertCanDecide` 🟢 (`api.ts:204-235`)

```mermaid
flowchart TD
  A[Ler requisição: ticket, status, approver_id, departamento] --> B{Existe?}
  B -- não --> X1[Erro: Requisição não encontrada.]
  B -- sim --> C{status = GESTOR?}
  C -- não --> X2[Erro: não está mais aguardando ciência]
  C -- sim --> D{approver_id = usuário?}
  D -- sim --> OK[Liberado]
  D -- não --> E{usuário é admin?}
  E -- sim --> OK
  E -- não --> F{sem approver_id e com departamento?}
  F -- não --> X3[Erro: apenas o aprovador designado...]
  F -- sim --> G{usuário gerencia esse departamento?}
  G -- sim --> OK
  G -- não --> X3
```

### F. Visão de admin (`AguardandoGestorSection`)

1. `listAllGestorPendingClient()` ao ter `user`, também sem `.catch`; mesma estrutura de lista e diálogo. (`approval.tsx:410-440`)
2. Servidor: depois de `assertIsAdmin`, lê requisições em `GESTOR` e todas as designações; reúne os IDs de aprovadores e gestores, busca `profiles` por `id=in.(...)`; monta `managerNamesByDept` (texto do departamento → nomes). (`api.ts:132-169`)
3. Para cada requisição: com `approver_id`, `pendingManagerNames = [nome]`; sem, os gestores do **mesmo texto** de departamento; vazio vira `["Nenhum gestor designado"]`. (`api.ts:171-199`)
4. Aprovar e reprovar usam as mesmas funções e os mesmos avisos da fila do gestor; ao terminar recarrega só esta lista (a fila do gestor, se visível, **não** é recarregada). (`approval.tsx:431-500`)

```mermaid
sequenceDiagram
  participant U as Decisor (navegador)
  participant S as Server function (service role)
  participant D as Postgres
  participant N as VP Click / WhatsApp
  U->>S: { requisitionId, accessToken, gestorName, notes ou reason }
  S->>S: verifyAccessToken (GET /auth/v1/user)
  S->>D: SELECT requisição (status, approver_id, departamento)
  S->>D: SELECT user_roles (admin) / department_managers
  S->>D: PATCH requisitions.status (ABERTO ou REJEITADO)
  S->>D: INSERT audit_logs (GESTOR_APPROVED ou GESTOR_REJECTED)
  S-->>U: { ok: true }
  U-)N: avisos sem esperar (falha só console.warn)
  U->>S: recarregar a fila
```

## Fluxos Alternativos

- **Sem sessão no navegador:** `getAccessToken` lança "Sessão expirada. Faça login novamente."; na decisão vira `toast.error`; no escopo, a unit trata como não gestor. 🟢
- **Token inválido no servidor:** "Sessão inválida ou expirada. Faça login novamente." 🟢
- **Requisição já decidida por outra pessoa:** "Esta requisição não está mais aguardando ciência do gestor."; a fila não é recarregada nesse caso (o `reload` fica depois do `await` que falhou), então o item continua na tela até o próximo carregamento. 🟢
- **Usuário sem vínculo:** "Apenas o aprovador designado deste colaborador pode decidir esta requisição." 🟢
- **Falha em qualquer chamada ao banco:** `supabaseRest` lança com a mensagem da resposta ou "Supabase respondeu com status N."; se for o `INSERT` da auditoria, o status já foi alterado. 🟢
- **Falha de aviso:** só `console.warn`; a decisão vale. 🟢
- **Fila vazia:** cartão "Nenhuma requisição aguardando sua ciência." (gestor) ou "Nenhuma requisição travada aguardando gestor." (admin). 🟢
- **Link do WhatsApp para requisição fora da fila:** nada abre; `onDeepLinkChecked(false)`, e a página decide se mostra aviso de "não encontrado" junto com a fila de alçada. 🟡 (`approval.tsx:812-817`)
- **Requisição sem departamento:** aparece como "—"; só `approver_id` ou `admin` a alcançam. 🟢
- **Departamento sem gestor designado, sem aprovador:** o `admin` vê "Nenhum gestor designado". 🟢

## Dependências

- **Supabase** pela chave de serviço (`supabaseRest`): `requisitions`, `department_managers`, `profiles`, `user_roles`, `audit_logs`. 🟢
- **`lib/server-auth::verifyAccessToken`** (consulta `GET /auth/v1/user` com a chave pública) e **`lib/auth-token-client::getAccessToken`**. 🟢
- **`features/auth/auth-context`** (`useAuth`: `user`, `profile`, `hasRole`). 🟢
- **`features/vpclick/client` (`notifyVpClickClient`) e `features/whatsapp/client` (`notifyWhatsappClient`)**, chamados pela tela, não pelo servidor da unit. 🟢
- **`administracao`:** quem mantém `profiles.approver_id` e `department_managers`; o carimbo `requisitions.approver_id` vem do gatilho `stamp_requisition_approver`. 🟢
- **`cotacao`:** recebe as requisições em `ABERTO` e o status é lido por ela. 🟡
- **`whatsapp-sla-links-rapidos` e `vpclick`:** cópias da regra de quem decide (`resolveLiderUserIds`, `resolveGestorUserIds`) e o aviso `LIDER_CIENCIA` na criação. 🟡
- **UI:** `Card`, `Badge`, `Button`, `Dialog`, `Textarea`, `Label`, tabela `excelTable`, `lucide-react`, `sonner`. 🟢

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Decisão e listas por server function com chave de serviço, **depois** de verificar o token; o `id` do decisor sai do token | `api.ts:67-311` | 🟢 |
| Aprovador designado tem precedência; gestor de departamento só como reserva quando não há designado; `admin` sempre | `api.ts:220-232` | 🟢 (ADR-003) |
| Token no corpo de `POST` para não ir à URL | comentário em `api.ts:63-66` | 🟢 |
| Fila filtrada no servidor com `or` de PostgREST, em vez de depender da RLS | `api.ts:94-102` | 🟢 |
| Visão de admin separada, com nomes de quem deve decidir, para achar gargalos | comentário em `api.ts:129-131` | 🟢 |
| Avisos disparados pela **tela** depois da decisão, em vez de pelo servidor | `approval.tsx:182-254` | 🟢 |
| Mesma regra de "quem decide" copiada nos servidores de WhatsApp e VP Click | comentários em `whatsapp/server.ts:141`, `vpclick/server.ts:153-157` | 🟢 |
| Decisão em duas escritas separadas, sem transação | `api.ts:250-270` | 🟢 |
| Etapa só dá "ciência"; a aprovação financeira fica em V3 | texto da tela `approval.tsx:268-271` | 🟢 |
| Nome do ator na auditoria vem do navegador; `actor_id` fica nulo com chave de serviço | `api.ts:266`, `002:126-143` | 🟢 |

## Estado Interno

- **`ApprovalPage` (trechos do gestor):** `isGestor`, `deptsLoaded`, `gestorDeepLinkFound`, `deepLinkReq`. 🟢 (`approval.tsx:681-688`)
- **`GestorSection`:** `gestorQueue`, `selected`, `notes`, `isSaving`, `loaded`, `deepLinkHandled` (ref). 🟢 (`:143-158`)
- **`AguardandoGestorSection`:** `pending`, `selected`, `notes`, `isSaving`, `loaded`. 🟢 (`:414-418`)
- **Persistência:** nenhuma no navegador; as observações se perdem ao fechar o diálogo. 🟢
- **Estado no banco:** `requisitions.status` (`GESTOR` → `ABERTO` ou `REJEITADO`) e `audit_logs`. 🟢
- **Dois cartões, dois estados:** as duas seções têm listas e diálogos separados; decidir numa não atualiza a outra. 🟢

## Observabilidade

- **Auditoria:** `GESTOR_APPROVED` e `GESTOR_REJECTED` com `old_status`, `new_status`, `actor_name`, `details` (`notes` ou `reason`); `actor_id` nulo. 🟢 O rótulo em português vem de `lib/audit-actions.ts`. 🟡
- **Erros ao usuário:** `toast.error` com a mensagem do servidor ou do banco, crua. 🟢
- **Logs:** só `console.warn` das notificações que falham; nada no servidor. 🟢
- **SLA:** a meta de 24 h da etapa `GESTOR` é medida fora desta unit (`whatsapp-sla-links-rapidos`, `analytics`). 🟡

## Riscos e Lacunas

- 🔴 **Decisão não atômica e sem trava de status:** o `PATCH` filtra só por `id`, o resultado não é conferido e a auditoria vem depois; duas decisões simultâneas ou uma falha da auditoria divergem estado e registro. 🟢
- 🔴 **Autoaprovação possível:** nenhuma comparação com o solicitante. 🟡
- 🔴 **Autoria da decisão fraca:** `gestorName` do navegador e `actor_id` nulo. 🟢
- 🟡 **Regra de "quem decide" em três cópias**, e os avisos ignoram o `admin`. 🟢
- 🟡 **Departamento por texto:** igualdade exata e aspas removidas no filtro da fila; variação de grafia isola a requisição. 🟢
- 🟡 **Erros de carga sem tratamento:** escopo falho vira "não gestor"; fila e visão de admin sem `catch` (a seção não aparece). 🟢
- 🟡 **Avisos só pela tela:** fechar a aba antes de os `fetch` saírem perde os avisos; sem reenvio. 🟡
- 🟡 **Recarga pulada em erro:** quando a decisão falha porque outra pessoa decidiu antes, a lista fica desatualizada. 🟢
- 🟡 **Observações sem `trim` na reprovação:** a tela confere com `trim`, mas envia o texto original (espaços nas pontas gravados). 🟢
- 🟡 **Sem paginação nem limite** nas duas listas; nomes buscados por `id=in.(...)` numa só URL, que cresce com o número de aprovadores e gestores. 🟡
- 🟡 **`toLocaleDateString("pt-BR")` no servidor:** o dia depende do fuso do processo. 🟡
- 🟡 **Cópia de `assertIsAdmin`** em `gestor/api.ts` e `admin/server.ts`. 🟢
- 🔴 **Testes:** nenhum para a unit. 🟢
- 🔴 **Cobertura:** não li a seção V3 de `approval.tsx` (fora desta unit), o gatilho `stamp_requisition_approver` por inteiro (lido em `administracao`) nem o estado de produção de `requisitions` (ADR-016); a migração que criou `GESTOR` no enum segue ausente (L1).
