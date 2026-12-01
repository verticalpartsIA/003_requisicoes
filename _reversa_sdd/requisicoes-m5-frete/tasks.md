# requisicoes-m5-frete, Tarefas de Implementação

> Sequência executável para reimplementar a unit M5 a partir do legado.
> Referências: `requirements.md` (RN/RF) e `design.md` desta pasta.
> Legenda: 🟢 confirmado · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Pré-requisitos

- [ ] Tabelas `requisitions` e `audit_logs` e trigger `generate_ticket_number` (ver `_reversa_sdd/erd-complete.md`)
- [ ] RLS permite `INSERT` ao solicitante em `requisitions` e `audit_logs`
- [ ] Bucket de Storage `travel-docs` com política que deixa o solicitante gravar em `m5/<user-id>/`
- [ ] Componentes de UI: `Stepper`, `TicketsTable`, `Switch`, `Checkbox`, `Calendar`, `Popover`, `Select`, `Input`, `Textarea`, `Dialog`
- [ ] `FIELD_ERROR_CLASS`, `friendlySupabaseError`, `parseBRLNumber` e `parseLocalDate`
- [ ] `date-fns` com locale `ptBR`
- [ ] Clients de notificação (`vpclick`, `whatsapp`) e `updateRequisitionClient` (unit `requisicoes-m1-produtos`, T-13)
- [ ] Sessão e perfil via `useAuth`

## Tarefas

- [ ] T-01, Criar a rota `/freight` com `validateSearch` aceitando `edit` e `duplicate`
  - Origem no legado: `src/routes/freight.tsx:158-170`
  - Critério de pronto: rota carrega e lê os dois parâmetros; título "M5 Frete — VPRequisições"
  - Confiança: 🟢

- [ ] T-02, Definir constantes e tipos: `VEHICLE_TYPES` (7), `CARGO_TYPES` (4), `MUNCK_SIZES` (6), `EQUIPMENT_TYPES` (6), `URGENCY` (4), `STEPS` (Rota, Carga, Serviços, Prazo), `ElevatorItem`, `EquipmentRow`, `INSURANCE_RATE = 0.005`, `MIN_LEAD_DAYS = 7`, `DIALOG_KEY = "vpreq_m5"`
  - Origem no legado: `freight.tsx:57-156`
  - Critério de pronto: valores idênticos aos enums de `design.md`
  - Confiança: 🟢

- [ ] T-03, Extrair os rótulos de veículo, carga, Munck e equipamento para **um módulo único** importado pela rota, pelo resumo e pelo PDF (melhoria)
  - Origem no legado: `freight.tsx:57-98`, `m5-freight-summary.ts:5-39`, `template.ts:270-300` (três cópias)
  - Critério de pronto: um enum novo muda em um só lugar; os três consumidores mostram o mesmo rótulo
  - Confiança: 🟡 (melhoria proposta)

- [ ] T-04, Passo 1 (Rota): cliente (obrigatório), encarregado (opcional), origem, destino, tipo de veículo, "É obra?" e número da obra condicional; `project_number = null` quando "Não"
  - Origem no legado: `freight.tsx:619-644`, render em `:965-1057`, gravação em `:783-786`
  - Critério de pronto: RN-02 a RN-06, com as mesmas mensagens de erro
  - Confiança: 🟢

- [ ] T-05, Passo 2 (Carga), campos básicos: descrição (10 a 500), tipo, recebedor (nome e telefone obrigatórios), peso, altura, comprimento, dimensões, local de descarregamento e fragilidade
  - Origem no legado: `freight.tsx:645-671`, render em `:1059-1283`
  - Critério de pronto: RN-07, RN-08, RN-12 e RN-13
  - Confiança: 🟢

- [ ] T-06, Lista de elevadores: adicionar, remover e editar item (modelo, capacidade, passageiros, paradas, caixas, peso total, volume, casa de máquinas); exigir capacidade e paradas de cada item; `id` UUID só para a chave
  - Origem no legado: `freight.tsx:111-133`, `:257-261`, `:654-663`, `:1089-1177`, `:768-777`
  - Critério de pronto: RN-09 e RN-10; `elevator_items = null` se vazio
  - Confiança: 🟢

