# requisicoes-m2-viagens, Design Técnico

> Spec `design.md` da unit **M2 — Viagens**: o COMO.
> Fontes: `src/routes/trips.tsx`, `src/components/ui/stepper.tsx`, `src/lib/utils.ts`, `src/features/requisitions/{client,api}.ts`.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Interface

### Rota

| Item | Valor |
|------|-------|
| Arquivo | `src/routes/trips.tsx`, rota `/trips` 🟢 |
| `validateSearch` | `edit` e `duplicate` (strings, número do ticket) 🟢 (`:121`) |
| Título da página | "M2 Viagens — VPRequisições" 🟢 |
| Wizard | `STEPS`: Roteiro, Hospedagem, Objetivo, Revisão (`Stepper`) 🟢 |
| Sessão | `useAuth()` → `session`, `profile`, `user` 🟢 |

> A rota usa `edit`/`duplicate` na query; M1 usa `editTicketNumber`/`duplicateTicketNumber`. Os nomes dos parâmetros **diferem** entre os módulos. 🟢

### Funções usadas pela rota

| Símbolo | Origem | Observação |
|---------|--------|------------|
| `supabaseBrowser.from("requisitions").insert` | browser, RLS | Criação direta, sem função `*Client` dedicada 🟢 (`:608`) |
| `supabaseBrowser.from("requisition_items").insert` | browser, RLS | Itens `voo`/`hotel`/`carro` 🟢 (`:644`) |
| `supabaseBrowser.from("audit_logs").insert` | browser, RLS | `REQUISITION_CREATED` 🟢 (`:649`) |
| `supabaseBrowser.storage.from("travel-docs").upload` | browser | Foto de documento 🟢 (`:545`) |
| `updateRequisitionClient` | `features/requisitions/client.ts` | Só na edição; vai ao servidor 🟢 |
| `notifyVpClickClient` | `features/vpclick/client` | `V1`, `GESTOR_URGENT` 🟢 |
| `notifyWhatsappClient` | `features/whatsapp/client` | `LIDER_CIENCIA` 🟢 |
| `friendlySupabaseError` | `lib/supabase-error` | Mensagem de erro ao usuário 🟢 |
| `parseLocalDate` | `lib/utils.ts:18` | `YYYY-MM-DD` → `Date` local (evita deslocamento de fuso) 🟢 |

### Forma de `module_data` (M2) 🟢

```json
{
  "traveler_name": "string (nome do 1º viajante)",
  "travelers": [{ "id": "uuid", "full_name": "string", "doc_type": "CPF|RG|CNH",
                  "doc_number": "string", "doc_photo_path": "string|null" }],
  "origin_city": "string", "destination_city": "string",
  "departure_date": "YYYY-MM-DD", "return_date": "YYYY-MM-DD",
  "duration_days": 0,
  "transport_mode": "AVIAO|CARRO_EMPRESA|CARRO_PROPRIO|ONIBUS",
  "flight_class": "ECONOMICA|EXECUTIVA|null",
  "flight_time_preference": "QUALQUER|MANHA|TARDE|NOITE|null",
  "flight_baggage": ["EQUIPAMENTO|BAGAGEM_EXTRA"],
  "needs_hotel": false, "hotel_nights": null,
  "needs_local_car": false, "car_rental_days": null,
  "purposes": ["OBRA|CURSO|VISITA_CLIENTE|WORKSHOP|EVENTO_FEIRA"],
  "project_number": "string|null",
  "short_notice_justification": "string|null"
}
```

Colunas diretas de `requisitions` na criação: `module='M2'`, `title="Viagem <origem> → <destino>"`, `description=justification`, `justification`, `urgency` (calculada), `desired_date` (partida), `requester_*`, `status='GESTOR'`. 🟢 (`:608-621`)

> `traveler_name` repete o nome do 1º viajante, redundante com `travelers[0].full_name`; mantido por compatibilidade. 🟡
> `departure_date` e `return_date` são gravados como `toISOString().slice(0,10)` de um `Date` local à meia-noite; no fuso do Brasil (UTC−3) a data se mantém. Em fusos a leste de UTC, deslocaria um dia. 🟡 (`:567-568`)

