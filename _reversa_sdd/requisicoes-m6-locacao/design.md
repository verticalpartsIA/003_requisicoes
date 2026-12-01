# requisicoes-m6-locacao, Design Técnico

> Spec `design.md` da unit **M6 — Locação**: o COMO.
> Fontes: `src/routes/rental.tsx` (1017 linhas, lido por inteiro), `src/features/requisitions/{client,api}.ts`, bloco M6 de `src/features/pdf/template.ts` (`:413-427`) e de `src/routes/movimentacoes.tsx` (`:786-836`).
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Interface

### Rota

| Item | Valor |
|------|-------|
| Arquivo | `src/routes/rental.tsx`, rota `/rental` 🟢 |
| `validateSearch` | `edit` e `duplicate` (strings, número do ticket) 🟢 (`:91-95`) |
| Título da página | "M6 Locação — VPRequisições" 🟢 (`:98`) |
| Wizard | `STEPS`: Equipamento, Período, Justificativa, **Revisão** (4 passos) 🟢 (`:81-86`) |
| Sessão | `useAuth()` → `session`, `profile`, `user`; `useRouter()` para navegar a `/logs` 🟢 |
| Diálogo | `max-w-2xl`; `onOpenChange` só aceita abrir, X escondido. Fecha por "Cancelar" (passo 0) ou conclusão. 🟢 (`:554-560`) |
| Constantes | `LONG_RENTAL_DAYS = 30`, `DIALOG_KEY = "vpreq_m6"` 🟢 (`:88-89`) |

### Enums

| Enum | Valores | Linha |
|------|---------|-------|
| `EQUIPMENT_CATEGORIES` | `GUINDASTE`, `PLATAFORMA`, `ANDAIME`, `BETONEIRA`, `ESCAVADEIRA`, `GERADOR`, `COMPRESSOR`, `EMPILHADEIRA`, `PALETEIRA_HIDRAULICA`, `PALETEIRA_ELETRICA`, `CAMINHAO_MUNCK`, `CHAPA`, `VEICULO`, `OUTRO` | `:41-56` |
| `ART_REQUIRED_CATEGORIES` | `GUINDASTE`, `PLATAFORMA`, `ANDAIME`, `ESCAVADEIRA`, `CAMINHAO_MUNCK` | `:58-66` |
| `ART_STATUS_OPTIONS` | `EMITIR`, `TEMOS`, `NAO_SEI` | `:68-72` |
| `URGENCY` | `LOW`, `MEDIUM`, `HIGH`, `URGENT` | `:74-79` |

🟢 `ART_STATUS_LABELS` (rótulos curtos "Precisa emitir", "Já existe", "Não informado") é **outra tabela**, local em `movimentacoes.tsx:798-802`, diferente dos rótulos longos da rota. 🟡 Risco de divergência ao mudar um valor.

### Funções usadas pela rota

| Símbolo | Origem | Observação |
|---------|--------|------------|
| `supabaseBrowser.from("requisitions").insert` | browser, RLS | Criação direta 🟢 (`:456`) |
| `supabaseBrowser.from("audit_logs").insert` | browser, RLS | `REQUISITION_CREATED` 🟢 (`:484`) |
| `supabaseBrowser.storage.from("travel-docs").upload` | browser, RLS de storage | Norma do cliente, `upsert: true` 🟢 (`:409`) |
| `updateRequisitionClient` | `features/requisitions/client.ts` | Só na edição; vai ao servidor 🟢 (`:435`) |
| `notifyVpClickClient` | `features/vpclick/client` | `V1` 🟢 (`:496`) |
| `notifyWhatsappClient` | `features/whatsapp/client` | `LIDER_CIENCIA` 🟢 (`:504`) |
| `differenceInCalendarDays`, `startOfDay`, `format` | `date-fns` | Período, calendário, revisão 🟢 |
| `parseLocalDate` | `lib/utils.ts` | `YYYY-MM-DD` → `Date` local 🟢 |
| `friendlySupabaseError` | `lib/supabase-error` | Mensagem de erro ao usuário 🟢 |

