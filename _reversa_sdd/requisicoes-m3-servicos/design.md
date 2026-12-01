# requisicoes-m3-servicos, Design Técnico

> Spec `design.md` da unit **M3 — Serviços**: o COMO.
> Fontes: `src/routes/services.tsx` (lido por inteiro), `src/lib/{number,utils}.ts`, `src/features/requisitions/{client,api}.ts`.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Interface

### Rota

| Item | Valor |
|------|-------|
| Arquivo | `src/routes/services.tsx`, rota `/services` 🟢 |
| `validateSearch` | `edit` e `duplicate` (strings, número do ticket) 🟢 (`:80-84`) |
| Título da página | "M3 Serviços — VPRequisições" 🟢 |
| Wizard | `STEPS`: Serviço, Escopo, Prazo (3 passos, **sem Revisão**) 🟢 (`:67`) |
| Sessão | `useAuth()` → `session`, `profile`, `user` 🟢 |

### Funções usadas pela rota

| Símbolo | Origem | Observação |
|---------|--------|------------|
| `supabaseBrowser.from("requisitions").insert` | browser, RLS | Criação direta 🟢 (`:398`) |
| `supabaseBrowser.from("audit_logs").insert` | browser, RLS | `REQUISITION_CREATED` 🟢 (`:426`) |
| `updateRequisitionClient` | `features/requisitions/client.ts` | Só na edição; vai ao servidor 🟢 |
| `notifyVpClickClient` | `features/vpclick/client` | `V1` 🟢 |
| `notifyWhatsappClient` | `features/whatsapp/client` | `LIDER_CIENCIA` 🟢 |
| `parseBRLNumber` | `lib/number.ts:15` | Texto em pt-BR → `number \| null`; vírgula é decimal, pontos são milhar 🟢 |
| `parseLocalDate` | `lib/utils.ts:18` | `YYYY-MM-DD` → `Date` local 🟢 |
| `friendlySupabaseError` | `lib/supabase-error` | Mensagem de erro ao usuário 🟢 |

Não há `requisition_items`, upload de storage, nem escalonamento `GESTOR_URGENT` nesta unit. 🟢

### Forma de `module_data` (M3) 🟢

```json
{
  "service_type": "CONSULTORIA|MANUTENCAO|PROJETO|AUDITORIA|LIMPEZA|TI|JURIDICO|OUTRO",
  "scope_of_work": "string",
  "deliverables": "string",
  "execution_location": "string",
  "measurement_criteria": "string",
  "pre_negotiated_price": 0,
  "milestones": [{ "description": "string", "percentage": 100 }]
}
```

Colunas diretas de `requisitions` na criação: `module='M3'`, `title="<nome> (<rótulo do tipo>)"`, `description` (descrição do serviço), `justification`, `urgency` (escolhida), `desired_date` (prazo), `requester_*`, `status='GESTOR'`. 🟢 (`:398-411`)

> `service_name` **não** é gravado em `module_data`: existe só dentro do `title` e é recuperado no carregamento por corte no último `" ("`. 🟢 (`:204-206`)
> `pre_negotiated_price` é `null` quando vazio; `milestones` é `null` se a lista estiver vazia, o que a UI não permite. 🟢 (`:370-371`)

## Fluxo Principal (criação)

1. "Nova Requisição" → `resetForm()` e abre o diálogo. (`:480-486`)
2. **Passo 1, Serviço.** Nome, tipo, descrição e preço pré-negociado opcional. "Próximo" → `validateStep()` (`:301-348`). (`:350-355`)
3. **Passo 2, Escopo.** Escopo, entregáveis, critério de medição, local de execução e marcos (1 a 5, soma 100%). (`:316-332`, `:591-682`)
4. **Passo 3, Prazo.** Calendário (bloqueia datas antes de hoje + 3 dias), urgência em 4 botões coloridos, justificativa. Botão "Enviar Requisição". (`:333-346`, `:700-767`)
5. `handleSubmit` (`:357`):
   1. `validateStep()` do passo atual (o 3, o último).
   2. Monta o título `computedTitle` e o `moduleData`. (`:363-372`)
   3. Se `editMode`: `updateRequisitionClient`, toast com o ordinal, reset, navega a `/logs`. (`:374-397`)
   4. Senão: `INSERT` em `requisitions`. (`:398-413`)
   5. `SELECT` da última M3 do solicitante, "para não acionar policy de SELECT durante INSERT". (`:415-423`)
   6. Se achou: `INSERT` de `audit_logs` `REQUISITION_CREATED`. Falha vira `console.warn`. (`:425-435`)
   7. Toast de sucesso, notificações `V1` e `LIDER_CIENCIA` (`.catch(console.warn)`). (`:437-455`)
   8. Fecha, `resetForm`, `loadTickets()`. (`:456-458`)
