# requisicoes-m4-manutencao, Design Técnico

> Spec `design.md` da unit **M4 — Manutenção**: o COMO.
> Fontes: `src/routes/maintenance.tsx` (614 linhas, lido por inteiro), `src/features/requisitions/{client,api}.ts`, `src/components/ui/stepper.tsx`.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Interface

### Rota

| Item | Valor |
|------|-------|
| Arquivo | `src/routes/maintenance.tsx`, rota `/maintenance` 🟢 |
| `validateSearch` | `edit` e `duplicate` (strings, número do ticket) 🟢 (`:66-69`) |
| Título da página | "M4 Manutenção — VPRequisições" 🟢 (`:72`) |
| Wizard | `STEPS`: Equipamento, Problema, Prioridade (3 passos, **sem Revisão**) 🟢 (`:57-61`) |
| Sessão | `useAuth()` → `session`, `profile`, `user` 🟢 |
| Diálogo | `max-w-2xl`; `onOpenChange` só aceita abrir, e o X é escondido (`[&>button]:hidden`). Fecha por "Cancelar" (passo 0) ou por conclusão. 🟢 (`:424-430`) |

### Funções usadas pela rota

| Símbolo | Origem | Observação |
|---------|--------|------------|
| `supabaseBrowser.from("requisitions").insert` | browser, RLS | Criação direta 🟢 (`:324`) |
| `supabaseBrowser.from("audit_logs").insert` | browser, RLS | `REQUISITION_CREATED` 🟢 (`:352`) |
| `updateRequisitionClient` | `features/requisitions/client.ts` | Só na edição; vai ao servidor 🟢 (`:301`) |
| `notifyVpClickClient` | `features/vpclick/client` | `V1` 🟢 (`:366`) |
| `notifyWhatsappClient` | `features/whatsapp/client` | `LIDER_CIENCIA` 🟢 (`:374`) |
| `friendlySupabaseError` | `lib/supabase-error` | Mensagem de erro ao usuário 🟢 |
| `FIELD_ERROR_CLASS` | `lib/field-error` | Destaque de campo inválido depois da 1ª tentativa de avançar 🟢 |

Não há `requisition_items`, upload de storage, cálculo monetário, data desejada nem escalonamento `GESTOR_URGENT` nesta unit. 🟢

### Forma de `module_data` (M4) 🟢

```json
{
  "equipment_name": "string",
  "equipment_tag": "string",
  "sector": "string",
  "maintenance_type": "CORRETIVA|PREVENTIVA|PREDITIVA",
  "machine_down": false
}
```

Colunas diretas de `requisitions` na criação: `module='M4'`, `title="<equipamento>[ (<TAG>)] — <TIPO>"`, `description` (descrição do problema), `justification`, `urgency` (escolhida), `desired_date = null`, `requester_name/email/department/profile_id`, `status='GESTOR'`. 🟢 (`:324-337`)

> `equipment_tag` é gravado como `""` quando vazio (não `null`). 🟢 (`:294`)
> `requester_department` cai em `"Não informado"` se o perfil não tiver departamento; `requester_name` cai em e-mail e depois em `"Usuário VP"`. 🟢 (`:331-333`)

## Fluxo Principal (criação)

1. "Nova Requisição" → `resetForm()` e abre o diálogo. (`:406-411`)
2. **Passo 1, Equipamento.** Nome (`maxLength` 200), TAG opcional e Setor/Linha. "Próximo" → `validateStep()` (`:244-254`). (`:278-283`, `:448-480`)
3. **Passo 2, Problema.** Tipo (Select), descrição (`maxLength` 1000, contador) e Switch "Máquina Parada?". Ao ligar, `handleMachineDown` fixa `urgencyLevel = "URGENT"`. (`:225-228`, `:482-528`)
4. **Passo 3, Prioridade.** Quatro botões de urgência, aviso vermelho se `machineDown`, justificativa (`maxLength` 500, contador). Botão "Enviar Requisição". (`:530-584`)
5. `handleSubmit` (`:285`):
   1. `validateStep()` do passo atual (o 3, o último).
   2. Monta `computedTitle` e `moduleData`. (`:291-298`)
   3. Se `editMode && editReqId`: `updateRequisitionClient` com `desiredDate: null`, toast com o ordinal, `resetForm`, zera o estado de edição, navega a `/logs`. (`:300-323`)
   4. Senão: `INSERT` em `requisitions`. (`:324-339`)
   5. `SELECT` da última M4 do solicitante, "para não acionar policy de SELECT durante INSERT". (`:341-349`)
   6. Se achou: `INSERT` de `audit_logs` `REQUISITION_CREATED`. Falha vira `console.warn`. (`:351-361`)
   7. Toast de sucesso, notificações `V1` e `LIDER_CIENCIA` (`.catch(console.warn)`). (`:363-383`)
   8. Fecha, `resetForm`, `loadTickets()`. (`:384-386`)
