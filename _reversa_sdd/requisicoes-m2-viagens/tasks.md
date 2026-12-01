# requisicoes-m2-viagens, Tarefas de Implementação

> Sequência executável para reimplementar a unit M2 a partir do legado.
> Referências: `requirements.md` (RN/RF) e `design.md` desta pasta.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Pré-requisitos

- [ ] Tabelas `requisitions`, `requisition_items`, `audit_logs` e trigger `generate_ticket_number` (ver `_reversa_sdd/erd-complete.md`)
- [ ] `requisition_items.item_type` aceita `voo`, `hotel` e `carro`; RLS permite `INSERT` ao solicitante nas três tabelas
- [ ] Bucket `travel-docs` com política de upload para usuário autenticado e leitura restrita (ver Lacunas)
- [ ] Componentes de UI: `Stepper`, `TicketsTable`, `Calendar`, `Popover`, `Select`, `Dialog`, `excelTable`
- [ ] Clients de notificação (`vpclick`, `whatsapp`) e `updateRequisitionClient` (unit `requisicoes-m1-produtos`, T-13)
- [ ] `date-fns` com locale `ptBR`; `parseLocalDate` em `lib/utils.ts`
- [ ] Sessão e perfil via `useAuth`

## Tarefas

- [ ] T-01, Criar a rota `/trips` com `validateSearch` aceitando `edit` e `duplicate`
  - Origem no legado: `src/routes/trips.tsx:120-132`
  - Critério de pronto: rota carrega e lê os dois parâmetros; título "M2 Viagens — VPRequisições"
  - Confiança: 🟢

- [ ] T-02, Definir tipos e constantes: `Traveler`, `makeTraveler`, `isFullName`, `TRANSPORT_MODES`, `PURPOSES`, `FLIGHT_CLASSES`, `FLIGHT_TIME_PREFERENCES`, `FLIGHT_BAGGAGE_OPTIONS`, `STEPS`
  - Origem no legado: `trips.tsx:57-118`
  - Critério de pronto: valores idênticos aos de `design.md` (enums de `module_data`)
  - Confiança: 🟢

- [ ] T-03, Implementar os cálculos `durationDays` e `isAdvancedNotice` (limite de 5 dias) e a regra de urgência (`URGENT` / `HIGH` se duração > 7 / `MEDIUM`)
  - Origem no legado: `trips.tsx:178-186`, `:561`
  - Critério de pronto: partida em 3 dias → `URGENT`; em 10 dias com 8 dias de duração → `HIGH`; com 7 → `MEDIUM`; sem partida → antecedência adequada
  - Confiança: 🟢

- [ ] T-04, Passo 1 (Roteiro): lista de viajantes (adicionar, remover, tipo de documento CPF/RG/CNH, número, foto com preview), origem, destino, datas, transporte e campos de voo condicionais a `AVIAO`
  - Origem no legado: `trips.tsx:206-214`, `:758-1030`
  - Critério de pronto: RN-06 a RN-11; `revokeObjectURL` ao trocar ou remover foto
  - Confiança: 🟢 (lógica) / 🟡 (render lido por amostragem)

- [ ] T-05, Passo 2 (Hospedagem): switches de hotel e carro com noites e dias inteiros positivos
  - Origem no legado: `trips.tsx:492-501`, render em `:1111-`
  - Critério de pronto: RN-12; `hotel_nights` não fica órfão quando `needs_hotel` está desligado (melhoria sobre RN-13)
  - Confiança: 🟢 / 🟡 (melhoria)

- [ ] T-06, Passo 3 (Objetivo): objetivos múltiplos, número do projeto se `OBRA`, justificativa (20 a 500), justificativa de urgência (50 a 500) quando `!isAdvancedNotice`
  - Origem no legado: `trips.tsx:502-519`, `:1195-1237`
  - Critério de pronto: RN-05, RN-14, RN-15 e RN-16, com as mesmas mensagens de erro
  - Confiança: 🟢

- [ ] T-07, Passo 4 (Revisão) somente leitura: viajantes, rota, datas, hospedagem, objetivos, justificativas
  - Origem no legado: `trips.tsx:1238-1347`
  - Critério de pronto: reflete o estado; mostra a justificativa de urgência só quando aplicável
  - Confiança: 🟢

- [ ] T-08, `validateStep` por passo (0, 1, 2) e `handleNext` com `stepAttempted` para destacar campos
  - Origem no legado: `trips.tsx:449-530`
  - Critério de pronto: mensagens idênticas; `stepAttempted` zera a cada troca de passo
  - Confiança: 🟢

- [ ] T-09, **Revalidar todos os passos antes do envio** (correção): em `handleSubmit`, validar os passos 0 a 2, não só o atual
  - Origem no legado: `trips.tsx:533` (valida só o passo atual; comportamento a corrigir)
  - Critério de pronto: recarregar na Revisão sem fotos não permite enviar viajante sem `doc_photo_path`
  - Confiança: 🟡 (correção proposta, fora do legado; falha original não reproduzida)

