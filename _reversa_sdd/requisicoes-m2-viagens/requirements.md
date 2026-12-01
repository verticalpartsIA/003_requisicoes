# requisicoes-m2-viagens

> Spec `requirements.md` da unit **M2 — Viagens**.
> Fonte principal: `src/routes/trips.tsx` (1377 linhas). Edição: `src/features/requisitions/{client,api}.ts`.
> Legenda: 🟢 confirmado no código · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Visão Geral

M2 é o módulo em que o colaborador pede **viagem corporativa** para um ou mais viajantes: roteiro (origem, destino, datas, meio de transporte), hospedagem e carro local opcionais, e objetivo da viagem. Cada pedido vira uma `requisitions` com `module = 'M2'`, status inicial `GESTOR`, e **três tipos de item** possíveis em `requisition_items` (`voo`, `hotel`, `carro`) que serão cotados e aprovados **por item** nas etapas V2 e V3. 🟢

A urgência é **calculada**, não escolhida: viagem com menos de 5 dias de antecedência vira `URGENT` e exige justificativa extra. 🟢

## Responsabilidades

- Wizard em 4 passos: **Roteiro → Hospedagem → Objetivo → Revisão**. 🟢 (`trips.tsx:113`)
- Coletar 1..N viajantes com nome completo, tipo e número de documento e **foto do documento**. 🟢
- Calcular duração, antecedência e urgência automaticamente. 🟢
- Gravar `module_data` em `requisitions` e criar os `requisition_items` (`voo` sempre; `hotel` e `carro` condicionais). 🟢
- Gravar o evento `REQUISITION_CREATED` em `audit_logs` a partir da própria rota. 🟢
- Permitir **editar** um ticket reaberto e **duplicar** um existente (sem copiar datas). 🟢
- Notificar VP Click (`V1`) e WhatsApp (`LIDER_CIENCIA`), mais `GESTOR_URGENT` quando a viagem é urgente. 🟢
- Persistir rascunho do wizard em `sessionStorage` (`vpreq_m2`), sem as fotos. 🟢

## Regras de Negócio