6. Exceção → `toast.error(friendlySupabaseError(err))`; `finally` libera `isSubmitting`. (`:387-391`)

```mermaid
flowchart TD
  A[Nova Requisição] --> B[Passo 1 Equipamento]
  B -->|validateStep| C[Passo 2 Problema]
  C -->|Máquina Parada ligada| C1[urgency = URGENT]
  C -->|validateStep| D[Passo 3 Prioridade]
  C1 --> D
  D --> F[handleSubmit]
  F --> H[INSERT requisitions GESTOR, desired_date null]
  H --> I[SELECT última M4 do solicitante]
  I --> K[INSERT audit_logs REQUISITION_CREATED]
  K --> L[Notificações V1 + LIDER_CIENCIA]
```

### Derivações

```text
computedTitle   = `${equipamento}${TAG ? ` (${TAG})` : ""} — ${maintenanceType}`   // :291 (enum cru)
titulo notific. = `${equipamento} — ${maintenanceType}`                            // :370, :378 (sem TAG)
urgência        = machineDown ligado → "URGENT" (uma vez, ao ligar)                // :225-228
```
🟢

## Fluxos Alternativos

- **Editar (`?edit=<ticket>`):** carrega por `ticket_number` (`id,description,justification,urgency,module_data,edition`); define `editMode`, `editReqId`, `editEdition`; reidrata campos; volta ao passo 0 e abre o diálogo. Título do diálogo: "Editando <ticket> — <edition+1>ª Edição". (`:152-188`, `:433-438`) 🟢
- **Duplicar (`?duplicate=<ticket>`):** idem, sem `editMode`; `toast.info` com o ticket de origem; título "... copiada de <ticket>". Como M4 não tem data, nada é omitido na cópia. (`:167-171`) 🟢
- **Ticket não encontrado:** `toast.error("Requisição não encontrada.")`, o diálogo não abre. (`:162-165`) 🟢
- **Rascunho:** restaura passo e todos os campos quando `s.open` é verdadeiro, com checagem de tipo por campo. Gravação a cada mudança com o diálogo aberto. (`:127-146`, `:190-222`) 🟢
- **Desligar "Máquina Parada?":** só muda o flag; a urgência continua `URGENT`. (`:225-228`) 🟢
- **Baixar a urgência com máquina parada:** permitido; o aviso vermelho continua na tela, mas o botão escolhido vale. (`:534-541`, `:552`) 🟢
- **`Stepper`:** só volta a passos anteriores (componente compartilhado, `stepper.tsx:31`). 🟢
- **Falha de auditoria ou ticket não achado:** o ticket existe, mas sem `REQUISITION_CREATED`; o usuário vê sucesso e o toast sai com descrição vazia. 🟢

## Dependências

- **Supabase** (`supabaseBrowser`): `requisitions` e `audit_logs`. 🟢
- **`requisitions/api.ts::updateRequisition`** (service-role): edição. Em M4 só atualiza dados e `edition`; não há itens a sincronizar. 🟢
- **`quotations`**: cotação de M4 como manutenção, sem itens por linha. Unit `cotacao`. 🟡 Não li o caminho de M4 na cotação.
- **`pdf`**: M4 cai no dump genérico `Object.entries(moduleData)`; `template.ts:46` só dá o rótulo "Manutenção". Unit `pdf`. 🟡
- **`vpclick`** e **`whatsapp-sla-links-rapidos`**: `V1` e `LIDER_CIENCIA`. 🟢
- **`autenticacao-e-papeis`**: `useAuth`. 🟢
- **UI:** `Stepper`, `TicketsTable`, `Switch`, `Select`, `Textarea`, `Dialog`, ícones `lucide-react` (`HardHat`, `Cog`, `AlertTriangle`, `ClipboardList`). 🟢

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Urgência escolhida pelo usuário; "Máquina Parada?" só a eleva uma vez | `maintenance.tsx:50`, `:225-228` | 🟢 |
| Sem escalonamento `GESTOR_URGENT`, mesmo com `URGENT` | `:366-383` | 🟢 |
| Sem data desejada (`desired_date = null`) | `:307`, `:330` | 🟢 |
| `module_data` mínimo, com 5 campos, e o texto do problema na coluna `description` | `:292-298`, `:327` | 🟢 |
| Título com o valor cru do enum (`CORRETIVA`) em vez do rótulo | `:291` | 🟢 |
| Criação no browser, sob RLS, com auditoria feita pela rota | `:324-361` | 🟢 (ADR-002) |
| `INSERT` e `SELECT` do ticket separados por causa da policy | `:341` (comentário) | 🟢 |
| Rascunho em `sessionStorage` (`vpreq_m4`) | `:63`, `:127-146`, `:190-222` | 🟢 |
| Sem passo de Revisão (3 passos) | `:57-61` | 🟢 |