- [ ] T-07, **Parar de gravar e validar elevadores quando o tipo de carga não é `ELEVADOR`** (correção): limpar a lista ao trocar o tipo, ou ignorá-la na validação e na gravação
  - Origem no legado: `freight.tsx:658`, `:788` (RN-11)
  - Critério de pronto: trocar o tipo não deixa erro invisível nem grava `elevator_items` de um tipo que não é Elevador
  - Confiança: 🟡 (correção proposta; falha não reproduzida)

- [ ] T-08, Valor declarado e seguro: campo numérico, `insuranceCost = valor × 0,005` (só se o valor for maior que zero), exibido como moeda e gravado como `insurance_cost` (`null` se zero)
  - Origem no legado: `freight.tsx:149`, `:266-269`, `:1244-1262`, `:805-806`
  - Critério de pronto: R$ 50.000 mostra "Seguro estimado (0,5%): R$ 250,00" e grava `250`
  - Confiança: 🟢

- [ ] T-09, **Ler o valor declarado sem ambiguidade de milhar** (correção): trocar `parseBRLNumber` por `Number(...)` no campo `type="number"` (ele já entrega ponto decimal), ou limitar o campo a duas casas
  - Origem no legado: `freight.tsx:267`, `:805` e `lib/number.ts:28-34` (`"1234.567"` lido como milhar)
  - Critério de pronto: `"1234.567"` não vira 1234567; `"50000"` e `"1234.56"` seguem iguais
  - Confiança: 🟡 (correção proposta; falha não reproduzida; ver Lacunas)

- [ ] T-10, Foto do local de descarga (uma) com descrição, gravada em `cargo_photo_path` e `cargo_photo_description`; caminho `m5/<user-id>/<timestamp>.<ext>` no bucket `travel-docs`
  - Origem no legado: `freight.tsx:727-736`, `:1284-1347`
  - Critério de pronto: arquivo no bucket; caminho no `module_data`; a descrição só aparece depois de escolher o arquivo
  - Confiança: 🟢

- [ ] T-11, Fotos da carga (várias): prévia com botão de remover, envio paralelo para `m5/<user-id>/<timestamp>_<i>.<ext>`, soma com as da edição, `null` se nenhuma
  - Origem no legado: `freight.tsx:242-255`, `:738-755`, `:1349-1402`
  - Critério de pronto: RN-15; remoção só das novas
  - Confiança: 🟢

- [ ] T-12, **Tornar o envio de fotos confiável** (melhoria): validar tamanho e tipo (o texto promete 5 MB), avisar o usuário se alguma foto falhar, e decidir o que fazer com arquivos órfãos
  - Origem no legado: `freight.tsx:734`, `:745-748`, `:1334` (RN-16 e RN-17)
  - Critério de pronto: foto acima do limite é recusada com mensagem; falha de upload aparece na tela; ticket não nasce sem foto sem o usuário saber
  - Confiança: 🟡 (depende de decisão; ver Lacunas)

- [ ] T-13, Permitir **remover** foto antiga na edição (melhoria)
  - Origem no legado: `freight.tsx:1392-1399` (ícone sem botão), `:382-385`
  - Critério de pronto: foto antiga pode ser retirada; o `module_data` regravado reflete isso
  - Confiança: 🟡 (depende de decisão)

- [ ] T-14, Passo 3 (Serviços): interruptor de Transporte (capacidade, comprimento, especificação do veículo `OTHER`), interruptor de Munck (local, quantidade, tamanho com `OUTRO`, lança, horas) e as 6 caixas de equipamento adicional com quantidade e especificação
  - Origem no legado: `freight.tsx:673-686`, render em `:1406-1584`, gravação em `:757-766`, `:807-818`
  - Critério de pronto: RN-18 a RN-21; ao menos um serviço obrigatório; Munck exige quantidade e tamanho
  - Confiança: 🟢