6. Exceção → `toast.error(friendlySupabaseError(err))`; `finally` libera `isSubmitting`. (`:459-463`)

```mermaid
flowchart TD
  A[Nova Requisição] --> B[Passo 1 Serviço]
  B -->|validateStep| C[Passo 2 Escopo + marcos]
  C -->|soma = 100%| D[Passo 3 Prazo + urgência]
  D --> F[handleSubmit]
  F --> H[INSERT requisitions GESTOR]
  H --> I[SELECT última M3 do solicitante]
  I --> K[INSERT audit_logs REQUISITION_CREATED]
  K --> L[Notificações V1 + LIDER_CIENCIA]
```

### Cálculos e derivações

```text
totalPercentage = soma(Number(m.percentage) || 0)           // :269
minDate         = hoje (início do dia) + 3 dias              // :466
computedTitle   = `${serviceName} (${rótulo(serviceType)})`  // :363
nome ao carregar = título cortado no último " ("             // :204-206
```
🟢

## Fluxos Alternativos

- **Editar (`?edit=<ticket>`):** carrega por `ticket_number`; define `editMode`, `editReqId`, `editEdition`; reidrata campos, marcos e prazo; volta ao passo 0 e abre o diálogo. (`:179-225`) 🟢
- **Duplicar (`?duplicate=<ticket>`):** idem, sem `editMode` e **sem prazo**; `toast.info` com o ticket de origem. (`:194-198`, `:217-221`) 🟢
- **Ticket não encontrado:** `toast.error("Requisição não encontrada.")`, o diálogo não abre. (`:189-192`) 🟢
- **Marcos:** `addMilestone` insere `{description:"", percentage:0}`; `removeMilestone` só aparece com mais de 1; botão de adicionar some com 5. (`:271-282`, `:669-681`) 🟢
- **Rascunho:** restaura passo e todos os campos, inclusive marcos e prazo. (`:150-173`) 🟢
- **Fechar o diálogo:** `onOpenChange` só aceita abrir; o X é escondido. Fecha por "Cancelar" (passo 0) ou por conclusão. (`:498-504`, `:772`) 🟢
- **`Stepper`:** só volta a passos anteriores (componente compartilhado, `stepper.tsx:31`). 🟢
- **Falha de auditoria ou ticket não achado:** o ticket existe, mas sem `REQUISITION_CREATED`; o usuário vê sucesso. 🟢

## Dependências

- **Supabase** (`supabaseBrowser`): `requisitions` e `audit_logs`. 🟢
- **`requisitions/api.ts::updateRequisition`** (service-role): edição. Em M3 só atualiza dados e `edition`; não há itens a sincronizar. 🟢
- **`quotations`**: cotação de M3 como serviço, sem itens por linha. Unit `cotacao`. 🟡 Não li o caminho de M3 na cotação.
- **`pdf`**: M3 cai no dump genérico `Object.entries(moduleData)` (`template.ts:45` só dá o rótulo "Serviço"). Unit `pdf`. 🟡
- **`vpclick`** e **`whatsapp-sla-links-rapidos`**: `V1` e `LIDER_CIENCIA`. 🟢
- **`autenticacao-e-papeis`**: `useAuth`. 🟢
- **UI:** `Stepper`, `TicketsTable`, `Calendar`, `Popover`, `Select`, `Dialog`, `date-fns` (`addDays`, `startOfDay`, `format`, `ptBR`). 🟢

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Urgência escolhida pelo usuário, sem regra nem escalonamento | `services.tsx:60`, `:338`, `:438-455` | 🟢 |
| Marcos de pagamento como lista com soma obrigatória de 100% | `:321-331` | 🟢 |
| Nome do serviço embutido no título, sem campo próprio no `module_data` | `:204-206`, `:363` | 🟢 |
| Prazo mínimo de hoje + 3 dias só no calendário | `:466`, `:715` | 🟢 |
| Criação no browser, sob RLS, com auditoria feita pela rota | `:398-435` | 🟢 (ADR-002) |
| `INSERT` e `SELECT` do ticket separados por causa da policy | `:415` (comentário) | 🟢 |
| Duplicar não copia o prazo | `:217-221` | 🟢 |
| Rascunho em `sessionStorage` (`vpreq_m3`) | `:78`, `:150-173`, `:227-267` | 🟢 |
| Sem passo de Revisão (3 passos) | `:67-71` | 🟢 |