Não há `requisition_items`, cálculo monetário nem escalonamento `GESTOR_URGENT` nesta unit. 🟢

### Forma de `module_data` (M6) 🟢

```json
{
  "categories": ["GUINDASTE", "CAMINHAO_MUNCK"],
  "category": "GUINDASTE",
  "specs": "string",
  "quantity": 1,
  "is_construction_site": true,
  "project_number": "string|null",
  "needs_art": true,
  "art_status": "EMITIR|TEMOS|NAO_SEI|null",
  "needs_security_induction": false,
  "client_norm_path": "string|null",
  "start_date": "YYYY-MM-DD",
  "end_date": "YYYY-MM-DD",
  "rental_days": 5,
  "delivery_location": "string",
  "long_rental": false
}
```

Notas de gravação (`:416-432`):

- `category` é o campo legado: sempre `categories[0] ?? ""`. 🟢
- `art_status`, `needs_security_induction` e `client_norm_path` só saem preenchidos se `needsArt`; senão `null`, `false` e `null`. 🟢
- `start_date` e `end_date` usam `toISOString().slice(0,10)` sobre `Date` local à meia-noite: no Brasil (UTC−3) a data se mantém. Podem sair `undefined` se faltarem, mas `validateStep` impede. 🟡
- `specs` é gravado `""` quando vazio (não `null`). 🟢
- `rental_days` e `long_rental` são **derivados** e gravados; se o código de cálculo mudar, os tickets antigos mantêm o valor gravado. 🟢

Colunas diretas de `requisitions` na criação: `module='M6'`, `title="Locação: <categorias> — <N> dia(s)"`, `description` (a **justificativa**), `justification`, `urgency` (escolhida), `desired_date` (início), `requester_*`, `status='GESTOR'`. 🟢 (`:456-469`)

## Fluxo Principal (criação)

1. "Nova Requisição" → `resetForm()` e abre o diálogo. (`:536-545`)
2. **Passo 1, Equipamento.** Grade de 14 categorias (multi-seleção); se `needsArt`, a seção "Segurança e Documentação" (ART, indução, norma); especificações, quantidade (padrão "1"), "É obra?" e número da obra. `validateStep()` (`:336-353`). (`:574-740`)
3. **Passo 2, Período.** Calendários de início e de término, aviso de período ou de locação longa, local de entrega. (`:354-371`, `:742-847`)
4. **Passo 3, Justificativa.** Quatro botões de urgência e justificativa, com mínimo de 50 caracteres em locação longa. (`:372-387`, `:849-912`)
5. **Passo 4, Revisão.** Resumo somente leitura; botão "Enviar Requisição" (ou "Salvar Edição"). (`:914-1011`)
6. `handleSubmit` (`:398`):
   1. `validateStep()` do passo atual (o 4, que **não tem regra própria**, então sempre passa). **Os passos 1 a 3 não são revalidados.** 🟢
   2. Se há `clientNormFile`: sobe para `m6/<user-id>/<timestamp>.<ext>` em `travel-docs`; erro vira `console.warn` e o caminho antigo (da edição) é mantido. (`:405-414`)
   3. Monta `moduleData`. (`:416-432`)
   4. Se `editMode && editReqId`: `updateRequisitionClient` com `desiredDate` = início, `description` = justificativa, toast com o ordinal, `resetForm`, navega a `/logs`. (`:434-454`)
   5. Senão: `INSERT` em `requisitions`. (`:456-471`)
   6. `SELECT` da última M6 do solicitante, "para não acionar policy de SELECT durante INSERT". (`:473-481`)
   7. Se achou: `INSERT` de `audit_logs` `REQUISITION_CREATED`. Falha vira `console.warn`. (`:483-493`)
   8. Toast de sucesso, notificações `V1` e `LIDER_CIENCIA` (`.catch(console.warn)`). (`:495-513`)
   9. Fecha, `resetForm`, `loadTickets()`. (`:514-516`)
