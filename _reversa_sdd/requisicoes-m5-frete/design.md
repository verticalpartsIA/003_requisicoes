# requisicoes-m5-frete, Design Técnico

> Spec `design.md` da unit **M5 — Frete**: o COMO.
> Fontes: `src/routes/freight.tsx` (1781 linhas, lido por inteiro), `src/lib/m5-freight-summary.ts` (lido por inteiro), `src/lib/number.ts` (lido), `src/features/requisitions/{client,api}.ts`, bloco M5 de `src/features/pdf/template.ts` (trechos).
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Interface

### Rota

| Item | Valor |
|------|-------|
| Arquivo | `src/routes/freight.tsx`, rota `/freight` 🟢 |
| `validateSearch` | `edit` e `duplicate` (strings, número do ticket) 🟢 (`:158-162`) |
| Título da página | "M5 Frete — VPRequisições" 🟢 (`:165`) |
| Wizard | `STEPS`: Rota, Carga, Serviços, Prazo (4 passos, **sem Revisão**) 🟢 (`:142-147`) |
| Sessão | `useAuth()` → `session`, `profile`, `user` 🟢 |
| Diálogo | `max-w-2xl`; `onOpenChange` só aceita abrir, X escondido. Fecha por "Cancelar" (passo 0) ou conclusão. 🟢 (`:945-951`) |
| Constantes | `INSURANCE_RATE = 0.005`, `MIN_LEAD_DAYS = 7`, `DIALOG_KEY = "vpreq_m5"` 🟢 (`:149-156`) |

### Enums

| Enum | Valores | Linha |
|------|---------|-------|
| `VEHICLE_TYPES` | `TRUCK`, `VAN`, `FLATBED`, `CONTAINER`, `BAU`, `CARRETA`, `OTHER` | `:57-65` |
| `CARGO_TYPES` | `ELEVADOR`, `EQUIPAMENTO`, `MATERIAL_CONSTRUCAO`, `OUTRO` | `:67-72` |
| `MUNCK_SIZES` | `10_15`, `20_25`, `30_35`, `40_45`, `50`, `OUTRO` | `:74-81` |
| `EQUIPMENT_TYPES` | `paleteira`, `paleteira_eletrica`, `cinta_elevacao`, `ganchos`, `ajudante`, `outro` | `:83-98` |
| `URGENCY` | `LOW`, `MEDIUM`, `HIGH`, `URGENT` | `:135-140` |

🟢 Os rótulos de veículo, carga, Munck e equipamento estão **repetidos** em três lugares: a rota, `m5-freight-summary.ts:5-39` e `template.ts:270-300`. Nenhum é importado do outro. 🟡 Risco de divergência ao mudar um enum.

### Funções usadas pela rota

| Símbolo | Origem | Observação |
|---------|--------|------------|
| `supabaseBrowser.from("requisitions").insert` | browser, RLS | Criação direta 🟢 (`:847`) |
| `supabaseBrowser.from("audit_logs").insert` | browser, RLS | `REQUISITION_CREATED` 🟢 (`:875`) |
| `supabaseBrowser.storage.from("travel-docs").upload` | browser, RLS de storage | Fotos, `upsert: true` 🟢 (`:731`, `:742`) |
| `updateRequisitionClient` | `features/requisitions/client.ts` | Só na edição; vai ao servidor 🟢 (`:822`) |
| `notifyVpClickClient` | `features/vpclick/client` | `V1` 🟢 (`:887`) |
| `notifyWhatsappClient` | `features/whatsapp/client` | `LIDER_CIENCIA` 🟢 (`:895`) |
| `parseBRLNumber` | `lib/number.ts:15` | Texto → `number \| null`; `"1234.56"` lê como decimal, mas `"1234.567"` e `"1.234"` leem como milhar 🟢 |
| `parseLocalDate` | `lib/utils.ts` | `YYYY-MM-DD` → `Date` local 🟢 |
| `differenceInCalendarDays`, `startOfDay`, `format` | `date-fns` | Prazo e calendário 🟢 |
| `crypto.randomUUID` | navegador | Id de cada elevador no formulário 🟢 (`:124`, `:401`) |
| `friendlySupabaseError` | `lib/supabase-error` | Mensagem de erro ao usuário 🟢 |

Não há `requisition_items` nesta unit. 🟢

### Forma de `module_data` (M5) 🟢