## Estado Interno

- **React state:** `step`, `stepAttempted`, `serviceName`, `serviceType`, `description`, `preNegotiatedPrice`, `scopeOfWork`, `deliverables`, `executionLocation`, `measurementCriteria`, `milestones[]`, `deadline`, `deadlineOpen`, `urgencyLevel`, `justification`, `editMode`, `editReqId`, `editEdition`, `duplicateFrom`, `isSubmitting`, `tickets`, `dialogOpen`. 🟢
- **Derivado:** `totalPercentage`, `minDate` (recalculado a cada render). 🟢
- **`sessionStorage` `vpreq_m3`:** espelho dos campos; limpo por `resetForm`. 🟢
- Sem arquivos e sem `ObjectURL`, ao contrário de M1 e M2. 🟢

## Observabilidade

- `console.warn("[audit_logs]", ...)` e `.catch(console.warn)` nas notificações. 🟢
- Rastro: `REQUISITION_CREATED` gravado **pelo cliente** (`details { module: 'M3', urgency }`). Depende de a RLS permitir `INSERT` de `audit_logs` ao usuário comum. 🟡
- Erros de usuário via `toast` (sonner). 🟢

## Riscos e Lacunas

- 🔴 **Edição que não se desliga ao cancelar:** `editMode`/`editReqId` só voltam a `false` após edição bem-sucedida (`:392-394`); `resetForm` (`:284-299`) não os limpa. Cancelar uma edição e clicar "Nova Requisição" abre em modo de edição e o envio atualiza o ticket antigo com os dados novos. Mesmo padrão de M1 e M2. Não reproduzido. 🟡
- 🔴 **Autorização da edição:** `updateRequisition` sem token (igual a M1 e M2).
- 🔴 **Auditoria no cliente:** `REQUISITION_CREATED` gravado pelo browser (igual a M2); em M1 não é gravado.
- 🟡 **Ticket por "última M3 do solicitante"** (`:416-423`): mesma corrida de M1 e M2. Se não achar, a auditoria é pulada e o toast mostra ticket vazio.
- 🟡 **Marcos sem validação de faixa:** só `min`/`max` HTML; percentuais negativos ou acima de 100 que somem 100 passam (`:269`, `:655-661`). `Number(e.target.value)` aceita decimais, e com campo vazio vira `0`.
- 🟡 **Prazo mínimo só na interface:** `validateStep` só checa se há data (`:334`); o rascunho e a edição podem trazer data anterior ao mínimo sem barreira.
- 🟡 **Prazo e fuso:** `deadline.toISOString().slice(0,10)` (`:381`, `:404`): no Brasil (UTC−3) a data se mantém; em fusos a leste de UTC deslocaria um dia.
- 🟡 **Título como fonte do nome:** o nome do serviço só existe dentro do `title`. Um título alterado fora desta rota, ou sem o sufixo de tipo, faria o corte no último `" ("` devolver o nome errado. Com o sufixo presente, nomes com parênteses (ex.: "Obra (A)") funcionam. (`:204-206`)
- 🟡 **Campos sem consumo:** `pre_negotiated_price` e `milestones` não são lidos fora da rota (busca em `src/`); só chegam ao PDF pelo dump genérico. Confirmar se algum relatório, view SQL ou a Cotação os usa.
- 🟡 **Cancelar mantém rascunho** em `sessionStorage` (igual a M2).
- 🟡 **Local de execução sem `maxLength`** (`:625`).
- 🟡 **Urgência sem regra:** qualquer solicitante pode marcar `URGENT` sem justificativa extra, ao contrário de M2.
- 🔴 Sem teste de rota para M3.