- **RN-01** — Toda requisição M2 nasce com `status = 'GESTOR'`. 🟢 (`trips.tsx:620`)
- **RN-02** — A urgência é derivada, nunca informada pelo usuário: sem antecedência mínima (`< 5` dias entre hoje e a partida) → `URGENT`; senão duração `> 7` dias → `HIGH`; senão `MEDIUM`. `LOW` não é gerado por M2. 🟢 (`trips.tsx:561`)
- **RN-03** — Antecedência = `differenceInCalendarDays(partida, hoje)`. `>= 5` é antecedência adequada. Sem data de partida, considera-se adequada. 🟢 (`trips.tsx:183-186`)
- **RN-04** — Duração = `differenceInCalendarDays(retorno, partida)`. Ida e volta no mesmo dia dá `0` e é aceita (a UI mostra "ida e volta no mesmo dia"). 🟢 (`trips.tsx:178`, `:1008`)
- **RN-05** — Com menos de 5 dias de antecedência, é obrigatória uma **justificativa de urgência** com no mínimo 50 caracteres (máx. 500). 🟢 (`trips.tsx:515`, `:1211`)
- **RN-06** — Cada viajante exige: nome completo (pelo menos 2 palavras), número do documento e foto do documento (arquivo novo **ou** caminho já existente). 🟢 (`trips.tsx:77`, `:454-465`)
- **RN-06a** — 🔴 A obrigatoriedade da foto vale **só ao clicar "Próximo" no passo 1**. `handleSubmit` chama `validateStep()` apenas para o passo atual, e o passo 4 (Revisão) não tem checagem. O rascunho em `sessionStorage` restaura o `step` salvo mas **não restaura os arquivos de foto**. Se o usuário recarregar a página na Revisão, pode enviar viajante sem `doc_photo_path`. Derivado da leitura do código, **não reproduzido**. 🟡 (`trips.tsx:243`, `:244-251`, `:533`)
- **RN-06b** — O rótulo da foto diz "máx. 5 MB", mas não há checagem de tamanho no código da rota; só `accept="image/*"`. 🟢 (`trips.tsx:858`, `:902`)
- **RN-07** — Tipo de documento: `CPF`, `RG` ou `CNH`. 🟢 (`trips.tsx:60`)
- **RN-08** — Origem, destino, data de partida, data de retorno e meio de transporte são obrigatórios. 🟢 (`trips.tsx:467-490`)
- **RN-09** — Retorno não pode ser anterior à partida. 🟢 (`trips.tsx:483`)
- **RN-10** — Meios de transporte: `AVIAO`, `CARRO_EMPRESA`, `CARRO_PROPRIO`, `ONIBUS`. 🟢 (`trips.tsx:81`)
- **RN-11** — Campos de voo (`flight_class`, `flight_time_preference`, `flight_baggage`) só são gravados quando o transporte é `AVIAO`; senão vão como `null`. 🟢 (`trips.tsx:571-573`)
- **RN-12** — Hotel: se `needs_hotel`, as noites devem ser inteiro `> 0`. Carro local: se `needs_local_car`, os dias devem ser inteiro `> 0`. 🟢 (`trips.tsx:493-500`)
- **RN-13** — `car_rental_days` só é gravado se `needs_local_car`. Já `hotel_nights` é gravado sempre que houver valor digitado, **mesmo com `needs_hotel` desligado**. 🟢 (`trips.tsx:575-577`) 🟡 Pode deixar `hotel_nights` órfão no JSON; sem efeito conhecido.
- **RN-14** — Objetivo: ao menos um entre `OBRA`, `CURSO`, `VISITA_CLIENTE`, `WORKSHOP`, `EVENTO_FEIRA`. 🟢 (`trips.tsx:88`, `:503`)
- **RN-15** — Se `OBRA` está entre os objetivos, o número do projeto é obrigatório; senão `project_number = null`. 🟢 (`trips.tsx:507`, `:579`)
- **RN-16** — Justificativa: mínimo 20, máximo 500 caracteres. 🟢 (`trips.tsx:511`, `:1206`)
- **RN-17** — Título: `"Viagem <origem> → <destino>"`. A `description` recebe a justificativa. 🟢 (`trips.tsx:610-611`)
- **RN-18** — `desired_date` = data de partida (`YYYY-MM-DD`). 🟢 (`trips.tsx:614`)
- **RN-19** — Itens criados: sempre `voo` (`sort_order 0`); `hotel` (1) se `needs_hotel`; `carro` (2) se `needs_local_car`. Falha ao inserir itens só avisa no console. 🟢 (`trips.tsx:635-647`)
- **RN-20** — A foto de viajante é **obrigatória** e o upload **bloqueia** o envio: erro de upload lança exceção e aborta. (Em M1 a foto é opcional e tolerante a falha.) 🟢 (`trips.tsx:548`)
- **RN-21** — Se a viagem é urgente (`URGENT`), dispara também `GESTOR_URGENT` ao aprovador designado, para evitar atraso de abertura da fila. 🟢 (`trips.tsx:679-693`)
- **RN-22** — Duplicar copia roteiro, viajantes, hospedagem e objetivo, mas **não copia as datas** (um ticket antigo pode ter datas passadas). As fotos dos documentos são reaproveitadas pelo caminho. 🟢 (`trips.tsx:309-314`, `:337-351`)
- **RN-23** — Editar usa `updateRequisition` (servidor): incrementa `edition`, regra de reabertura para `ABERTO`. Para M2 **não há sincronização de itens** em `requisition_items` na edição (o bloco de sincronia é só para M1). 🟢 (`api.ts:62`)
- **RN-24** — Na edição, `urgency` é recalculada pela mesma regra e enviada. 🟢 (`trips.tsx:561`, `:589`)

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Cadastrar 1..N viajantes (adicionar, remover) com nome completo, documento e foto | Must | RN-06 e RN-07; remover libera o preview da foto |
| RF-02 | Informar origem, destino, datas e meio de transporte | Must | RN-08, RN-09 e RN-10 |
| RF-03 | Calcular e exibir a duração e o alerta "menos de 5 dias de antecedência" | Must | Alerta aparece quando antecedência `< 5` |
| RF-04 | Configurar o voo (classe, preferência de horário, bagagem) quando `AVIAO` | Should | Valores padrão `ECONOMICA` e `QUALQUER`; só gravados para avião |
| RF-05 | Pedir hotel (noites) e carro local (dias) | Should | RN-12; cria os itens `hotel` e `carro` |
| RF-06 | Selecionar objetivos e, se `OBRA`, o número do projeto | Must | RN-14 e RN-15 |
| RF-07 | Justificativa e, se urgente, justificativa de urgência | Must | RN-05 e RN-16 |
| RF-08 | Criar a requisição M2 com status `GESTOR` e urgência calculada | Must | Linha em `requisitions`, `module = M2`, RN-02 |
| RF-09 | Criar `requisition_items` (`voo`, `hotel`, `carro`) | Must | RN-19 |
| RF-10 | Gravar `REQUISITION_CREATED` em `audit_logs` | Must | Evento com `new_status = GESTOR` e `details { module, urgency }` |
| RF-11 | Notificar VP Click `V1` e WhatsApp `LIDER_CIENCIA`; `GESTOR_URGENT` se urgente | Should | Falha de notificação não desfaz a criação |
| RF-12 | Editar ticket reaberto com ordinal da edição | Must | `edition` sobe; vai para `/logs` |
| RF-13 | Duplicar ticket sem copiar datas | Should | RN-22 |
| RF-14 | Salvar e restaurar rascunho (sem fotos) | Could | Reabrir restaura os passos e os campos |
| RF-15 | Listar as últimas 20 requisições M2 | Must | `loadTickets` com `limit(20)` ordenado por criação |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Segurança | Criação via `supabaseBrowser` (sessão do usuário, RLS) | `trips.tsx:608` | 🟢 |
| Segurança / LGPD | Dados pessoais sensíveis (nome, número de CPF/RG/CNH e **foto do documento**) ficam em `module_data` (JSONB) e no bucket `travel-docs`. A política de acesso a esse bucket não foi verificada. | `trips.tsx:544-557` | 🔴 |
| Segurança | A edição usa server function com service-role e sem token de sessão (mesma lacuna do M1) | `api.ts:12-27` | 🔴 |
| Integridade | Itens e auditoria são gravados em chamadas separadas, sem transação: falha só gera `console.warn` | `trips.tsx:647`, `:657` | 🟢 |
| Resiliência | Notificações fire-and-forget (`.catch(console.warn)`) | `trips.tsx:661-693` | 🟢 |
| Usabilidade | Rascunho em `sessionStorage`, restauração dos campos, erro por campo (`stepAttempted`) | `trips.tsx:236-276`, `:357-411` | 🟢 |
| Paginação | A listagem traz só as 20 mais recentes, sem paginação nem filtro por solicitante (a RLS é que restringe) | `trips.tsx:223` | 🟡 |