```json
{
  "origin_address": "string",
  "destination_address": "string",
  "vehicle_type": "TRUCK|VAN|FLATBED|CONTAINER|BAU|CARRETA|OTHER",
  "is_construction_site": true,
  "project_number": "string|null",
  "client_name": "string|null",
  "site_supervisor": "string|null",
  "cargo_type": "ELEVADOR|EQUIPAMENTO|MATERIAL_CONSTRUCAO|OUTRO|null",
  "elevator_items": [{
    "model": "string|null", "capacity_kg": 0, "passengers": 0, "stops": 0,
    "boxes_qty": 0, "total_weight_kg": 0, "volume_m3": 0, "has_machine_room": false
  }],
  "receiver_name": "string",
  "receiver_phone": "string",
  "unloading_location": "string|null",
  "unloading_date": "YYYY-MM-DD|null",
  "service_time": "string|null",
  "allowed_schedule": "string|null",
  "access_restriction": "string|null",
  "needs_city_hall_authorization": false,
  "cargo_photo_path": "string|null",
  "cargo_photo_description": "string|null",
  "cargo_photos_paths": ["string"],
  "weight_kg": 0,
  "dimensions": "string",
  "cargo_height_m": 0,
  "cargo_length_m": 0,
  "fragile": false,
  "declared_value": 0,
  "insurance_cost": 0,
  "needs_transport": true,
  "vehicle_capacity_ton": 0,
  "vehicle_length_m": 0,
  "vehicle_other_spec": "string|null",
  "needs_munck": false,
  "service_location_address": "string|null",
  "munck_quantity": 0,
  "munck_size": "10_15|20_25|30_35|40_45|50|OUTRO|null",
  "munck_size_other": "string|null",
  "munck_boom_length_m": 0,
  "munck_usage_hours": 0,
  "additional_equipment": [{ "type": "paleteira", "label": "Paleteira", "quantity": 0, "spec": "string|null" }]
}
```

Notas de gravação (`:779-819`):

- `elevator_items`, `cargo_photos_paths` e `additional_equipment` valem `null` quando vazios. 🟢
- `dimensions` é gravado como `""`, e `receiver_name` e `receiver_phone` nunca são `null` (são obrigatórios). 🟢
- Números opcionais usam `parseFloat`/`parseInt` com guarda de vazio e saem `null` se vazios; **não** há tratamento de `NaN`, mas o `<input type="number">` já impede texto. 🟡
- `declared_value` passa por `parseBRLNumber` (ver RN do `requirements.md` e lacuna 3); os demais números por `parseFloat`. 🟢
- `unloading_date` usa `toISOString().slice(0,10)` sobre uma `Date` local à meia-noite: no Brasil (UTC−3) a data se mantém. 🟡

Colunas diretas de `requisitions` na criação: `module='M5'`, `title="Frete <origem> → <destino>"`, `description` (descrição da carga), `justification`, `urgency` (escolhida), `desired_date` (coleta), `requester_*`, `status='GESTOR'`. 🟢 (`:847-860`)

## Fluxo Principal (criação)

1. "Nova Requisição" → `resetForm()` e abre o diálogo. (`:927-936`)
2. **Passo 1, Rota.** Cliente/Projeto, encarregado, origem, destino, veículo, "É obra?" e, se sim, número da obra. `validateStep()` (`:619-644`). (`:965-1057`)
3. **Passo 2, Carga.** Descrição, tipo, lista de elevadores (só com tipo Elevador), recebedor, peso, altura, comprimento, dimensões, valor declarado com seguro estimado, fragilidade, local de descarga, foto do local e fotos da carga. (`:645-672`, `:1059-1404`)
4. **Passo 3, Serviços.** Interruptor de Transporte (com capacidade, comprimento e especificação do veículo `OTHER`), interruptor de Munck (local, quantidade, horas, tamanho, lança) e as 6 caixas de equipamento adicional. (`:673-686`, `:1406-1584`)
5. **Passo 4, Prazo.** Data de coleta, data de descarga com aviso de 7 dias, horários, restrição de acesso, Prefeitura, urgência e justificativa. Botão "Enviar Requisição". (`:687-704`, `:1586-1751`)
6. `handleSubmit` (`:715`):
   1. `validateStep()` do passo atual (o 4, o último). **Os passos 1 a 3 não são revalidados**; vale a navegação que passou por `handleNext` e o fato de o `Stepper` só voltar. 🟢
   2. Aviso `toast.warning` se `differenceInCalendarDays(descarga, hoje) < 7`; segue mesmo assim. (`:720-724`)
   3. Sobe a foto do local para `m5/<user-id>/<timestamp>.<ext>`; erro vira `console.warn` e o caminho antigo (da edição) é mantido. (`:727-736`)
   4. Sobe as fotos da carga em paralelo para `m5/<user-id>/<timestamp>_<i>.<ext>`; as que falham viram `null` e são descartadas; soma com os caminhos da edição. (`:738-755`)
   5. Monta `additionalEquipment`, `elevatorItemsPayload` e `moduleData`. (`:757-819`)
   6. Se `editMode && editReqId`: `updateRequisitionClient` com `desiredDate` = coleta, toast com o ordinal, `resetForm`, zera o estado de edição, navega a `/logs`. (`:821-845`)
   7. Senão: `INSERT` em `requisitions`. (`:847-862`)
   8. `SELECT` da última M5 do solicitante, "para não acionar policy de SELECT durante INSERT". (`:864-872`)
   9. Se achou: `INSERT` de `audit_logs` `REQUISITION_CREATED`. Falha vira `console.warn`. (`:874-884`)
   10. Toast de sucesso, notificações `V1` e `LIDER_CIENCIA` (`.catch(console.warn)`). (`:886-904`)
   11. Fecha, `resetForm`, `loadTickets()`. (`:905-907`)
