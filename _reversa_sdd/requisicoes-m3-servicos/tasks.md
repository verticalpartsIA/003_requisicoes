# requisicoes-m3-servicos, Tarefas de Implementação

> Sequência executável para reimplementar a unit M3 a partir do legado.
> Referências: `requirements.md` (RN/RF) e `design.md` desta pasta.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Pré-requisitos

- [ ] Tabelas `requisitions` e `audit_logs` e trigger `generate_ticket_number` (ver `_reversa_sdd/erd-complete.md`)
- [ ] RLS permite `INSERT` ao solicitante em `requisitions` e `audit_logs`
- [ ] Componentes de UI: `Stepper`, `TicketsTable`, `Calendar`, `Popover`, `Select`, `Dialog`
- [ ] Clients de notificação (`vpclick`, `whatsapp`) e `updateRequisitionClient` (unit `requisicoes-m1-produtos`, T-13)
- [ ] `lib/number.ts::parseBRLNumber` e `lib/utils.ts::parseLocalDate`
- [ ] `date-fns` com locale `ptBR`
- [ ] Sessão e perfil via `useAuth`

## Tarefas

- [ ] T-01, Criar a rota `/services` com `validateSearch` aceitando `edit` e `duplicate`
  - Origem no legado: `src/routes/services.tsx:80-92`
  - Critério de pronto: rota carrega e lê os dois parâmetros; título "M3 Serviços — VPRequisições"
  - Confiança: 🟢

- [ ] T-02, Definir constantes e tipos: `SERVICE_TYPES` (8 tipos), `URGENCY` (4 níveis), `STEPS` (Serviço, Escopo, Prazo), `Milestone`
  - Origem no legado: `services.tsx:49-76`
  - Critério de pronto: valores idênticos aos enums de `design.md`
  - Confiança: 🟢

- [ ] T-03, Passo 1 (Serviço): nome (5 a 200), tipo, descrição (20 a 1000), preço pré-negociado opcional
  - Origem no legado: `services.tsx:301-315`, render em `:522-575`
  - Critério de pronto: RN-03 a RN-05 e RN-12, com as mesmas mensagens de erro
  - Confiança: 🟢

- [ ] T-04, Passo 2 (Escopo): escopo (10 a 1000), entregáveis (até 500), critério de medição (até 300), local de execução
  - Origem no legado: `services.tsx:316-320`, render em `:577-625`
  - Critério de pronto: RN-06 e RN-07
  - Confiança: 🟢

- [ ] T-05, Marcos de pagamento: lista de 1 a 5 com descrição (até 200) e percentual; estado inicial 1 marco de 100%; novo marco entra com 0%; remover só com mais de 1; exibir o total e a cor conforme fecha 100%
  - Origem no legado: `services.tsx:122`, `:269-282`, `:626-682`
  - Critério de pronto: RN-08, RN-09 e RN-11; "Adicionar Marco" some com 5
  - Confiança: 🟢

- [ ] T-06, Validar a faixa do percentual do marco (melhoria): recusar valores negativos, acima de 100 e, se o produto decidir, não inteiros
  - Origem no legado: `services.tsx:655-661` (só `min`/`max` HTML; comportamento a corrigir)
  - Critério de pronto: 150% e −50% não passam, mesmo somando 100
  - Confiança: 🟡 (correção proposta; ver Lacunas)

- [ ] T-07, Passo 3 (Prazo): calendário que bloqueia datas anteriores a hoje + 3 dias, 4 botões de urgência (cores por nível), justificativa (10 a 500)
  - Origem no legado: `services.tsx:333-346`, `:466`, `:700-767`
  - Critério de pronto: RN-02, RN-13 e RN-14; urgência obrigatória
  - Confiança: 🟢

- [ ] T-08, Revalidar o prazo mínimo no envio e na edição (melhoria), caso o produto confirme que é regra de negócio
  - Origem no legado: `services.tsx:334` (só checa se há data)
  - Critério de pronto: data anterior ao mínimo é recusada mesmo vinda do rascunho
  - Confiança: 🟡 (depende de decisão)

- [ ] T-09, `validateStep` por passo e `handleNext` com `stepAttempted` para destacar campos
  - Origem no legado: `services.tsx:301-355`
  - Critério de pronto: mensagens idênticas; `stepAttempted` zera a cada troca de passo
  - Confiança: 🟢

- [ ] T-10, Montar `moduleData` (forma do `design.md`) e o título `"<nome> (<rótulo do tipo>)"`; `milestones` vira `null` se vazio; `pre_negotiated_price` via `parseBRLNumber`
  - Origem no legado: `services.tsx:363-372`
  - Critério de pronto: título e `module_data` idênticos ao legado
  - Confiança: 🟢

- [ ] T-11, Criar a requisição: `INSERT` em `requisitions` com `module='M3'`, `status='GESTOR'`, `urgency` escolhida, `desired_date` = prazo
  - Origem no legado: `services.tsx:398-413`
  - Critério de pronto: linha criada; `ticket_number` gerado pela trigger
  - Confiança: 🟢