7. Exceção → `toast.error(friendlySupabaseError(err))`; `finally` libera `isSubmitting`. (`:517-521`)

```mermaid
flowchart TD
  A[Nova Requisição] --> B[Passo 1 Equipamento]
  B -->|categoria com ART| B1[Seção ART, indução, norma]
  B1 --> B
  B -->|validateStep| C[Passo 2 Período]
  C -->|dias > 30| C1[Locação longa]
  C1 --> D
  C -->|validateStep| D[Passo 3 Justificativa]
  D -->|longa: mín. 50 caracteres| E[Passo 4 Revisão]
  E --> F[handleSubmit]
  F --> G[Upload norma travel-docs]
  G --> H[INSERT requisitions GESTOR, desired_date = início]
  H --> I[SELECT última M6 do solicitante]
  I --> K[INSERT audit_logs REQUISITION_CREATED]
  K --> L[Notificações V1 + LIDER_CIENCIA]
```

### Derivações

```text
needsArt       = categories.some(c => ART_REQUIRED_CATEGORIES.includes(c))          // :133
rentalDays     = (início && término) ? differenceInCalendarDays(término, início) : 0 // :147
isLongRental   = rentalDays > 30                                                    // :152
categoryLabel  = categories.map(rótulo).join(" + ") || "Locação"                    // :154
título         = `Locação: ${categoryLabel} — ${rentalDays} dia(s)`                  // :458
início mínimo  = hoje (início do dia)                                               // :771
término mínimo = início do dia do início (ou de hoje, sem início)                    // :803
```
🟢

## Fluxos Alternativos

- **Editar (`?edit=<ticket>`):** carrega por `ticket_number` **e** `module = 'M6'` (`id,edition,urgency,justification,desired_date,module_data`); define `editMode`, `editReqId`, `editEdition`; reidrata campos; guarda o caminho da norma antiga; restaura as datas via `parseLocalDate`; **apaga o rascunho**; abre o diálogo. (`:214-268`) 🟢
- **Duplicar (`?duplicate=<ticket>`):** idem, mas **sem** datas e **sem** norma; `toast.info` com o ticket de origem; título "... copiada de <ticket>". (`:230-234`, `:253-260`) 🟢
- **Ticket não encontrado ou de outro módulo:** `toast.error("Requisição não encontrada.")`, o diálogo não abre. (`:225-228`) 🟢
- **Rascunho:** restaura passo e campos quando `s.open` é verdadeiro, aceitando `categories` ou o legado `category`; **não** guarda a norma. Gravação a cada mudança com o diálogo aberto. (`:182-208`, `:270-310`) 🟢
- **Dados legados:** ticket antigo com `category` (texto) vira `categories = [category]` ao carregar. `quantity` só é aceito se for `number`. (`:240-244`) 🟢
- **Categoria com ART desmarcada:** a seção some, mas `artStatus`, `needsSecurityInduction` e `clientNormFile` **continuam no estado**; a gravação os zera (RN-11), mas o arquivo ainda sobe (RN-13). 🟢
- **Norma:** só pode ser trocada, não removida; rótulo "Anexar documento" / "Trocar documento" / nome do arquivo. (`:668-676`) 🟢
- **`Stepper`:** só volta a passos anteriores (componente compartilhado, `stepper.tsx:31`). 🟢
- **Falha de auditoria ou ticket não achado:** o ticket existe, mas sem `REQUISITION_CREATED`; o usuário vê sucesso e o toast sai com descrição vazia. 🟢
- **`resetForm`:** zera tudo, **inclusive** `editMode`, `editReqId` e `editEdition` e o arquivo e o caminho da norma. É a única das seis rotas M1–M6 em que isso acontece. (`:312-333`) 🟢

## Dependências