7. Exceção → `toast.error(friendlySupabaseError(err))`; `finally` libera `isSubmitting`. (`:908-912`)

```mermaid
flowchart TD
  A[Nova Requisição] --> B[Passo 1 Rota]
  B -->|validateStep| C[Passo 2 Carga]
  C -->|tipo Elevador| C1[Lista de elevadores]
  C1 --> C
  C -->|validateStep| D[Passo 3 Serviços]
  D -->|Transporte e/ou Munck| E[Passo 4 Prazo]
  E --> F[handleSubmit]
  F --> G{descarga < 7 dias?}
  G -->|sim| G1[toast.warning, segue]
  G -->|não| H
  G1 --> H[Upload fotos travel-docs]
  H --> I[INSERT requisitions GESTOR, desired_date = coleta]
  I --> J[SELECT última M5 do solicitante]
  J --> K[INSERT audit_logs REQUISITION_CREATED]
  K --> L[Notificações V1 + LIDER_CIENCIA]
```

### Derivações

```text
insuranceCost   = (parseBRLNumber(declaredValue) ?? 0) > 0 ? valor * 0.005 : 0     // :266-269
insurance_cost  = insuranceCost || null                                           // :806
computedTitle   = `Frete ${origem} → ${destino}`                                   // :849
alerta de prazo = differenceInCalendarDays(descarga, hoje) < 7                     // :720, :1659
coleta minima   = hoje (início do dia)                                              // :1614
descarga minima = início do dia da coleta (ou de hoje, sem coleta)                  // :1651
```
🟢

## Fluxos Alternativos

- **Editar (`?edit=<ticket>`):** carrega por `ticket_number` (`id,description,justification,urgency,desired_date,module_data,edition`); define `editMode`, `editReqId`, `editEdition`; guarda os caminhos das fotos (`editCargoPhotoPath`, `editCargoPicPaths`); reidrata **todos** os campos, a lista de elevadores (com novo `id` por item) e o equipamento adicional; restaura as datas; volta ao passo 0 e abre o diálogo. (`:353-464`) 🟢
- **Duplicar (`?duplicate=<ticket>`):** idem, mas **sem** caminhos de fotos e **sem** datas; `toast.info` com o ticket de origem; título "... copiada de <ticket>". (`:368-385`, `:455-460`) 🟢
- **Ticket não encontrado:** `toast.error("Requisição não encontrada.")`, o diálogo não abre. (`:363-366`) 🟢
- **Rascunho:** restaura passo e campos quando `s.open` é verdadeiro, com checagem de tipo por campo; **não** guarda arquivos nem os caminhos de fotos; as datas voltam via `new Date(iso)`. Gravação a cada mudança com o diálogo aberto. (`:291-347`, `:466-562`) 🟢
- **Interruptores:** desligar Transporte ou Munck esconde os campos, mas **não** os limpa (ver RN-22). Trocar o tipo de carga para fora de `ELEVADOR` esconde a lista, mas **não** a limpa (RN-11). 🟢
- **Fotos:** remover foto da carga só vale para as novas (`removeCargoPic`); as antigas, na edição, aparecem como ícone verde sem botão de remover. A foto do local pode ser trocada, mas não removida. (`:249-255`, `:1392-1399`) 🟢
- **Elevadores:** `addElevatorItem` insere um item vazio; `removeElevatorItem` não pede confirmação; sem limite de quantidade. (`:257-261`, `:1099-1115`) 🟢
- **`Stepper`:** só volta a passos anteriores (componente compartilhado, `stepper.tsx:31`). 🟢
- **Falha de auditoria ou ticket não achado:** o ticket existe, mas sem `REQUISITION_CREATED`; o usuário vê sucesso e o toast sai com descrição vazia. 🟢
- **`resetForm`:** libera as `ObjectURL` das fotos (`URL.revokeObjectURL`) e zera tudo, **menos** `editMode`, `editReqId` e `editEdition`. (`:564-616`) 🟢