- [ ] T-12, Obter `id` e `ticket_number` de forma confiável (melhoria): `INSERT ... RETURNING` em vez de "última M3 do solicitante"; sem ticket achado, mostrar erro
  - Origem no legado: `services.tsx:415-423` (comportamento a corrigir)
  - Critério de pronto: dois envios simultâneos não trocam o ticket; auditoria nunca é pulada em silêncio
  - Confiança: 🟡 (correção proposta; mesma de M1 T-11 e M2 T-13, ideal extrair uma função comum)

- [ ] T-13, Gravar `audit_logs` `REQUISITION_CREATED` (`new_status='GESTOR'`, `details {module:'M3', urgency}`); avaliar mover para o servidor
  - Origem no legado: `services.tsx:425-435`
  - Critério de pronto: evento presente para todo ticket M3 criado
  - Confiança: 🟢 (original) / 🟡 (mover para o servidor)

- [ ] T-14, Notificações `V1` e `LIDER_CIENCIA`, ambas com `.catch(console.warn)`; sem `GESTOR_URGENT`
  - Origem no legado: `services.tsx:437-455`
  - Critério de pronto: falha de notificação não desfaz a criação
  - Confiança: 🟢

- [ ] T-15, Modo de edição: carregar por `ticket_number`, reidratar campos, marcos e prazo, abrir no passo 0; envio via `updateRequisitionClient` com ordinal "Nª Edição" e navegação a `/logs`
  - Origem no legado: `services.tsx:179-225`, `:374-397`
  - Critério de pronto: `edition` sobe em 1; título do diálogo "Editando <ticket> — <N+1>ª Edição"
  - Confiança: 🟢

- [ ] T-16, Recuperar o nome do serviço do título cortando no último `" ("`; avaliar gravar `service_name` em `module_data` (melhoria)
  - Origem no legado: `services.tsx:204-206`
  - Critério de pronto: "Obra (A) (Limpeza)" volta como "Obra (A)"; título sem parêntese volta inteiro
  - Confiança: 🟢 (original) / 🟡 (melhoria)

- [ ] T-17, Modo duplicar: copiar tudo menos o prazo; `toast.info` com o ticket de origem
  - Origem no legado: `services.tsx:194-198`, `:217-221`
  - Critério de pronto: prazo em branco; demais campos copiados
  - Confiança: 🟢

- [ ] T-18, **Desligar o modo de edição ao cancelar** (correção): `resetForm` e "Cancelar" devem zerar `editMode`, `editReqId` e `editEdition`
  - Origem no legado: `services.tsx:284-299` (`resetForm` não limpa) e `:392-394` (só limpa após edição bem-sucedida)
  - Critério de pronto: cancelar uma edição e clicar "Nova Requisição" abre como nova, com título "Nova Requisição de Serviço", e cria outro ticket
  - Confiança: 🟡 (correção proposta; falha original não reproduzida)

- [ ] T-19, Rascunho em `sessionStorage` (`vpreq_m3`): salvar a cada mudança com o diálogo aberto, restaurar ao montar, limpar em `resetForm`; melhoria: limpar também em "Cancelar"
  - Origem no legado: `services.tsx:78`, `:150-173`, `:227-267`, `:284`
  - Critério de pronto: recarregar restaura passo, campos, marcos e prazo
  - Confiança: 🟢 / 🟡 (melhoria)

- [ ] T-20, Diálogo que não fecha por clique fora nem por X (só "Cancelar" no passo 0 ou envio concluído)
  - Origem no legado: `services.tsx:498-504`, `:772`
  - Critério de pronto: `onOpenChange` só aceita abrir
  - Confiança: 🟢

- [ ] T-21, Listagem: últimas 20 requisições M3 (`TicketsTable`), ordenadas por criação, data em pt-BR
  - Origem no legado: `services.tsx:130-148`
  - Critério de pronto: colunas ticket, título, solicitante, urgência, status, data
  - Confiança: 🟢

- [ ] T-22, Criar bloco dedicado de M3 no PDF para `service_type`, `scope_of_work`, `deliverables`, `execution_location`, `measurement_criteria`, `pre_negotiated_price` e `milestones` (hoje cai no dump genérico)
  - Origem no legado: `src/features/pdf/template.ts` (só `M3: "Serviço"` em `:45`)
  - Critério de pronto: marcos e preço aparecem formatados no PDF, sem chaves técnicas cruas
  - Confiança: 🟡 (vive na unit `pdf`; ver CLAUDE.md do repositório)

## Tarefas de Teste

> Não há teste de rota para M3 no legado. Todas as tarefas abaixo são novas.

- [ ] TT-01, Happy path: serviço válido com 1 marco de 100% → M3 `GESTOR`, título `"<nome> (<tipo>)"`, `REQUISITION_CREATED`
  - Referência: `requirements.md`, "Criar requisição de serviço"