- **Supabase** (`supabaseBrowser`): `requisitions`, `audit_logs` e Storage (bucket `travel-docs`). 🟢
- **`requisitions/api.ts::updateRequisition`** (service-role): edição. Em M6 só atualiza dados e `edition`; não há itens a sincronizar. 🟢
- **`pdf`**: bloco **dedicado** de M6 em `template.ts:413-427` (categorias cruas, especificações, quantidade, dias, início, término, local). Não há teste de M6 em `template.test.ts`. Unit `pdf`. 🟡 Li só o trecho citado.
- **`movimentacoes`**: bloco M6 em `movimentacoes.tsx:786-836`, com ART, indução e link da norma (`StorageFileLink`). Unit `movimentacoes`. 🟡 Li só o trecho citado.
- **`vpclick`** e **`whatsapp-sla-links-rapidos`**: `V1` e `LIDER_CIENCIA`. 🟢
- **`autenticacao-e-papeis`**: `useAuth`. 🟢
- **UI:** `Stepper`, `TicketsTable`, `Calendar`, `Popover`, `Input`, `Textarea`, `Dialog`, `date-fns` (`ptBR`), ícones `lucide-react` (`Key`, `Cog`, `CalendarIcon`, `ClipboardList`, `AlertTriangle`, `Eye`). Os controles de ART usam `<input type="radio">`/`checkbox` nativos. 🟢
- **Sem dependência** de `m5-freight-summary` ou de resumo próprio em Cotação, Aprovação e Compra (RN-36). 🟡

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Várias categorias por requisição, com campo legado `category` mantido | `rental.tsx:122`, `:417-418` | 🟢 |
| ART derivada das categorias por uma constante, "ajustável conforme a política interna" | `:58-66`, `:133` | 🟢 |
| Seção de ART marcada como "opcional" na tela e com padrão `EMITIR` | `:128`, `:678` | 🟢 |
| Locação longa: limiar de 30 dias, justificativa de 50 caracteres | `:89`, `:381-386` | 🟢 |
| Dias por diferença de datas de calendário (mesmo dia = 0) | `:147-150` | 🟢 |
| `description` = justificativa | `:459`, `:438` | 🟢 |
| Urgência escolhida pelo usuário, sem regra nem escalonamento | `:74`, `:373`, `:495-513` | 🟢 |
| Duplicar **não** herda datas nem norma (comentário no código explica) | `:253-260` | 🟢 |
| `resetForm` zera também o modo de edição | `:329-331` | 🟢 |
| Rascunho apagado ao carregar edição ou duplicação | `:264` | 🟢 |
| Criação no browser, sob RLS, com auditoria feita pela rota | `:456-493` | 🟢 (ADR-002) |
| `INSERT` e `SELECT` do ticket separados por causa da policy | `:473` (comentário) | 🟢 |
| Rascunho em `sessionStorage` (`vpreq_m6`) | `:88`, `:182-208`, `:270-310` | 🟢 |
| Passo de Revisão como último passo, sem regra própria | `:81-86`, `:914-981` | 🟢 |

## Estado Interno

- **React state:** controle (`step`, `stepAttempted`, `isSubmitting`, `dialogOpen`, `tickets`); edição (`editMode`, `editReqId`, `editEdition`, `editClientNormPath`, `duplicateFrom`); passo 1 (`categories`, `specs`, `quantity` iniciada em `"1"`, `isForConstruction`, `projectNumber`, `artStatus` iniciado em `"EMITIR"`, `needsSecurityInduction`, `clientNormFile`); passo 2 (`startDate`, `endDate`, popovers, `deliveryLocation`); passo 3 (`urgencyLevel`, `justification`). 🟢 (`:109-145`)
- **Derivado (`useMemo`):** `needsArt`, `rentalDays`, `isLongRental` (cálculo direto), `categoryLabel`. 🟢 (`:133-160`)
- **`sessionStorage` `vpreq_m6`:** espelho dos campos (exceto o arquivo e o caminho antigo); limpo por `resetForm` e ao carregar edição/duplicação. 🟢
- Sem `ObjectURL` e sem lista dinâmica, ao contrário de M1, M2 e M5. 🟢