- [ ] T-15, **Gravar só o que o interruptor ligado justifica** (correção): `vehicle_capacity_ton`, `vehicle_length_m` só com Transporte; `service_location_address`, `munck_boom_length_m`, `munck_usage_hours` só com Munck
  - Origem no legado: `freight.tsx:808-817` (RN-22)
  - Critério de pronto: desligar Transporte ou Munck e enviar não grava os campos escondidos
  - Confiança: 🟡 (correção proposta)

- [ ] T-16, Passo 4 (Prazo): data de coleta (hoje em diante), data de descarga (da coleta em diante), horários, restrição de acesso, Prefeitura, 4 botões de urgência, justificativa (10 a 500)
  - Origem no legado: `freight.tsx:687-704`, render em `:1586-1751`
  - Critério de pronto: RN-23, RN-24, RN-26 a RN-29
  - Confiança: 🟢

- [ ] T-17, Aviso de prazo curto: aviso âmbar no passo e `toast.warning` no envio quando a descarga está a menos de 7 dias; **não** bloqueia
  - Origem no legado: `freight.tsx:720-724`, `:1658-1664`
  - Critério de pronto: RN-25; decisão registrada sobre bloquear (ver Lacunas)
  - Confiança: 🟢

- [ ] T-18, **Revalidar as datas no envio e na edição** (melhoria): descarga não pode ser anterior à coleta; coleta não pode estar no passado
  - Origem no legado: `freight.tsx:688-695` (só checa presença), `:1614`, `:1651`
  - Critério de pronto: mudar a coleta para depois da descarga é recusado; data vinda de rascunho ou edição no passado é recusada ou avisada
  - Confiança: 🟡 (depende de decisão)

- [ ] T-19, `validateStep` por passo e `handleNext` com `stepAttempted` para destacar campos
  - Origem no legado: `freight.tsx:618-713`
  - Critério de pronto: mensagens idênticas; `stepAttempted` zera a cada troca de passo
  - Confiança: 🟢

- [ ] T-20, Montar `moduleData` na forma do `design.md` e o título `"Frete <origem> → <destino>"`; listas vazias viram `null`; `dimensions` sai `""`
  - Origem no legado: `freight.tsx:757-819`, `:849`
  - Critério de pronto: título e `module_data` idênticos ao legado
  - Confiança: 🟢

- [ ] T-21, Criar a requisição: `INSERT` em `requisitions` com `module='M5'`, `status='GESTOR'`, `urgency` escolhida, `desired_date` = coleta, solicitante com fallbacks (`"Usuário VP"`, `"Não informado"`)
  - Origem no legado: `freight.tsx:847-862`
  - Critério de pronto: linha criada; `ticket_number` gerado pela trigger
  - Confiança: 🟢

- [ ] T-22, Obter `id` e `ticket_number` de forma confiável (melhoria): `INSERT ... RETURNING` em vez de "última M5 do solicitante"; sem ticket achado, mostrar erro e não notificar com id vazio
  - Origem no legado: `freight.tsx:864-872` (comportamento a corrigir)
  - Critério de pronto: dois envios simultâneos não trocam o ticket; auditoria nunca é pulada em silêncio
  - Confiança: 🟡 (correção proposta; mesma de M1 a M4, ideal extrair uma função comum)

- [ ] T-23, Gravar `audit_logs` `REQUISITION_CREATED` (`new_status='GESTOR'`, `details {module:'M5', urgency}`); avaliar mover para o servidor
  - Origem no legado: `freight.tsx:874-884`
  - Critério de pronto: evento presente para todo ticket M5 criado
  - Confiança: 🟢 (original) / 🟡 (mover para o servidor)

- [ ] T-24, Notificações `V1` e `LIDER_CIENCIA` com título `"Frete <origem> → <destino>"`, ambas com `.catch(console.warn)`; sem `GESTOR_URGENT`
  - Origem no legado: `freight.tsx:886-904`
  - Critério de pronto: falha de notificação não desfaz a criação
  - Confiança: 🟢