## Dependências

- **Supabase** (`supabaseBrowser`): `requisitions`, `audit_logs` e Storage (bucket `travel-docs`). 🟢
- **`requisitions/api.ts::updateRequisition`** (service-role): edição. Em M5 só atualiza dados e `edition`; não há itens a sincronizar. 🟢
- **`lib/m5-freight-summary.ts::getM5SummaryItems`**: usado em `quoting.tsx:979`, `approval.tsx:1337` e `purchasing.tsx:499`. Lê `module_data` e devolve pares rótulo/valor (ver RN-37). Unit `cotacao`, `aprovacao` e `compra`. 🟢
- **`pdf`**: bloco **dedicado** de M5 em `template.ts:269-410` (e nova leitura em `:668-760`), com teste em `features/pdf/__tests__/template.test.ts:100`. Unit `pdf`. 🟡 Li só os trechos citados.
- **`vpclick`** e **`whatsapp-sla-links-rapidos`**: `V1` e `LIDER_CIENCIA`. 🟢
- **`autenticacao-e-papeis`**: `useAuth`. 🟢
- **UI:** `Stepper`, `TicketsTable`, `Switch`, `Checkbox`, `Calendar`, `Popover`, `Select`, `Input`, `Textarea`, `Dialog`, `date-fns` (`ptBR`), ícones `lucide-react`. 🟢

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Urgência escolhida pelo usuário, sem regra nem escalonamento | `freight.tsx:135`, `:696`, `:887-904` | 🟢 |
| Prazo de 7 dias como **recomendação** (aviso, não bloqueio) | `:150`, `:720-724` | 🟢 |
| Data de coleta vira `desired_date`; data de descarga fica em `module_data` | `:792`, `:853` | 🟢 |
| `module_data` grande e achatado, sem subobjetos (exceto listas) | `:779-819` | 🟢 |
| Seguro como estimativa fixa de 0,5% gravada no ticket | `:149`, `:266-269`, `:806` | 🟢 |
| Elevadores como lista com `id` de formulário descartado ao gravar | `:111-133`, `:768-777` | 🟢 |
| Fotos sobem **antes** do ticket; falha não bloqueia | `:727-755` | 🟢 |
| Duplicar **não** herda datas nem fotos (comentário no código explica) | `:378-385`, `:455-460` | 🟢 |
| Resumo próprio para a Cotação, Aprovação e Compra (comentário: "só aparecia no PDF final") | `m5-freight-summary.ts:1-5` | 🟢 |
| Criação no browser, sob RLS, com auditoria feita pela rota | `freight.tsx:847-884` | 🟢 (ADR-002) |
| `INSERT` e `SELECT` do ticket separados por causa da policy | `:864` (comentário) | 🟢 |
| Rascunho em `sessionStorage` (`vpreq_m5`) | `:156`, `:291-347`, `:466-562` | 🟢 |
| Sem passo de Revisão (4 passos) | `:142-147` | 🟢 |

## Estado Interno

- **React state (cerca de 55 `useState`):** controle (`step`, `stepAttempted`, `isSubmitting`, `dialogOpen`, `tickets`); edição (`editMode`, `editReqId`, `editEdition`, `editCargoPhotoPath`, `editCargoPicPaths`, `duplicateFrom`); passo 1 (7); passo 2 (`cargoDescription`, `cargoType`, `elevatorItems`, recebedor, fotos e arquivos, peso, dimensões, valor, fragilidade); passo 3 (transporte, Munck, `equipmentRows`); passo 4 (datas e popovers, horários, restrição, Prefeitura, urgência, justificativa). 🟢 (`:172-240`)
- **Derivado:** `insuranceCost` via `useMemo([declaredValue])`. 🟢 (`:266`)
- **`sessionStorage` `vpreq_m5`:** espelho dos campos (exceto arquivos, previews e caminhos de edição); limpo por `resetForm`. 🟢
- **`ObjectURL`:** criadas para fotos novas e liberadas em `removeCargoPic`, na troca da foto do local e em `resetForm`. 🟢
- **Elevadores:** cada item tem `id` (UUID) só para a chave React; o `id` não vai ao banco. 🟢