## Observabilidade

- `console.warn("[client norm upload]")`, `console.warn("[audit_logs]", ...)` e `.catch(console.warn)` nas notificações. 🟢
- Rastro: `REQUISITION_CREATED` gravado **pelo cliente** (`details { module: 'M6', urgency }`). Não leva categorias, datas, `long_rental` nem `needs_art`. Depende de a RLS permitir `INSERT` de `audit_logs` ao usuário comum. 🟡
- Erros de usuário via `toast` (sonner). 🟢

## Riscos e Lacunas

- 🔴 **Autorização da edição:** `updateRequisition` sem token (igual a M1 a M5). A regra de 50 caracteres em locação longa e o término depois do início só valem na tela; a edição passa por servidor com service-role.
- 🔴 **Auditoria no cliente:** `REQUISITION_CREATED` gravado pelo browser (igual a M2 a M5).
- 🔴 **Norma do cliente sem garantias:** falha de upload silenciosa; sem limite de tamanho (só `accept=".pdf,.doc,.docx,image/*"`); `upsert: true`; arquivo órfão se a ART deixar de ser exigida ou se o `INSERT` falhar; sem remoção na edição; mesmo bucket dos documentos de viagem e das fotos de frete.
- 🟡 **ART por padrão:** `artStatus` nasce `EMITIR` e a seção diz "opcional". Quem não olha a seção grava "precisa emitir", que pode ser lido como uma resposta.
- 🟡 **Lista de ART fixa em código:** mudar a política exige novo deploy; tickets antigos guardam `needs_art` calculado com a lista da época.
- 🟡 **Indução de segurança só com ART:** quem pede equipamento sem ART numa obra com indução não tem onde registrar (RN-09 e RN-11).
- 🟡 **Revisão sem ART, indução, norma e aviso de locação longa:** o usuário confirma sem ver o que a seção de ART gravou. 🟢 `:915-981`
- 🟡 **`rentalDays = 0`** para período de um dia; o título sai "0 dia(s)" e `long_rental` nunca marca. O calendário permite início = término.
- 🟡 **`quantity` com `parseInt`:** aceita "1e2" do campo numérico como 1; "1,5" como 1; não há máximo. (`:420`, `:693-697`)
- 🟡 **Locação longa decidida no passo 2, exigida no 3:** voltar e encurtar o período tira a exigência de 50 caracteres sem aviso; a justificativa longa já escrita permanece. (`:381`)
- 🟡 **Datas:** o término é revalidado no `validateStep` do passo 2, mas não no envio; um rascunho restaurado pode trazer datas passadas (a edição restaura as gravadas, que podem estar no passado; a duplicação não copia datas).
- 🟡 **Efeito de edição depende de `session`** (`:268`): com `?edit=` na URL, uma renovação de sessão pode refazer a carga e reabrir o diálogo, descartando o que foi digitado. Não reproduzido.
- 🟡 **`description` = justificativa:** a coluna não recebe texto próprio do equipamento; relatórios que usem `description` mostram a justificativa. As especificações ficam só em `module_data.specs`.
- 🟡 **Ticket por "última M6 do solicitante"** (`:474-481`): mesma corrida de M1 a M5. Se não achar, a auditoria é pulada e as notificações saem com `requisitionId` e `ticketNumber` vazios.
- 🟡 **Rótulos fora da rota:** `template.ts` e `movimentacoes.tsx` mostram `categories` cruas (`GUINDASTE + ANDAIME`) e `ART_STATUS_LABELS` próprio; mudanças no enum não se propagam.
- 🟡 **Cancelar mantém rascunho** em `sessionStorage` (igual a M2 a M5).
- 🟡 **Sem `maxLength`** em especificações, número da obra e local de entrega.
- 🔴 Sem teste de rota para M6 (`modules.test.tsx:67` só checa o formato do número) nem teste do bloco M6 do PDF.