## Fluxo Principal (criação)

1. "Nova Requisição" → `resetForm()` e abre o diálogo. (`:716-721`)
2. **Passo 1, Roteiro.** Viajantes (1..N), origem, destino, datas e transporte. Se `AVIAO`, aparecem classe, horário e bagagem. "Próximo" chama `validateStep()` (`:449-491`) e só avança se válido. (`:523-530`)
3. **Passo 2, Hospedagem.** Switches `needsHotel` e `needsLocalCar`, com noites e dias. (`:492-501`)
4. **Passo 3, Objetivo.** Objetivos, número do projeto (se `OBRA`), justificativa e, se antecedência `< 5` dias, justificativa de urgência. (`:502-519`)
5. **Passo 4, Revisão.** Somente leitura: tabela de viajantes, rota, datas, hospedagem, objetivos, justificativas. Botão "Enviar Requisição". (`:1238-1347`)
6. `handleSubmit` (`:532`):
   1. `validateStep()` do passo **atual** (na Revisão, nada a validar).
   2. Upload da foto de cada viajante com arquivo novo, em `travel-docs/<userId|anon>/<timestamp>_<i>.<ext>`. Erro **lança** e aborta. (`:539-559`)
   3. Calcula `urgency` (RN-02) e monta `moduleData`. (`:561-581`)
   4. Se `editMode`: `updateRequisitionClient`, toast com o ordinal, reset, navega a `/logs`. (`:583-606`)
   5. Senão: `INSERT` em `requisitions`. (`:608-623`)
   6. `SELECT` da última M2 do solicitante, para obter `id` e `ticket_number`. (`:625-632`)
   7. Se achou: `INSERT` de itens (`voo`, `hotel?`, `carro?`) e `INSERT` de `audit_logs` `REQUISITION_CREATED`. Falhas viram `console.warn`. (`:634-658`)
   8. Toast de sucesso, notificações `V1` e `LIDER_CIENCIA`, e `GESTOR_URGENT` se `URGENT`. (`:660-693`)
   9. Fecha, `resetForm`, `loadTickets()`. (`:694-696`)
7. Qualquer exceção cai no `catch`, que mostra `friendlySupabaseError`; `finally` libera `isSubmitting`. (`:697-701`)

```mermaid
flowchart TD
  A[Nova Requisição] --> B[Passo 1 Roteiro]
  B -->|validateStep| C[Passo 2 Hospedagem]
  C --> D[Passo 3 Objetivo]
  D -->|antecedência < 5 dias| D2[Justificativa de urgência 50+]
  D --> E[Passo 4 Revisão]
  D2 --> E
  E --> F[handleSubmit]
  F --> G[Upload fotos: erro aborta]
  G --> H[INSERT requisitions GESTOR]
  H --> I[SELECT última M2 do solicitante]
  I --> J[INSERT requisition_items voo/hotel/carro]
  J --> K[INSERT audit_logs REQUISITION_CREATED]
  K --> L[Notificações V1 + LIDER_CIENCIA]
  L -->|URGENT| M[GESTOR_URGENT]
```

### Cálculos

```text
durationDays = differenceInCalendarDays(returnDate, departureDate)    // 0 se faltar data
isAdvancedNotice = !departureDate || differenceInCalendarDays(departureDate, hoje) >= 5
urgency = !isAdvancedNotice ? "URGENT" : (durationDays > 7 ? "HIGH" : "MEDIUM")
```
🟢 (`:178-186`, `:561`)

## Fluxos Alternativos

