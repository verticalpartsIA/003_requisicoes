# requisicoes-m4-manutencao, Tarefas de Implementação

> Sequência executável para reimplementar a unit M4 a partir do legado.
> Referências: `requirements.md` (RN/RF) e `design.md` desta pasta.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Pré-requisitos

- [ ] Tabelas `requisitions` e `audit_logs` e trigger `generate_ticket_number` (ver `_reversa_sdd/erd-complete.md`)
- [ ] RLS permite `INSERT` ao solicitante em `requisitions` e `audit_logs`
- [ ] Componentes de UI: `Stepper`, `TicketsTable`, `Switch`, `Select`, `Textarea`, `Input`, `Dialog`
- [ ] `FIELD_ERROR_CLASS` (`lib/field-error`) e `friendlySupabaseError` (`lib/supabase-error`)
- [ ] Clients de notificação (`vpclick`, `whatsapp`) e `updateRequisitionClient` (unit `requisicoes-m1-produtos`, T-13)
- [ ] Sessão e perfil via `useAuth`

## Tarefas

- [ ] T-01, Criar a rota `/maintenance` com `validateSearch` aceitando `edit` e `duplicate`
  - Origem no legado: `src/routes/maintenance.tsx:65-77`
  - Critério de pronto: rota carrega e lê os dois parâmetros; título "M4 Manutenção — VPRequisições"
  - Confiança: 🟢

- [ ] T-02, Definir constantes: `MAINTENANCE_TYPES` (Corretiva, Preventiva, Preditiva), `URGENCY` (4 níveis), `STEPS` (Equipamento, Problema, Prioridade) e `DIALOG_KEY = "vpreq_m4"`
  - Origem no legado: `maintenance.tsx:44-63`
  - Critério de pronto: valores idênticos aos enums de `design.md`
  - Confiança: 🟢

- [ ] T-03, Passo 1 (Equipamento): nome (3 a 200), TAG opcional e setor obrigatório
  - Origem no legado: `maintenance.tsx:244-254`, render em `:448-480`
  - Critério de pronto: RN-08 a RN-10, com as mesmas mensagens de erro
  - Confiança: 🟢

- [ ] T-04, Passo 2 (Problema): tipo obrigatório, descrição (20 a 1000, com contador) e Switch "Máquina Parada?"
  - Origem no legado: `maintenance.tsx:255-264`, render em `:482-528`
  - Critério de pronto: RN-11 e RN-12
  - Confiança: 🟢

- [ ] T-05, `handleMachineDown`: ao ligar, fixar `urgencyLevel = "URGENT"`; ao desligar, só mudar o flag
  - Origem no legado: `maintenance.tsx:224-228`
  - Critério de pronto: RN-04 e RN-05
  - Confiança: 🟢

- [ ] T-06, Decidir e, se confirmado, **travar a urgência com máquina parada** (melhoria): impedir baixar abaixo de `URGENT` enquanto o flag estiver ligado e, ao desligar, restaurar a urgência anterior
  - Origem no legado: `maintenance.tsx:227`, `:534-541`, `:552` (hoje contornável; RN-05 e RN-06)
  - Critério de pronto: com o flag ligado, só `URGENT` é aceito, e o aviso da tela deixa de mentir
  - Confiança: 🟡 (depende de decisão; ver Lacunas)

- [ ] T-07, Passo 3 (Prioridade): 4 botões de urgência coloridos, aviso vermelho com máquina parada, justificativa (10 a 500, com contador)
  - Origem no legado: `maintenance.tsx:265-274`, render em `:530-584`
  - Critério de pronto: RN-03 e RN-13; urgência obrigatória
  - Confiança: 🟢

- [ ] T-08, `validateStep` por passo e `handleNext` com `stepAttempted` para destacar campos; melhoria: aplicar `trim()` ao medir nome, descrição e justificativa
  - Origem no legado: `maintenance.tsx:244-283` (só o setor usa `trim`)
  - Critério de pronto: mensagens idênticas; `stepAttempted` zera a cada troca de passo; "   " não passa como nome
  - Confiança: 🟢 (original) / 🟡 (`trim`)

- [ ] T-09, Montar `moduleData` (forma do `design.md`) e o título `"<equipamento>[ (<TAG>)] — <TIPO>"`; decidir se o título usa o enum cru ou o rótulo
  - Origem no legado: `maintenance.tsx:291-298`
  - Critério de pronto: título e `module_data` idênticos ao legado; `equipment_tag` vazio gravado como `""`
  - Confiança: 🟢

- [ ] T-10, Criar a requisição: `INSERT` em `requisitions` com `module='M4'`, `status='GESTOR'`, `urgency` escolhida, `desired_date = null`, solicitante com fallbacks (`"Usuário VP"`, `"Não informado"`)
  - Origem no legado: `maintenance.tsx:324-339`
  - Critério de pronto: linha criada; `ticket_number` gerado pela trigger
  - Confiança: 🟢