> Inferido a partir do código. Validar com a equipe de operações.

## Critérios de Aceitação

```gherkin
Cenário: Viagem com antecedência adequada
  Dado um viajante com nome completo, CPF e foto do documento
  E origem, destino, partida daqui a 10 dias, retorno 3 dias depois e transporte "Avião"
  E objetivo "Curso" e justificativa de 20+ caracteres
  Quando o usuário envia
  Então é criada uma requisição M2 com status "GESTOR" e urgência "MEDIUM"
  E é criado o item "voo"
  E é gravado o evento REQUISITION_CREATED

Cenário: Viagem longa
  Dado uma viagem com mais de 7 dias de duração e antecedência de 5+ dias
  Quando o usuário envia
  Então a urgência é "HIGH"

Cenário: Viagem com pouca antecedência
  Dado uma partida daqui a 3 dias
  Quando o usuário avança para o passo "Objetivo"
  Então o formulário exige justificativa de urgência de 50+ caracteres
  E, ao enviar, a urgência é "URGENT"
  E é disparada a notificação GESTOR_URGENT

Cenário: Hotel e carro
  Dado needs_hotel com 2 noites e needs_local_car com 3 dias
  Quando o usuário envia
  Então são criados os itens "voo", "hotel" e "carro"

Cenário: Obra sem número de projeto
  Dado o objetivo "Obra" e o número do projeto vazio
  Quando o usuário tenta avançar
  Então vê "Informe o número do projeto para viagens a obra." e não avança

Cenário: Viajante sem foto de documento
  Dado um viajante sem arquivo e sem foto já salva
  Quando o usuário tenta avançar do roteiro
  Então vê "Viajante: foto do documento é obrigatória."

Cenário: Retorno antes da partida
  Dado retorno anterior à partida
  Quando o usuário avança
  Então vê "Data de retorno não pode ser anterior à partida."

Cenário: Falha no upload da foto
  Dado que o upload da foto do documento falha
  Quando o usuário envia
  Então nada é criado e o usuário vê o erro "Foto do viajante N: ..."

Cenário: Duplicar viagem
  Dado um ticket M2 existente
  Quando o usuário duplica
  Então roteiro, viajantes e objetivo são copiados e as datas ficam em branco
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Criar M2 `GESTOR` com urgência calculada | Must | Entrada do fluxo de viagens |
| Viajantes com documento e foto | Must | Exigência dura de validação |
| Criação dos itens `voo`/`hotel`/`carro` | Must | Base da cotação e da aprovação por item |
| Justificativa de urgência `< 5` dias | Must | Regra de negócio sem alternativa |
| `GESTOR_URGENT` | Should | Mitiga atraso recorrente, não bloqueia |
| Config. de voo, hotel e carro | Should | Opcionais |
| Duplicar e editar | Should / Must | Edição é o único reenvio após devolução |
| Rascunho | Could | Conveniência |

> Prioridade inferida por posição na cadeia e pelas regras explícitas no código. 🟡

## Lacunas (🔴) para validação humana

1. **Proteção dos documentos pessoais:** quem lê o bucket `travel-docs` e o JSON de viajantes? Há RLS no storage? Há política de retenção (LGPD)?
2. **Autorização da edição:** igual à unit M1 (`updateRequisition` sem token).
3. **Edição de M2 e `requisition_items`:** se o ticket voltar à Cotação com `hotel`/`carro` marcados ou desmarcados na edição, os itens não são recriados nem removidos. Isso é intencional? 🟡
4. **`LOW`:** M2 nunca gera `LOW`. É decisão de produto ou omissão?
5. **Regra dos 5 dias:** usa a data do navegador do usuário (`new Date()`), não a do servidor. Confirmar se é aceitável.
6. **Foto obrigatória e rascunho (RN-06a):** confirmar em teste manual se recarregar na Revisão permite enviar sem foto, e se isso é aceitável.
7. **Limite de 5 MB (RN-06b):** a regra existe só no texto da tela. Definir se deve ser imposta (e no bucket).
8. **Cobertura:** o render (`trips.tsx:700-1377`) foi lido por amostragem, mas o passo "Revisão" e o `Stepper` (`components/ui/stepper.tsx`) foram lidos. Resta sem leitura o miolo dos passos 2 e 3 (campos de voo, hotel e objetivo).
9. **Testes:** não encontrei teste de rota para M2 em `src/routes/__tests__`. 🔴

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `src/routes/trips.tsx` | `TripsPage`, `validateStep`, `handleSubmit`, `loadTickets`, efeito de edição/duplicação, rascunho | 🟢 |
| `src/routes/trips.tsx` | Render dos passos 1 a 3 (`:700-1377`) | 🟡 |
| `src/features/requisitions/client.ts` | `updateRequisitionClient` | 🟢 |
| `src/features/requisitions/api.ts` | `updateRequisition` | 🟢 |
| `src/lib/utils.ts` | `parseLocalDate` | 🟡 (não lido) |
| `src/lib/audit-actions.ts` | `REQUISITION_CREATED` | 🟢 |

## Decisões da Revisão (2026-11-29)

> Respostas do usuário à Revisão (`questions.md`). Registradas aqui; o código não foi alterado.

- **P8 — Corrigir.** M2 já dispara `GESTOR_URGENT`; esse comportamento é a referência para estender a M3 e M4.