## Observabilidade

- `console.warn("[photo upload]")`, `console.warn("[cargo pic upload]")`, `console.warn("[audit_logs]", ...)` e `.catch(console.warn)` nas notificações. 🟢
- Rastro: `REQUISITION_CREATED` gravado **pelo cliente** (`details { module: 'M5', urgency }`). Não leva datas, Munck nem valor declarado. Depende de a RLS permitir `INSERT` de `audit_logs` ao usuário comum. 🟡
- Erros de usuário via `toast` (sonner). 🟢

## Riscos e Lacunas

- 🔴 **Edição que não se desliga ao cancelar:** `editMode`/`editReqId`/`editEdition` só voltam ao normal após edição bem-sucedida (`:839-842`); `resetForm` (`:564-616`) não os limpa. Cancelar uma edição e clicar "Nova Requisição" abre em modo de edição e o envio atualiza o ticket antigo. Mesmo padrão de M1 a M4. Não reproduzido. 🟡
- 🔴 **Autorização da edição:** `updateRequisition` sem token (igual a M1 a M4).
- 🔴 **Auditoria no cliente:** `REQUISITION_CREATED` gravado pelo browser (igual a M2 a M4).
- 🔴 **Fotos sem garantia:** falha de upload silenciosa; sem validação de tamanho (o aviso "máx. 5 MB" é só texto) nem de tipo além de `accept="image/*"`; `upsert: true`; arquivos órfãos se o `INSERT` falhar; sem remoção das fotos antigas na edição; mesmo bucket dos documentos de viagem.
- 🟡 **Passos 1 a 3 não revalidados no envio:** só o passo atual passa por `validateStep`. Como o `Stepper` só volta e avançar exige `handleNext` (que valida o passo de partida), o caminho normal não deixa dado incompleto chegar ao passo 4. As exceções prováveis são o **rascunho** restaurado com `s.step` salvo e o **modo de edição/duplicação**, que reabrem no passo 0 com dados já gravados. Não reproduzido.
- 🟡 **Datas:** coleta e descarga não são revalidadas no envio; mudar a coleta para depois da descarga passa; um rascunho ou ticket antigo pode trazer datas passadas (a edição restaura datas, a duplicação não).
- 🟡 **`parseBRLNumber` com `<input type="number">`:** `"1234.567"` e `"1.234"` são lidos como milhar. O campo permite `step="0.01"`, mas o navegador deixa digitar mais casas. Resultado possível: valor declarado e seguro multiplicados por 1000. Não reproduzido.
- 🟡 **Seguro fixo:** `INSURANCE_RATE` é constante no código; se a política mudar, é preciso novo deploy e os tickets antigos mantêm o valor gravado.
- 🟡 **Campos que sobram:** lista de elevadores, capacidade e comprimento do veículo, `service_location_address`, `munck_boom_length_m` e `munck_usage_hours` são gravados mesmo com o interruptor ou o tipo desfeito (RN-11 e RN-22). O resumo da Cotação só mostra Munck e transporte se o interruptor estiver ligado (`m5-freight-summary.ts:97`, `:106`), mas o **PDF** e qualquer relatório que leia o JSON veem o valor antigo.
- 🟡 **Ticket por "última M5 do solicitante"** (`:865-872`): mesma corrida de M1 a M4. Se não achar, a auditoria é pulada e as notificações saem com `requisitionId` e `ticketNumber` vazios.
- 🟡 **Rótulos em três lugares** (rota, resumo e PDF): divergência possível ao acrescentar um tipo de veículo, de Munck ou de equipamento. O resumo, por exemplo, não tem a chave `OUTRO` na tabela de Munck e recorre a `munck_size_other`.
- 🟡 **Resumo parcial para quem cota:** não inclui valor declarado, seguro, fragilidade, datas, horários, restrições, Prefeitura, recebedor nem fotos (RN-37).
- 🟡 **Telefone do recebedor** sem máscara nem formato.
- 🟡 **Cancelar mantém rascunho** em `sessionStorage` (igual a M2 a M4).
- 🟡 **Lista de elevadores ilimitada** e sem confirmação ao remover.
- 🟡 **Endereços sem `maxLength`**, e o título `"Frete <origem> → <destino>"` pode ficar longo.
- 🟡 **Título duplicado entre fretes iguais:** dois pedidos para a mesma rota têm o mesmo título; só o `ticket_number` os diferencia.
- 🔴 Sem teste de rota para M5, nem para `getM5SummaryItems`.