- [ ] T-11, Obter `id` e `ticket_number` de forma confiável (melhoria): `INSERT ... RETURNING` em vez de "última M4 do solicitante"; sem ticket achado, mostrar erro e não notificar com id vazio
  - Origem no legado: `maintenance.tsx:341-349` (comportamento a corrigir)
  - Critério de pronto: dois envios simultâneos não trocam o ticket; auditoria nunca é pulada em silêncio
  - Confiança: 🟡 (correção proposta; mesma de M1 a M3, ideal extrair uma função comum)

- [ ] T-12, Gravar `audit_logs` `REQUISITION_CREATED` (`new_status='GESTOR'`, `details {module:'M4', urgency}`); melhoria: incluir `machine_down` em `details`; avaliar mover para o servidor
  - Origem no legado: `maintenance.tsx:351-361`
  - Critério de pronto: evento presente para todo ticket M4 criado
  - Confiança: 🟢 (original) / 🟡 (melhorias)

- [ ] T-13, Notificações `V1` e `LIDER_CIENCIA` com título `"<equipamento> — <TIPO>"` (sem a TAG), ambas com `.catch(console.warn)`; sem `GESTOR_URGENT`
  - Origem no legado: `maintenance.tsx:366-383`
  - Critério de pronto: falha de notificação não desfaz a criação
  - Confiança: 🟢

- [ ] T-14, Decidir se máquina parada deve disparar `GESTOR_URGENT` (hoje nada dispara)
  - Origem no legado: `maintenance.tsx:366-383` (comparar com M2)
  - Critério de pronto: decisão registrada; se positiva, notificação disparada com `machine_down = true`
  - Confiança: 🔴 (depende de decisão)

- [ ] T-15, Modo de edição: carregar por `ticket_number`, reidratar campos, abrir no passo 0; envio via `updateRequisitionClient` com `desiredDate: null`, ordinal "Nª Edição" e navegação a `/logs`
  - Origem no legado: `maintenance.tsx:152-188`, `:300-323`
  - Critério de pronto: `edition` sobe em 1; título do diálogo "Editando <ticket> — <N+1>ª Edição"
  - Confiança: 🟢

- [ ] T-16, Modo duplicar: copiar todos os campos; `toast.info` com o ticket de origem; título "... copiada de <ticket>"
  - Origem no legado: `maintenance.tsx:167-171`, `:435-437`
  - Critério de pronto: campos copiados; ticket novo criado ao enviar
  - Confiança: 🟢

- [ ] T-17, **Desligar o modo de edição ao cancelar** (correção): `resetForm` e "Cancelar" devem zerar `editMode`, `editReqId` e `editEdition`
  - Origem no legado: `maintenance.tsx:230-242` (`resetForm` não limpa) e `:318-320` (só limpa após edição bem-sucedida)
  - Critério de pronto: cancelar uma edição e clicar "Nova Requisição" abre como nova, com título "Nova Requisição de Manutenção", e cria outro ticket
  - Confiança: 🟡 (correção proposta; falha original não reproduzida)

- [ ] T-18, Rascunho em `sessionStorage` (`vpreq_m4`): salvar a cada mudança com o diálogo aberto, restaurar ao montar com checagem de tipo por campo, limpar em `resetForm`; melhoria: limpar também em "Cancelar"
  - Origem no legado: `maintenance.tsx:63`, `:127-146`, `:190-222`, `:231`
  - Critério de pronto: recarregar restaura passo e campos
  - Confiança: 🟢 / 🟡 (melhoria)

- [ ] T-19, Diálogo que não fecha por clique fora nem por X (só "Cancelar" no passo 0 ou envio concluído)
  - Origem no legado: `maintenance.tsx:424-430`, `:587-592`
  - Critério de pronto: `onOpenChange` só aceita abrir
  - Confiança: 🟢

- [ ] T-20, Listagem: últimas 20 requisições M4 (`TicketsTable`), ordenadas por criação, data em pt-BR
  - Origem no legado: `maintenance.tsx:107-125`, `:418-422`
  - Critério de pronto: colunas ticket, título, solicitante, urgência, status, data; vazio mostra "Nenhuma requisição de manutenção ainda."
  - Confiança: 🟢

- [ ] T-21, Criar bloco dedicado de M4 no PDF para `equipment_name`, `equipment_tag`, `sector`, `maintenance_type` e `machine_down` (hoje cai no dump genérico)
  - Origem no legado: `src/features/pdf/template.ts` (só `M4: "Manutenção"` em `:46`)
  - Critério de pronto: rótulos em português, tipo como "Corretiva", `machine_down` como Sim/Não, sem chaves técnicas cruas
  - Confiança: 🟡 (vive na unit `pdf`; ver CLAUDE.md do repositório)

## Tarefas de Teste

> Não há teste de rota para M4 no legado. Todas as tarefas abaixo são novas.

- [ ] TT-01, Happy path: equipamento, TAG, setor, tipo, descrição, urgência e justificativa válidos → M4 `GESTOR`, título `"Prensa Hidráulica 200t (PH-001) — CORRETIVA"`, `desired_date = null`, `REQUISITION_CREATED`
  - Referência: `requirements.md`, "Criar requisição de manutenção"