- [ ] T-25, Modo de edição: carregar por `ticket_number`, reidratar todos os campos (inclusive elevadores com novo `id` e equipamento adicional), restaurar datas e caminhos de fotos; envio via `updateRequisitionClient` com `desiredDate` = coleta, ordinal "Nª Edição" e navegação a `/logs`
  - Origem no legado: `freight.tsx:353-464`, `:821-845`
  - Critério de pronto: `edition` sobe em 1; fotos antigas mantidas; título do diálogo "Editando <ticket> — <N+1>ª Edição"
  - Confiança: 🟢

- [ ] T-26, Modo duplicar: copiar tudo menos as datas e as fotos; `toast.info` com o ticket de origem
  - Origem no legado: `freight.tsx:368-385`, `:455-460`
  - Critério de pronto: datas em branco; sem fotos herdadas; demais campos copiados
  - Confiança: 🟢

- [ ] T-27, **Desligar o modo de edição ao cancelar** (correção): `resetForm` e "Cancelar" devem zerar `editMode`, `editReqId` e `editEdition`
  - Origem no legado: `freight.tsx:564-616` (`resetForm` não limpa) e `:839-842` (só limpa após edição bem-sucedida)
  - Critério de pronto: cancelar uma edição e clicar "Nova Requisição" abre como nova, com título "Nova Requisição de Frete", e cria outro ticket
  - Confiança: 🟡 (correção proposta; falha original não reproduzida)

- [ ] T-28, Rascunho em `sessionStorage` (`vpreq_m5`): salvar a cada mudança com o diálogo aberto, restaurar ao montar com checagem de tipo por campo, sem arquivos nem caminhos de foto; limpar em `resetForm`; melhoria: limpar também em "Cancelar"
  - Origem no legado: `freight.tsx:156`, `:291-347`, `:466-562`, `:565`
  - Critério de pronto: recarregar restaura passo e campos, datas incluídas
  - Confiança: 🟢 / 🟡 (melhoria)

- [ ] T-29, Diálogo que não fecha por clique fora nem por X (só "Cancelar" no passo 0 ou envio concluído); `resetForm` libera as `ObjectURL`
  - Origem no legado: `freight.tsx:945-951`, `:564-616`, `:1753-1759`
  - Critério de pronto: `onOpenChange` só aceita abrir; sem vazamento de `ObjectURL`
  - Confiança: 🟢

- [ ] T-30, Listagem: últimas 20 requisições M5 (`TicketsTable`), ordenadas por criação, data em pt-BR
  - Origem no legado: `freight.tsx:271-289`, `:939-943`
  - Critério de pronto: colunas ticket, título, solicitante, urgência, status, data; vazio mostra "Nenhuma requisição de frete ainda."
  - Confiança: 🟢

- [ ] T-31, Resumo M5 para Cotação, Aprovação e Compra: `getM5SummaryItems` com cliente/projeto, rota, veículo, tipo de carga, elevadores, transporte, Munck, equipamento adicional e peso; chamado em `quoting.tsx`, `approval.tsx` e `purchasing.tsx`
  - Origem no legado: `src/lib/m5-freight-summary.ts:44-138`; chamadas em `quoting.tsx:979`, `approval.tsx:1337`, `purchasing.tsx:499`
  - Critério de pronto: os quatro blocos aparecem quando existem; "Munck" mostra quantidade, tamanho e horas
  - Confiança: 🟢

- [ ] T-32, **Ampliar o resumo** com valor declarado, seguro, fragilidade, datas, horários, restrição de acesso, Prefeitura e recebedor (melhoria), se o produto confirmar que o cotador deve vê-los
  - Origem no legado: `m5-freight-summary.ts` (campos ausentes, RN-37)
  - Critério de pronto: cada campo novo aparece no resumo e tem teste
  - Confiança: 🟡 (depende de decisão)