- [ ] TT-02, Marcos 40% + 40% → erro "A soma dos percentuais dos marcos deve ser 100% (atual: 80%)."
- [ ] TT-03, Marco sem descrição → "Preencha a descrição de todos os marcos."
- [ ] TT-04, Limite de 5 marcos: botão de adicionar some; com 1 marco não há botão de remover
- [ ] TT-05, Nome com menos de 5 caracteres, descrição com menos de 20, escopo com menos de 10 e justificativa com menos de 10 são recusados
- [ ] TT-06, Calendário desabilita datas antes de hoje + 3 dias
- [ ] TT-07, `URGENT` não dispara `GESTOR_URGENT`
- [ ] TT-08, Duplicar: prazo em branco, nome recuperado de `"Pintura (fachada) (Limpeza)"` como `"Pintura (fachada)"`
- [ ] TT-09, Editar: `edition` sobe, vai a `/logs`
- [ ] TT-10, Cancelar uma edição e abrir "Nova Requisição" cria outro ticket (depende de T-18)
- [ ] TT-11, Percentuais −50% e 150% são recusados (depende de T-06)
- [ ] TT-12, Falha em `audit_logs` ou ticket não achado não derruba a criação (comportamento atual) e, após T-12, mostra erro
- [ ] TT-13, `parseBRLNumber`: `"1.234,56"` → `1234.56`; `""` → `null`; `"R$ 10"` → `10`

## Tarefas de Migração de Dados (se aplicável)

- [ ] TM-01, Tickets M3 antigos sem `milestones` ou com `milestones` nulo: o PDF e as telas de cotação e aprovação devem tolerar a ausência
  - Origem no legado: `services.tsx:371` (`null` se vazio)
  - Confiança: 🟡
- [ ] TM-02, Se T-16 gravar `service_name` em `module_data`: preencher nos tickets antigos a partir do `title`
  - Origem no legado: `services.tsx:204-206`
  - Confiança: 🔴 (só se a melhoria for aceita)
- [ ] TM-03, Verificar na base se existem M3 com percentuais fora de 0–100 ou soma diferente de 100 (consequência de RN-10)
  - Origem no legado: `services.tsx:269`, `:655-661`
  - Confiança: 🔴 (consulta ao banco não executada)

## Ordem Sugerida

1. T-02, T-01, T-10, T-11: constantes, rota, `moduleData` e criação mínima. Dão o caminho ponta a ponta mais curto.
2. T-03, T-04, T-05, T-07, T-09: os passos, os marcos e a validação.
3. T-12 e T-13: ticket confiável e auditoria. Fazer logo após o caminho mínimo, para não herdar a corrida.
4. T-14, T-21: notificações e listagem.
5. T-15, T-16, T-17, T-19, T-20: edição, duplicação, rascunho e diálogo.
6. T-18 junto com T-15 (é parte da edição); T-06, T-08 e T-22 por último, porque dependem de decisão ou de outra unit.

Bloqueios: T-14 e T-15 dependem das units `vpclick`, `whatsapp-sla-links-rapidos` e `requisicoes-m1-produtos` (T-13). T-22 depende da unit `pdf`. T-06 e T-08 dependem de decisão do produto.

## Lacunas Pendentes (🔴)

1. **Consumo de `milestones` e `pre_negotiated_price`:** quem usa esses campos? Se ninguém, são só informativos e T-22 vira a única saída para eles. Verificar a Cotação, a Aprovação e relatórios.
2. **Urgência sem regra:** manter a escolha livre ou criar regra e escalonamento como em M2?
3. **Faixa do percentual do marco (T-06):** aceitar apenas inteiros de 0 a 100?
4. **Prazo mínimo de 3 dias (T-08):** regra de negócio ou conveniência?
5. **Edição que não se desliga ao cancelar (T-18):** reproduzir e confirmar; corrigir em M1, M2 e M3 de uma vez.
6. **Autorização da edição:** `updateRequisition` sem token.
7. **Auditoria no cliente (T-13):** mover para o servidor?
8. **Falta de passo de Revisão:** intencional?
9. **Cotação de M3:** não li como a unit `cotacao` trata M3; completar antes de fechar a spec.
10. **Tickets antigos (TM-03):** consultar o banco por marcos fora do padrão.

## Decisões da Revisão (2026-11-29)

> Tarefas decididas na Revisão (`questions.md`). Não reproduzem o legado: tratam riscos confirmados pelo usuário.

- [ ] TR-01 **(correção, P8)** — Disparar `GESTOR_URGENT` (VP Click) quando a urgência escolhida for `URGENT`, como em M2.
  - Origem: decisão do usuário em `questions.md` (P8); ver `requirements.md` desta pasta.
  - Critério de pronto: comportamento novo coberto por teste; sem regressão nos critérios de aceitação existentes.
  - Confiança: 🟢 (decisão do usuário)