- [ ] T-10, `Stepper` com navegação só para trás
  - Origem no legado: `src/components/ui/stepper.tsx:31`
  - Critério de pronto: clicar em passo posterior não faz nada
  - Confiança: 🟢

- [ ] T-11, Upload das fotos em `travel-docs/<userId|anon>/<timestamp>_<i>.<ext>`; erro aborta o envio com "Foto do viajante N: ..."
  - Origem no legado: `trips.tsx:539-559`
  - Critério de pronto: upload falho não cria requisição; foto já existente é reaproveitada sem novo upload
  - Confiança: 🟢

- [ ] T-12, Montar `moduleData` (forma do `design.md`) e `urgency`; criar a requisição: `INSERT` em `requisitions` com `module='M2'`, `status='GESTOR'`, título `Viagem <origem> → <destino>`, `desired_date` = partida
  - Origem no legado: `trips.tsx:561-621`
  - Critério de pronto: campos de voo `null` quando não é `AVIAO`; `car_rental_days` `null` sem carro; `project_number` `null` sem `OBRA`
  - Confiança: 🟢

- [ ] T-13, Obter `id` e `ticket_number` do ticket criado de forma confiável (melhoria): `INSERT ... RETURNING`, em vez de "última M2 do solicitante"
  - Origem no legado: `trips.tsx:625-632` (comportamento a corrigir)
  - Critério de pronto: dois envios simultâneos não trocam o ticket; **sem ticket achado, não segue em silêncio**: mostra erro
  - Confiança: 🟡 (correção proposta)

- [ ] T-14, Criar `requisition_items`: `voo` (0), `hotel` (1) se `needs_hotel`, `carro` (2) se `needs_local_car`
  - Origem no legado: `trips.tsx:635-647`
  - Critério de pronto: RN-19; falha de inserção é, no mínimo, registrada
  - Confiança: 🟢

- [ ] T-15, Gravar `audit_logs` `REQUISITION_CREATED` (`new_status='GESTOR'`, `details {module:'M2', urgency}`); avaliar mover para o servidor
  - Origem no legado: `trips.tsx:649-657`
  - Critério de pronto: evento presente para todo ticket M2 criado
  - Confiança: 🟢 (original) / 🟡 (mover para o servidor)

- [ ] T-16, Avaliar transação única para ticket, itens e auditoria (RPC ou server function), no lugar de 3 chamadas
  - Origem no legado: `trips.tsx:608-658`
  - Critério de pronto: falha parcial não deixa ticket sem itens
  - Confiança: 🟡 (melhoria)

- [ ] T-17, Notificações: `V1` e `LIDER_CIENCIA`; `GESTOR_URGENT` se `URGENT`; todas com `.catch(console.warn)`
  - Origem no legado: `trips.tsx:660-693`
  - Critério de pronto: falha de notificação não desfaz a criação; `GESTOR_URGENT` só quando urgente
  - Confiança: 🟢

- [ ] T-18, Modo de edição: carregar por `ticket_number`, reidratar todos os campos e `travelerExistingPaths`, abrir no passo 0; envio via `updateRequisitionClient` com ordinal "N ª Edição" e navegação a `/logs`
  - Origem no legado: `trips.tsx:282-355`, `:583-606`
  - Critério de pronto: `edition` sobe em 1; título do diálogo "Editando <ticket> — <N+1>ª Edição"
  - Confiança: 🟢

- [ ] T-19, Decidir e implementar o ajuste de `requisition_items` na edição de M2 (criar ou remover `hotel`/`carro`)
  - Origem no legado: ausente (a sincronia em `updateRequisition` é só M1, `api.ts:62`)
  - Critério de pronto: definido pelo produto (ver Lacunas)
  - Confiança: 🔴

- [ ] T-20, Modo duplicar: copiar tudo menos as datas; manter caminhos de foto; `toast.info` com o ticket de origem
  - Origem no legado: `trips.tsx:297-314`, `:337-351`
  - Critério de pronto: datas em branco; viajantes e fotos reaproveitados
  - Confiança: 🟢

- [ ] T-21, Rascunho em `sessionStorage` (`vpreq_m2`) sem fotos; restaurar; compatibilidade com o formato legado `travelerName`; limpar em `resetForm` e, melhoria, também em "Cancelar"
  - Origem no legado: `trips.tsx:134`, `:236-276`, `:357-437`
  - Critério de pronto: recarregar restaura campos e passo; fotos não voltam
  - Confiança: 🟢 / 🟡 (melhoria no Cancelar)

- [ ] T-22, Diálogo que não fecha por clique fora nem por X (só "Cancelar" no passo 0 ou envio concluído)
  - Origem no legado: `trips.tsx:734-740`, `:1352`
  - Critério de pronto: `onOpenChange` só aceita abrir
  - Confiança: 🟢

- [ ] T-23, Listagem: últimas 20 requisições M2 (`TicketsTable`), ordenadas por criação, data em pt-BR
  - Origem no legado: `trips.tsx:216-234`
  - Critério de pronto: colunas ticket, título, solicitante, urgência, status, data
  - Confiança: 🟢