- [ ] T-33, Manter o bloco dedicado de M5 no PDF e alinhá-lo aos mesmos rótulos de T-03
  - Origem no legado: `src/features/pdf/template.ts:269-410`, `:668-760`; teste em `template.test.ts:100`
  - Critério de pronto: o teste existente passa; rótulos vêm do módulo único
  - Confiança: 🟡 (vive na unit `pdf`; li só os trechos citados)

## Tarefas de Teste

> Não há teste de rota para M5 nem de `getM5SummaryItems` no legado. Há teste do bloco M5 do PDF (`template.test.ts:100`). As tarefas abaixo são novas, salvo indicação.

- [ ] TT-01, Happy path: dados válidos com Transporte → M5 `GESTOR`, título `"Frete <origem> → <destino>"`, `desired_date` = coleta, `REQUISITION_CREATED`
  - Referência: `requirements.md`, "Criar requisição de frete com transporte"
- [ ] TT-02, "É obra?" igual a "Sim" sem número → "Informe o número da obra."; com "Não", `project_number = null` mesmo se digitado antes
- [ ] TT-03, Carga `ELEVADOR` sem elevador → erro; elevador sem capacidade ou paradas → erro
- [ ] TT-04, Elevador sem capacidade e tipo trocado para `EQUIPAMENTO` (comportamento atual: erro invisível; muda com T-07)
- [ ] TT-05, Nenhum serviço marcado → "Selecione ao menos um serviço: Transporte e/ou Locação de Munck."
- [ ] TT-06, Munck sem quantidade e sem tamanho → duas mensagens, uma por vez
- [ ] TT-07, Munck desligado depois de preencher lança e horas: hoje grava; após T-15, não grava
- [ ] TT-08, Equipamento adicional: só os marcados são gravados, com `label` e `type`; sem marcado, `null`
- [ ] TT-09, Descarga a menos de 7 dias: aviso, mas cria o ticket
- [ ] TT-10, Seguro: R$ 50.000 → 250; vazio e zero → `null`
- [ ] TT-11, `"1234.567"` no valor declarado (depende de T-09)
- [ ] TT-12, Foto com falha de upload: ticket criado sem foto (comportamento atual; muda com T-12)
- [ ] TT-13, Fotos da carga: remover nova funciona; antiga não tem botão (muda com T-13)
- [ ] TT-14, Datas: coleta posterior à descarga já escolhida (depende de T-18)
- [ ] TT-15, `URGENT` não dispara `GESTOR_URGENT`
- [ ] TT-16, Duplicar: datas em branco, fotos não herdadas, demais campos copiados
- [ ] TT-17, Editar: `edition` sobe, fotos antigas mantidas e novas somadas, vai a `/logs`
- [ ] TT-18, Cancelar uma edição e abrir "Nova Requisição" cria outro ticket (depende de T-27)
- [ ] TT-19, Rascunho: recarregar restaura passo, campos e datas; arquivos não voltam
- [ ] TT-20, Falha em `audit_logs` ou ticket não achado não derruba a criação (comportamento atual) e, após T-22, mostra erro
- [ ] TT-21, `getM5SummaryItems`: `moduleData` vazio devolve `[]`; Munck `OUTRO` usa `munck_size_other`; elevadores plurais mostram a contagem
- [ ] TT-22, Teste de PDF M5 existente continua verde (`template.test.ts:100`)

## Tarefas de Migração de Dados (se aplicável)

- [ ] TM-01, Verificar na base se existem M5 com `elevator_items` e `cargo_type` diferente de `ELEVADOR`, ou com campos de Transporte e Munck preenchidos sem o interruptor ligado (consequência de RN-11 e RN-22)
  - Origem no legado: `freight.tsx:788`, `:808-817`
  - Confiança: 🔴 (consulta ao banco não executada)
- [ ] TM-02, Verificar `declared_value` e `insurance_cost` com ordem de grandeza suspeita (consequência da lacuna do `parseBRLNumber`)
  - Origem no legado: `freight.tsx:805-806`, `lib/number.ts:28-34`
  - Confiança: 🔴 (consulta ao banco não executada)