- [ ] TT-02, Ligar "Máquina Parada?" → urgência vira `URGENT` e o passo 3 mostra o aviso
- [ ] TT-03, Desligar o flag mantém `URGENT` (comportamento atual; muda se T-06 for aceito)
- [ ] TT-04, Com o flag ligado, escolher "Baixa" e enviar grava `machine_down = true` e `LOW` (comportamento atual; muda se T-06 for aceito)
- [ ] TT-05, Nome com 2 caracteres, setor vazio, tipo ausente, descrição com menos de 20 e justificativa com menos de 10 são recusados, com as mensagens do legado
- [ ] TT-06, TAG vazia: título sem parênteses e `equipment_tag = ""`
- [ ] TT-07, `URGENT` não dispara `GESTOR_URGENT` (muda se T-14 for aceito)
- [ ] TT-08, Notificações usam título sem a TAG
- [ ] TT-09, Duplicar copia todos os campos e mostra o ticket de origem
- [ ] TT-10, Editar: `edition` sobe, `desired_date` segue `null`, vai a `/logs`
- [ ] TT-11, Cancelar uma edição e abrir "Nova Requisição" cria outro ticket (depende de T-17)
- [ ] TT-12, Rascunho: recarregar a página restaura passo e campos; `resetForm` limpa
- [ ] TT-13, Falha em `audit_logs` ou ticket não achado não derruba a criação (comportamento atual) e, após T-11, mostra erro
- [ ] TT-14, Nome com 3 espaços é recusado (depende de T-08)

## Tarefas de Migração de Dados (se aplicável)

- [ ] TM-01, Verificar na base se existem M4 com `machine_down = true` e urgência abaixo de `URGENT` (consequência de RN-06)
  - Origem no legado: `maintenance.tsx:227`, `:552`
  - Confiança: 🔴 (consulta ao banco não executada)
- [ ] TM-02, Se T-09 trocar o enum cru pelo rótulo no título: decidir se os títulos antigos são reescritos ou ficam como estão
  - Origem no legado: `maintenance.tsx:291`
  - Confiança: 🔴 (só se a melhoria for aceita)
- [ ] TM-03, Tickets M4 antigos podem ter `equipment_tag` ausente ou `null`: o PDF e as telas devem tolerar
  - Origem no legado: `maintenance.tsx:178` (`?? ""` na leitura)
  - Confiança: 🟡

## Ordem Sugerida

1. T-02, T-01, T-09, T-10: constantes, rota, `moduleData` e criação mínima. Dão o caminho ponta a ponta mais curto.
2. T-03, T-04, T-05, T-07, T-08: os passos, a regra de máquina parada e a validação.
3. T-11 e T-12: ticket confiável e auditoria. Fazer logo após o caminho mínimo, para não herdar a corrida.
4. T-13 e T-20: notificações e listagem.
5. T-15, T-16, T-18, T-19: edição, duplicação, rascunho e diálogo.
6. T-17 junto com T-15 (é parte da edição); T-06, T-14 e T-21 por último, porque dependem de decisão ou de outra unit.

Bloqueios: T-13 e T-15 dependem das units `vpclick`, `whatsapp-sla-links-rapidos` e `requisicoes-m1-produtos` (T-13). T-21 depende da unit `pdf`. T-06 e T-14 dependem de decisão do produto.

## Lacunas Pendentes (🔴)

1. **Máquina parada e urgência (T-06):** impedir baixar a urgência com o flag ligado? Restaurar ao desligar?
2. **Escalonamento (T-14):** máquina parada deve disparar `GESTOR_URGENT` como a viagem urgente de M2?
3. **Sem data desejada:** os relatórios, o SLA e a Cotação toleram `desired_date = null`? Não verifiquei.
4. **Consumo de `machine_down`, `equipment_tag` e `maintenance_type`:** quem usa? Se ninguém, só o PDF genérico os mostra e T-21 vira a única saída.
5. **Título com enum cru (T-09):** `— CORRETIVA` é intencional?
6. **Edição que não se desliga ao cancelar (T-17):** reproduzir e confirmar; corrigir em M1 a M4 de uma vez.
7. **Autorização da edição:** `updateRequisition` sem token.
8. **Auditoria no cliente (T-12):** mover para o servidor?
9. **Cotação, Aprovação e PDF de M4:** não li como as units `cotacao`, `aprovacao` e `pdf` tratam M4; completar antes de fechar a spec.
10. **Tickets antigos (TM-01):** consultar o banco por `machine_down` com urgência baixa.

## Decisões da Revisão (2026-11-29)

> Tarefas decididas na Revisão (`questions.md`). Não reproduzem o legado: tratam riscos confirmados pelo usuário.

- [ ] TR-01 **(correção, P8)** — Disparar `GESTOR_URGENT` (VP Click) quando a urgência for `URGENT`, inclusive quando elevada por 'Máquina parada?'.
  - Origem: decisão do usuário em `questions.md` (P8); ver `requirements.md` desta pasta.
  - Critério de pronto: comportamento novo coberto por teste; sem regressão nos critérios de aceitação existentes.
  - Confiança: 🟢 (decisão do usuário)