- [ ] T-24, Garantir o bloco dedicado de M2 no PDF para todos os campos de `module_data` (viajantes, roteiro, hospedagem, objetivos, justificativa de urgência)
  - Origem no legado: `src/features/pdf/template.ts` (bloco M2)
  - Critério de pronto: nenhum campo de M2 sai como `—` por falta de bloco (ver `CLAUDE.md` do repositório e relatório `2026-08-18-pdf-m2-viagem-dados-completos`)
  - Confiança: 🟡 (vive na unit `pdf`)

- [ ] T-25, Impor o limite de 5 MB na foto do documento (hoje só no texto)
  - Origem no legado: `trips.tsx:902` (texto), sem checagem
  - Critério de pronto: arquivo maior é recusado antes do upload, com mensagem
  - Confiança: 🟡 (melhoria; definir com o produto)

## Tarefas de Teste

> Não há teste de rota para M2 no legado. Todas as tarefas abaixo são novas.

- [ ] TT-01, Happy path: viagem com 10 dias de antecedência e 3 de duração → M2 `GESTOR`, urgência `MEDIUM`, item `voo`, `REQUISITION_CREATED`
  - Referência: `requirements.md`, "Viagem com antecedência adequada"
- [ ] TT-02, Duração acima de 7 dias → `HIGH`
- [ ] TT-03, Antecedência de 3 dias → `URGENT`, justificativa de urgência exigida, `GESTOR_URGENT` disparado
- [ ] TT-04, Limite exato: antecedência de 5 dias é adequada; 4 dias é urgente
- [ ] TT-05, Hotel e carro criam os itens `hotel` e `carro`
- [ ] TT-06, `OBRA` sem número do projeto não avança
- [ ] TT-07, Viajante sem foto não avança; com caminho já existente (edição) passa
- [ ] TT-08, Nome com uma palavra é recusado
- [ ] TT-09, Retorno antes da partida é recusado; ida e volta no mesmo dia é aceita
- [ ] TT-10, Falha de upload aborta sem criar requisição
- [ ] TT-11, Recarregar na Revisão sem fotos não permite enviar (depende de T-09)
- [ ] TT-12, `Stepper` não permite avançar clicando
- [ ] TT-13, Duplicar não copia as datas
- [ ] TT-14, Falha em `requisition_items` ou `audit_logs` (comportamento atual vs. desejado após T-13 e T-16)
- [ ] TT-15, Campos de voo `null` quando o transporte não é `AVIAO`

## Tarefas de Migração de Dados (se aplicável)

- [ ] TM-01, Rascunhos antigos em `sessionStorage` com `travelerName` (string): manter o fallback (efêmero, a aba some)
  - Origem no legado: `trips.tsx:252-254`
  - Confiança: 🟢
- [ ] TM-02, Tickets M2 antigos sem `travelers[]`: conferir se o PDF e a Cotação leem só `traveler_name`
  - Origem no legado: `trips.tsx:563`
  - Confiança: 🔴 (não inspecionado)
- [ ] TM-03, Tickets M2 criados sem `requisition_items` (por falha do `SELECT` da última M2 ou do `INSERT`): levantar quantos existem e se há rotina de reparo
  - Origem no legado: `trips.tsx:634`
  - Confiança: 🔴

## Ordem Sugerida

1. T-02, T-03, T-01: tipos, cálculos e rota. Os cálculos são puros e testáveis.
2. T-04 a T-08, T-10: os passos e a validação.
3. T-11, T-12, T-14, T-15: envio ponta a ponta, com T-13 já no lugar para não carregar a corrida do legado.
4. T-17, T-23: notificações e listagem.
5. T-18, T-20, T-21, T-22: edição, duplicação, rascunho e diálogo.
6. T-09, T-16, T-19, T-24, T-25 por último: correções e melhorias que dependem de decisão.

Bloqueios: T-17 e T-18 dependem das units `vpclick`, `whatsapp-sla-links-rapidos` e `requisicoes-m1-produtos` (T-13). T-19 depende de decisão do produto. T-24 depende da unit `pdf`.

## Lacunas Pendentes (🔴)

1. **LGPD e `travel-docs`:** quem lê o bucket, se há política de retenção e se número e foto de documento deveriam ficar em `module_data`.
2. **Autorização da edição:** igual ao M1, `updateRequisition` sem token.
3. **Foto obrigatória e rascunho (RN-06a):** reproduzir o envio sem foto após recarregar na Revisão.
4. **Edição e itens (T-19):** o que fazer com `hotel` e `carro` ao editar.
5. **Auditoria no cliente (T-15):** mover para o servidor? Quem usa `REQUISITION_CREATED` em `logs/api.ts:202` e `requisitions/api.ts:259`?
6. **Tickets sem itens (TM-03):** existem? Há rotina de reparo?
7. **Urgência no cliente:** revalidar no servidor?
8. **`LOW` nunca gerado** por M2: decisão de produto ou omissão?
9. **Limite de 5 MB (T-25).**
10. **Formato legado de viajante (TM-02).**
11. **Cobertura:** miolo dos passos 2 e 3 lido por amostragem.