- [ ] TM-03, Tickets M5 antigos podem não ter `additional_equipment`, `needs_city_hall_authorization`, `unloading_date`, `receiver_*` ou `cargo_photos_paths`: o resumo, o PDF e a edição devem tolerar
  - Origem no legado: `freight.tsx:398`, `:433-434`, `:447-460` (valores padrão na leitura)
  - Confiança: 🟡
- [ ] TM-04, Listar arquivos em `travel-docs/m5/` sem caminho em nenhum `module_data` (órfãos de falha no `INSERT`)
  - Origem no legado: `freight.tsx:727-755`, `:847`
  - Confiança: 🔴 (consulta ao Storage não executada)
- [ ] TM-05, Se T-03 trocar os rótulos: tickets antigos continuam com os mesmos valores de enum; nada a migrar
  - Origem no legado: `freight.tsx:57-98`
  - Confiança: 🟢

## Ordem Sugerida

1. T-02, T-01, T-20, T-21: constantes, rota, `moduleData` e criação mínima. Dão o caminho ponta a ponta mais curto.
2. T-04, T-05, T-06, T-08, T-14, T-16, T-19: os quatro passos e a validação.
3. T-22 e T-23: ticket confiável e auditoria. Fazer logo após o caminho mínimo, para não herdar a corrida.
4. T-24, T-30: notificações e listagem.
5. T-10 e T-11: fotos (dependem do bucket).
6. T-25, T-26, T-28, T-29: edição, duplicação, rascunho e diálogo.
7. T-27 junto com T-25 (é parte da edição).
8. T-31 e T-33: resumo e PDF (dependem de `cotacao`, `aprovacao`, `compra` e `pdf`).
9. Por último, por dependerem de decisão: T-03, T-07, T-09, T-12, T-13, T-15, T-17, T-18 e T-32.

Bloqueios: T-24 e T-25 dependem das units `vpclick`, `whatsapp-sla-links-rapidos` e `requisicoes-m1-produtos` (T-13). T-31 e T-33 dependem das units `cotacao`, `aprovacao`, `compra` e `pdf`. T-10 a T-13 dependem da política do bucket `travel-docs`.

## Lacunas Pendentes (🔴)

1. **Prazo de 7 dias (T-17):** deve bloquear em vez de só avisar? O aviso também dispara em edições.
2. **Datas (T-18):** revalidar descarga e coleta no envio e na edição?
3. **Valor declarado (T-09):** reproduzir `"1234.567"` e confirmar o efeito; escolher a correção.
4. **Seguro de 0,5% (T-08):** a taxa vem de contrato ou política? Alguém usa `insurance_cost` além do PDF?
5. **Campos que sobram (T-07 e T-15):** limpar ao desfazer o tipo ou o interruptor, e migrar os tickets afetados (TM-01)?
6. **Fotos (T-12 e T-13):** política de tamanho, tipo, falha, retenção, acesso e remoção; mesmo bucket dos documentos de viagem.
7. **Nome `cargo_photo_path`:** guarda a foto do local de descarga. Renomear (exige migração) ou documentar?
8. **Resumo para Cotação (T-32):** o cotador deve ver valor declarado, fragilidade, datas, Prefeitura, recebedor e fotos?
9. **Rótulos em três lugares (T-03):** unificar.
10. **Autorização da edição:** `updateRequisition` sem token.
11. **Auditoria no cliente (T-23):** mover para o servidor?
12. **Edição que não se desliga ao cancelar (T-27):** reproduzir e confirmar; corrigir em M1 a M5 de uma vez.
13. **Telefone do recebedor:** máscara e formato.
14. **Falta de passo de Revisão:** intencional, num formulário de 45 campos?
15. **Cobertura:** não li o uso do resumo dentro de `quoting.tsx`, `approval.tsx` e `purchasing.tsx` nem como a Cotação trata M5 além dele; completar antes de fechar a spec.
16. **`code-analysis.md` L7:** corrigir a nota sobre `additional_equipment` (RN-39 do `requirements.md`).