## Estado Interno

- **React state:** `step`, `stepAttempted`, `isSubmitting`, `editMode`, `editReqId`, `editEdition`, `duplicateFrom`, `equipmentName`, `equipmentTag`, `sector`, `maintenanceType`, `problemDescription`, `machineDown`, `urgencyLevel`, `justification`, `tickets`, `dialogOpen`. 🟢 (`:83-105`)
- **`stepAttempted`:** zerado a cada troca de passo (`:87-89`); controla o destaque de erro por campo. 🟢
- **`sessionStorage` `vpreq_m4`:** espelho dos campos; limpo por `resetForm`. 🟢
- Nenhum valor derivado e nenhum `ObjectURL`; sem arquivos, ao contrário de M1 e M2. 🟢

## Observabilidade

- `console.warn("[audit_logs]", ...)` e `.catch(console.warn)` nas notificações. 🟢
- Rastro: `REQUISITION_CREATED` gravado **pelo cliente** (`details { module: 'M4', urgency }`). Não registra `machine_down`. Depende de a RLS permitir `INSERT` de `audit_logs` ao usuário comum. 🟡
- Erros de usuário via `toast` (sonner). 🟢

## Riscos e Lacunas

- 🔴 **Máquina parada sem rastro nem prioridade garantida:** a urgência pode ser baixada depois de ligar o flag (RN-06), o evento de auditoria não leva `machine_down`, e nada fora da rota lê o campo. Uma parada de linha pode seguir o fluxo como `LOW`, sem aviso. Confirmar a regra desejada.
- 🔴 **Edição que não se desliga ao cancelar:** `editMode`/`editReqId` só voltam a `false` após edição bem-sucedida (`:318-320`); `resetForm` (`:230-242`) não os limpa. Cancelar uma edição e clicar "Nova Requisição" abre em modo de edição e o envio atualiza o ticket antigo com os dados novos. Mesmo padrão de M1 a M3. Não reproduzido. 🟡
- 🔴 **Autorização da edição:** `updateRequisition` sem token (igual a M1 a M3).
- 🔴 **Auditoria no cliente:** `REQUISITION_CREATED` gravado pelo browser (igual a M2 e M3); em M1 não é gravado.
- 🟡 **Validação de tamanho sem `trim`:** nome do equipamento usa `length < 3` sem `trim()` (`:246`), e descrição e justificativa também (`:260`, `:270`). Três espaços passam. O setor, ao contrário, usa `trim()` (`:250`).
- 🟡 **Limites só na interface:** os máximos (200, 1000, 500) são `maxLength` HTML; TAG e setor não têm limite. Chamada direta ao Supabase não é barrada por eles.
- 🟡 **Ticket por "última M4 do solicitante"** (`:342-349`): mesma corrida de M1 a M3. Se não achar, a auditoria é pulada e o toast mostra ticket vazio, e as notificações saem com `requisitionId` e `ticketNumber` vazios. 🟡 Ver como `vpclick` e WhatsApp tratam id vazio.
- 🟡 **Título com enum cru** nos tickets e nas notificações (`— CORRETIVA`); se o rótulo era o desejado, é divergência de texto.
- 🟡 **Campos sem consumo:** `machine_down`, `equipment_tag` e `maintenance_type` não são lidos fora da rota (busca em `src/`); só chegam ao PDF pelo dump genérico.
- 🟡 **Cancelar mantém rascunho** em `sessionStorage` (igual a M2 e M3).
- 🔴 Sem teste de rota para M4.