- **Editar (`?edit=<ticket>`):** carrega a requisição por `ticket_number`, define `editMode`, `editReqId`, `editEdition`; reidrata todos os campos, inclusive viajantes e `travelerExistingPaths` (mapa viajante → caminho da foto); volta ao passo 0 e abre o diálogo. (`:282-355`) 🟢
- **Duplicar (`?duplicate=<ticket>`):** idem, mas sem `editMode` e **sem datas**; mostra `toast.info` "Dados copiados de ...". Reaproveita os caminhos de foto. (`:297-314`) 🟢
- **Ticket não encontrado:** `toast.error("Requisição não encontrada.")` e o diálogo não abre. (`:292-295`) 🟢
- **Foto reaproveitada:** se o viajante não tem arquivo novo mas tem caminho em `travelerExistingPaths`, a validação passa e o caminho é reusado. (`:462`, `:541`) 🟢
- **Rascunho:** restaura o `step` salvo e os campos; **fotos não voltam**. Um rascunho legado com `travelerName` (string) vira 1 viajante. (`:236-276`) 🟢
- **Fechar o diálogo:** `onOpenChange` só aceita abrir; o botão X é escondido. Fecha apenas por "Cancelar" (no passo 0) ou por conclusão do envio. (`:734-740`, `:1352`) 🟢 🟡 O "Cancelar" não chama `resetForm`, então o rascunho em `sessionStorage` sobrevive ao cancelamento.
- **`Stepper`:** só permite voltar a um passo anterior (`i < currentStep`); não é possível pular para a frente. (`stepper.tsx:31`) 🟢
- **Erro de upload:** aborta antes do `INSERT`, então nada é criado. 🟢
- **Falha em itens ou auditoria:** ticket já criado fica sem itens e/ou sem evento de criação, e o usuário vê sucesso. 🟢

## Dependências

- **Supabase** (`supabaseBrowser`): `requisitions`, `requisition_items`, `audit_logs`, bucket `travel-docs`. 🟢
- **`requisitions/api.ts::updateRequisition`** (service-role): edição. Para M2 só atualiza dados e `edition`; não mexe em itens. 🟢
- **`quotations/client.ts`** (`saveItemQuotes`, ação `M2_QUOTE_COMPLETED`): cota `voo`/`hotel`/`carro` de M2, 1 fornecedor por item. Unit `cotacao`. 🟢 (segundo `code-analysis.md`)
- **`approvals`** (RPC `decide_approval_items`): aprovação por item de M2. Unit `aprovacao`. 🟢
- **`vpclick`** e **`whatsapp-sla-links-rapidos`**: `V1`, `GESTOR_URGENT`, `LIDER_CIENCIA`. 🟢
- **`pdf`**: bloco dedicado a M2 em `template.ts`. Unit `pdf`. 🟢
- **`autenticacao-e-papeis`**: `useAuth`. 🟢
- **UI:** `Stepper`, `TicketsTable`, `Calendar`, `Popover`, `Select`, `Dialog`, `excelTable`, `date-fns` (`differenceInCalendarDays`, `format`, `ptBR`). 🟢

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Urgência derivada da antecedência e da duração, não digitada | `trips.tsx:561` | 🟢 |
| Pouca antecedência escalona direto ao aprovador (`GESTOR_URGENT`) | `trips.tsx:679-682` (comentário: "motivo recorrente de atraso") | 🟢 |
| Criação de M2 no browser, sob RLS, com itens e auditoria feitos pela própria rota | `trips.tsx:608-658` | 🟢 (ADR-002) |
| Itens `voo`/`hotel`/`carro` criados na submissão para viabilizar a cotação por item | `trips.tsx:635-643` | 🟢 |
| Foto do documento obrigatória e upload bloqueante, ao contrário de M1 | `trips.tsx:462`, `:548` | 🟢 |
| Duplicar não copia datas | `trips.tsx:309-311` | 🟢 |
| Datas armazenadas como string `YYYY-MM-DD` e lidas por `parseLocalDate` | `trips.tsx:312`, `utils.ts:18` | 🟢 |
| Redundância `traveler_name` + `travelers[]` | `trips.tsx:563-564` | 🟡 |
| `Stepper` só navega para trás | `stepper.tsx:31` | 🟢 |
| Rascunho em `sessionStorage` (`vpreq_m2`), sem fotos | `trips.tsx:134`, `:357-411` | 🟢 |

## Estado Interno

- **React state** do wizard: `step`, `stepAttempted`, `travelers[]`, `originCity`, `destinationCity`, `departureDate`, `returnDate`, `transportMode`, `flightClass`, `flightTimePreference`, `flightBaggage`, `needsHotel`, `hotelNights`, `needsLocalCar`, `carRentalDays`, `purposes`, `projectNumber`, `justification`, `shortNoticeJustification`, `editMode`, `editReqId`, `editEdition`, `duplicateFrom`, `travelerExistingPaths`, `isSubmitting`, `tickets`. 🟢
- **Derivados** (`useMemo`): `durationDays`, `isAdvancedNotice`. 🟢
- **`sessionStorage` `vpreq_m2`:** espelho dos campos, sem `docPhotoFile`/`docPhotoPreview`. Limpo por `resetForm`. 🟢
- **Efeito colateral:** `URL.createObjectURL` para o preview; `revokeObjectURL` ao trocar/remover foto e no `resetForm`. 🟢

## Observabilidade

- `console.warn("[requisition_items]", ...)` e `console.warn("[audit_logs]", ...)` em falhas silenciosas; `.catch(console.warn)` nas notificações. 🟢
- Rastro de auditoria: `REQUISITION_CREATED` gravado **pelo cliente** (`actor_name` = nome do usuário; `details { module, urgency }`). Como é escrito sob RLS pelo browser, depende de a política permitir `INSERT` em `audit_logs` ao usuário comum. 🟡
- Erros de usuário via `toast` (sonner). 🟢

## Riscos e Lacunas

- 🔴 **Foto do documento e rascunho:** `validateStep` do passo 4 não checa nada e o rascunho não restaura as fotos; recarregar na Revisão pode permitir enviar viajante sem `doc_photo_path`. Não reproduzido (ver `requirements.md`, RN-06a).
- 🔴 **LGPD:** documentos pessoais em JSONB e em bucket com política não verificada. O bucket `travel-docs` também guarda fotos de M1 (`m1/...`).
- 🔴 **Edição que não se desliga ao cancelar:** `editMode`/`editReqId` só voltam a `false` após edição bem-sucedida (`trips.tsx:601`); `resetForm` (`:413-437`) não os limpa. Cancelar uma edição e clicar "Nova Requisição" abre o diálogo em modo de edição e o envio atualiza o ticket antigo. Mesmo padrão de M1 e M3. Não reproduzido. 🟡
- 🔴 **Autorização da edição:** `updateRequisition` sem token (igual ao M1).
- 🔴 **Auditoria no cliente:** `REQUISITION_CREATED` é gravado pelo browser; um cliente adulterado poderia omiti-lo ou forjá-lo. Em M1 o evento nem é gravado. Existe `REQUISITION_CREATED` em `logs/api.ts:202` e `requisitions/api.ts:259` (servidor) — não identifiquei quem os chama. 🟡
- 🟡 **Ticket recém-criado por "última M2 do solicitante"** (`:625-632`): mesma corrida do M1. Se o `SELECT` não achar nada, **os itens e a auditoria não são criados**, e o toast mostra ticket vazio. Para M2 isso é pior que em M1, porque sem itens a cotação por item não tem o que cotar.
- 🟡 **Sem transação:** `requisitions`, `requisition_items` e `audit_logs` em 3 chamadas. Falha parcial deixa o ticket sem itens.
- 🟡 **Edição não ajusta itens:** trocar `needs_hotel`/`needs_local_car` depois da criação não cria nem remove `hotel`/`carro`.
- 🟡 **Fuso e relógio do cliente:** `isAdvancedNotice` usa `new Date()` do navegador; um relógio errado muda a urgência e a obrigatoriedade da justificativa. A urgência é decidida no cliente e **não é revalidada no servidor** (a edição aceita qualquer `urgency` enviada).
- 🟡 **Cancelar mantém rascunho:** o botão "Cancelar" fecha o diálogo sem limpar `sessionStorage`; "Nova Requisição" chama `resetForm` e descarta, mas recarregar a página reabre o rascunho antigo (`:236-243`).
- 🟡 **`hotel_nights` órfão** com `needs_hotel` desligado (RN-13).
- 🟡 **Limite de 5 MB** só no texto.
- 🔴 Sem teste de rota para M2.
