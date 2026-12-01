# gestor-departamento

> Spec `requirements.md` da unit **Gestor de Departamento** (etapa `GESTOR`, "Ciência do Gestor": quem decide, a fila do gestor, a visão de admin "Aguardando Gestor", aprovar e reprovar).
> Fontes lidas: `src/features/gestor/api.ts` (311 linhas) e `client.ts` (44), por inteiro; `src/routes/approval.tsx` (`GestorSection` `:132-408`, `AguardandoGestorSection` `:410-570`, uso em `:681-774` e `:1085-1135`); `src/lib/server-auth.ts::verifyAccessToken`; `whatsapp/server.ts:141-160` e `vpclick/server.ts:150-172` (cópias da regra de quem decide).
> Fora do escopo (outras units): designar aprovador e gestores (`administracao`), a aprovação financeira por alçada (`aprovacao`), o envio das mensagens (`whatsapp-sla-links-rapidos`, `vpclick`), o aviso de SLA da etapa e a edição de requisição reprovada (`requisicoes-*`, `movimentacoes`).
> Legenda: 🟢 confirmado no código · 🟡 inferido · 🔴 lacuna. Números de linha aproximados.

## Visão Geral

Toda requisição nasce em `GESTOR`. Antes de ir à cotação, alguém precisa dar **ciência** (aprovar) ou **reprovar**. Essa pessoa é o **aprovador designado** do solicitante (`requisitions.approver_id`, carimbado na criação) ou, **quando não há aprovador designado**, um **gestor do departamento** do solicitante. O `admin` pode decidir qualquer uma. 🟢 (`api.ts:202-235`)

A unit entrega duas telas dentro de `/approval`: a **Ciência do Gestor** (fila de quem decide) e **Aguardando Gestor** (visão só do `admin`, com todas as requisições paradas e o nome de quem deve decidir). A decisão é uma server function com chave de serviço: aprovar leva a `ABERTO` (cotação); reprovar leva a `REJEITADO`. 🟢

A aprovação financeira por alçada é **outra etapa** (V3) e vem depois da cotação. 🟢 (texto da tela, `approval.tsx:268-271`)

## Responsabilidades

- Dizer se o usuário logado é "gestor" (gerencia departamento ou é aprovador designado de alguém), para liberar o acesso a `/approval`. 🟢
- Listar a fila de requisições em `GESTOR` que cabem ao usuário. 🟢
- Listar, para o `admin`, todas as requisições em `GESTOR` com o nome de quem deve decidir. 🟢
- Verificar, no servidor, se o usuário pode decidir a requisição. 🟢
- Aprovar (`GESTOR` → `ABERTO`) e reprovar (`GESTOR` → `REJEITADO`) com registro em `audit_logs`. 🟢
- Disparar os avisos da decisão (VP Click e WhatsApp), sem bloquear a decisão. 🟢

## Regras de Negócio

### Quem decide

- **RN-01** — `assertCanDecide` libera a decisão, nesta ordem: (1) `approver_id` da requisição igual ao usuário; (2) usuário com papel `admin`; (3) requisição **sem** `approver_id`, com departamento preenchido, e usuário com linha em `department_managers` para **esse** departamento (igualdade exata). Fora disso: "Apenas o aprovador designado deste colaborador pode decidir esta requisição." 🟢 (`api.ts:220-234`)
- **RN-02** — **Aprovador designado tem precedência sobre o gestor:** se a requisição tem `approver_id`, o gestor do departamento **não** pode decidir (só o designado e o `admin`). O papel `aprovador` não é exigido de quem é o designado. 🟢 (`api.ts:220`, `:227`)
- **RN-03** — Antes de tudo, a requisição precisa existir ("Requisição não encontrada.") e estar em `GESTOR` ("Esta requisição não está mais aguardando ciência do gestor."). 🟢 (`api.ts:215-218`)
- **RN-04** — O `id` de quem decide vem **do token verificado** (`verifyAccessToken`), nunca do corpo; já o **nome** gravado na auditoria (`gestorName`) vem do corpo, enviado pela tela (`profile.full_name`, senão o e-mail, senão "Gestor"). 🟢 (`api.ts:247`, `:266`; `approval.tsx:1093`)
- **RN-05** — **Nada impede decidir a própria requisição:** quem é o aprovador designado de si mesmo, o `admin` ou o gestor do departamento que cria uma requisição no próprio departamento (sem aprovador) passa pela verificação. 🟡 (nenhuma comparação com `requester_profile_id` em `api.ts`; a possibilidade de o aprovador ser o próprio colaborador vem de `administracao` RN-14)
- **RN-06** — A mesma regra de "quem deve decidir" existe em **três** lugares: `assertCanDecide` (decisão e fila), `resolveLiderUserIds` (WhatsApp) e `resolveGestorUserIds` (VP Click). As duas últimas só devolvem **quem avisar** (aprovador designado, senão gestores do departamento) e **não** incluem o `admin`. 🟢 (`whatsapp/server.ts:141-160`, `vpclick/server.ts:157-172`)

### Escopo e acesso à tela

- **RN-07** — `getManagerScope` devolve os departamentos que o usuário gerencia e se ele é aprovador designado de **pelo menos um** colaborador (`profiles.approver_id = usuário`, `limit 1`). A tela considera "gestor" quem tem departamento **ou** é aprovador de alguém. 🟢 (`api.ts:67-81`, `approval.tsx:769`)
- **RN-08** — `/approval` abre para `admin`, `aprovador` **ou** gestor (`canAccess`); sem nenhum dos três cai no `AccessGuard` ("aprovador"). Se a consulta de escopo falhar, o erro é engolido e o usuário é tratado como **não gestor**. 🟢 (`approval.tsx:766-774`, `:1085-1091`)
- **RN-09** — A seção "Ciência do Gestor" só aparece para quem é gestor (`isGestor`); a "Aguardando Gestor" só para `admin`. Um `admin` que também é gestor vê as duas, e as duas listas podem mostrar a mesma requisição. 🟢 (`approval.tsx:1111-1126`)

### Fila do gestor

- **RN-10** — A fila traz requisições em `GESTOR` em que `approver_id` é o usuário **ou** (`approver_id` nulo **e** `requester_department` está entre os departamentos que ele gerencia), da mais antiga para a mais nova. Sem departamento gerenciado, só entra o primeiro critério. 🟢 (`api.ts:94-102`)
- **RN-11** — A lista de departamentos vai no filtro entre aspas, com as aspas duplas do nome **removidas**; um departamento que contenha `"` deixa de casar com o texto gravado. 🟡 (`api.ts:96`)
- **RN-12** — Cada item mostra ticket, módulo, título, justificativa, solicitante, departamento ("—" se vazio), urgência, data (`pt-BR`) e, **só no M1**, os itens com código, nome e quantidade. Preço e fornecedor não aparecem (não existem antes da cotação). 🟢 (`api.ts:104-126`, `approval.tsx:339-376`)
- **RN-13** — A fila carrega ao obter o usuário; **erro de carga não é tratado** (a promessa não tem `catch`: a seção nunca fica `loaded` e simplesmente não aparece). Sem itens: "Nenhuma requisição aguardando sua ciência." 🟡 (`approval.tsx:151-156`, `:308-314`)
- **RN-14** — **Link do WhatsApp (`?req=`)**: depois da carga, se a requisição estiver na fila, abre direto o diálogo de ciência; avisa a tela se achou ou não. Só trata uma vez. 🟢 (`approval.tsx:160-171`)

### Visão de admin ("Aguardando Gestor")

- **RN-15** — Só o `admin` (verificação no servidor: "Apenas administradores podem ver esta lista."). Traz **todas** as requisições em `GESTOR`, mais antigas primeiro, com `pendingManagerNames`: o nome do aprovador designado, ou os nomes dos gestores do departamento, ou "Nenhum gestor designado". 🟢 (`api.ts:132-200`)
- **RN-16** — Nome exibido: `full_name`, senão e-mail, senão "—". A tela mostra "Falta aprovação: Gestor <nomes>". 🟢 (`api.ts:160-162`, `approval.tsx:547`)
- **RN-17** — O `admin` pode aprovar e reprovar por essa lista, com os mesmos avisos da fila do gestor. 🟢 (`approval.tsx:436-500`)

### Aprovar

- **RN-18** — Dar ciência exige só a verificação (RN-01 a RN-03). Observações são opcionais, até **500** caracteres. 🟢 (`api.ts:243`)
- **RN-19** — Grava `status = ABERTO` e uma linha em `audit_logs`: `GESTOR_APPROVED`, `old_status = GESTOR`, `new_status = ABERTO`, `actor_name = gestorName`, `details = { notes }`. 🟢 (`api.ts:250-270`)
- **RN-20** — Depois da decisão, a **tela** (não o servidor) avisa, sem esperar e com falha só em `console.warn`: VP Click `GESTOR_APPROVED`; WhatsApp `COMPRADOR_COTAR` (para os cotadores) e `REQUISITANTE_CIENCIA_OK` (para o solicitante, com `requesterId`). Em seguida fecha o diálogo e recarrega a fila. Mensagem: "Ciência confirmada — requisição encaminhada para cotação." 🟢 (`approval.tsx:182-218`)

### Reprovar

- **RN-21** — Exige justificativa: a tela recusa texto em branco ("Informe uma justificativa para reprovar."); o servidor exige de 1 a **500** caracteres. 🟢 (`approval.tsx:221-224`, `api.ts:281`)
- **RN-22** — Grava `status = REJEITADO` e `audit_logs` com `GESTOR_REJECTED`, `old_status = GESTOR`, `new_status = REJEITADO`, `details = { reason }`. 🟢 (`api.ts:288-308`)
- **RN-23** — Avisos: VP Click `GESTOR_REJECTED`; WhatsApp `REQUISITANTE_REPROVADO_GESTOR` com `rejectionReason` e `requesterId`. 🟢 (`approval.tsx:228-254`)
- **RN-24** — Uma requisição reprovada pelo gestor (`GESTOR_REJECTED`) **não volta** pela edição do solicitante: só reabre quem foi devolvida pela cotação ou reprovada na aprovação. 🟢 (análise anterior, `code-analysis.md`, linha da transição `REJEITADO` → `ABERTO`; regra vive em `movimentacoes`/`requisitions`)

### Escrita e integridade

- **RN-25** — A decisão são **duas escritas independentes** pela chave de serviço (`PATCH` do status e `INSERT` da auditoria), sem transação. O `PATCH` filtra só por `id` (não repete `status = GESTOR`) e o resultado **não é conferido**. 🟢 (`api.ts:250-270`)
- **RN-26** — Entre a verificação (RN-03) e o `PATCH` há uma janela: duas decisões simultâneas (por exemplo, o designado e o `admin`) passam as duas, e a última escrita vence, com **duas** linhas de auditoria. 🟡 (decorre do código; não executado)
- **RN-27** — Se o `INSERT` da auditoria falhar, a requisição já mudou de status e fica **sem** registro; o erro volta à tela como falha, e os avisos não são disparados. 🟢 (`api.ts:256-270`; `supabaseRest` lança em resposta HTTP não OK, `supabase-rest.ts:50-52`)
- **RN-28** — As funções usam a chave de serviço (ignoram RLS), mas **sempre** verificam o token; as chamadas pelo navegador passam por `getAccessToken` (sem sessão: "Sessão expirada. Faça login novamente."). O token vai no corpo de um `POST`, não na URL. 🟢 (`api.ts:64-66`, `client.ts`)
- **RN-29** — O `audit_logs.actor_id` não é enviado nas duas gravações; a identidade na auditoria depende de `actor_name` (vindo do navegador). O gatilho `audit_logs_set_actor` preenche `actor_id` com `auth.uid()`, que é nulo numa chamada com chave de serviço; logo `actor_id` fica **nulo**. 🟢 (`api.ts:259-269`; `002:126-151`)

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Informar se o usuário é gestor (departamentos e aprovador de alguém) | Must | RN-07, RN-08 |
| RF-02 | Listar a fila de requisições em `GESTOR` do usuário | Must | RN-10 a RN-14 |
| RF-03 | Verificar no servidor quem pode decidir | Must | RN-01 a RN-04 |
| RF-04 | Dar ciência (`GESTOR` → `ABERTO`) com auditoria | Must | RN-18 a RN-20 |
| RF-05 | Reprovar com justificativa (`GESTOR` → `REJEITADO`) com auditoria | Must | RN-21 a RN-23 |
| RF-06 | Avisar cotadores e solicitante após a decisão | Should | RN-20, RN-23 |
| RF-07 | Dar ao `admin` a visão de todas as requisições paradas em `GESTOR` | Should | RN-15 a RN-17 |
| RF-08 | Abrir a requisição direto pelo link do WhatsApp | Could | RN-14 |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Segurança | Toda server function da unit valida o token; a decisão confere papel ou vínculo no servidor | `api.ts:70`, `:88`, `:135`, `:247`, `:285` | 🟢 |
| Segurança | Token no corpo do `POST`, para não vazar em logs de URL | `api.ts:64-66` | 🟢 |
| Segurança | `gestorName` não é verificado: o nome na auditoria é o que o navegador enviar | `api.ts:242`, `:266` | 🟢 |
| Segurança | Entradas validadas com `zod` (UUID da requisição, tamanhos de texto) | `api.ts:238-244`, `:276-282` | 🟢 |
| Integridade | Decisão sem transação, sem condição de status no `PATCH` e sem checar linhas afetadas | `api.ts:250-270` | 🟢 |
| Auditoria | Toda decisão gera `GESTOR_APPROVED` ou `GESTOR_REJECTED` com status anterior e novo | `api.ts:256-308` | 🟢 |
| Disponibilidade | Avisos são best-effort: falha só em `console.warn` | `approval.tsx:182-254` | 🟢 |
| Desempenho | Fila e visão de admin sem paginação e sem limite; `admin` busca todos os perfis dos IDs de uma vez | `api.ts:101`, `:140`, `:155-159` | 🟢 |
| Usabilidade | Link do WhatsApp abre o diálogo de ciência direto | `approval.tsx:160-171` | 🟢 |
| Testabilidade | Nenhum teste da unit | busca em `__tests__` (só um teste de contrato do status inicial em `m1-products.test.tsx`) | 🟢 |

> Inferido a partir do código. Validar com a gestão e com a TI.

## Critérios de Aceitação

```gherkin
Cenário: Aprovador designado dá ciência
  Dado uma requisição em "GESTOR" com aprovador designado
  Quando o aprovador designado confirma "Dar Ciência"
  Então o status passa a "ABERTO"
  E "audit_logs" recebe "GESTOR_APPROVED"
  E aparece "Ciência confirmada — requisição encaminhada para cotação."

Cenário: Gestor do departamento sem aprovador designado
  Dado uma requisição em "GESTOR" sem aprovador designado
  E o usuário é gestor do departamento do solicitante
  Quando o usuário dá ciência
  Então a decisão é aceita

Cenário: Gestor do departamento com aprovador designado
  Dado uma requisição em "GESTOR" com aprovador designado
  E o usuário é só gestor do departamento
  Quando tenta decidir
  Então vê "Apenas o aprovador designado deste colaborador pode decidir esta requisição."

Cenário: Administrador decide qualquer requisição
  Dado um usuário com o papel "admin"
  Quando decide uma requisição em "GESTOR" de qualquer departamento
  Então a decisão é aceita

Cenário: Departamento escrito de outro jeito
  Dado o departamento do solicitante "Logistica" e o gestor designado em "Logística"
  Quando a requisição entra em "GESTOR" sem aprovador designado
  Então ela não aparece na fila do gestor

Cenário: Reprovar com justificativa
  Dado uma requisição em "GESTOR" e uma justificativa preenchida
  Quando o decisor reprova
  Então o status passa a "REJEITADO"
  E "audit_logs" recebe "GESTOR_REJECTED" com o motivo
  E o solicitante é avisado pelo WhatsApp

Cenário: Reprovar sem justificativa
  Dado o campo de justificativa em branco
  Quando o decisor clica em "Reprovar"
  Então vê "Informe uma justificativa para reprovar."
  E nada é gravado

Cenário: Requisição que já saiu da etapa
  Dado uma requisição que já está em "ABERTO"
  Quando o decisor tenta dar ciência
  Então vê "Esta requisição não está mais aguardando ciência do gestor."

Cenário: Usuário sem vínculo
  Dado um usuário comum, sem papel e sem vínculo com a requisição
  Quando chama a decisão
  Então é recusado com "Apenas o aprovador designado deste colaborador pode decidir esta requisição."

Cenário: Visão de admin
  Dado requisições paradas em "GESTOR"
  Quando o admin abre "Aguardando Gestor"
  Então vê "Falta aprovação: Gestor <nome>" em cada uma
  E "Nenhum gestor designado" quando não há ninguém

Cenário: Visão de admin negada
  Dado um usuário sem o papel "admin"
  Quando chama a lista de pendências
  Então vê "Apenas administradores podem ver esta lista."

Cenário: Link do WhatsApp
  Dado o endereço "/approval?req=<id>" de uma requisição da fila do gestor
  Quando a fila termina de carregar
  Então o diálogo de ciência abre para essa requisição
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Verificação de quem decide, aprovar e reprovar com auditoria | Must | Porta de entrada de todo o fluxo; sem ela nada vai à cotação |
| Fila do gestor e escopo de gestor | Must | Único caminho de tela para decidir |
| Avisos pós-decisão | Should | Há alternativa (consulta manual), falha não bloqueia |
| Visão "Aguardando Gestor" do admin | Should | Resolve gargalos, mas não é caminho obrigatório |
| Link do WhatsApp abrindo o diálogo | Could | Atalho de usabilidade |
| Restringir a decisão da própria requisição | Won't (hoje) | Não existe no código; ver lacuna 2 |

> Prioridade inferida por posição no fluxo e por regras explícitas no código. 🟡

## Lacunas (🔴) para validação humana

1. **Decisão em duas escritas sem trava (RN-25, RN-26, RN-27):** o `PATCH` não confere `status = GESTOR` nem as linhas afetadas, e não há transação com a auditoria. Duas decisões simultâneas ou uma falha de auditoria deixam o estado e o registro divergentes. Isso é aceito?
2. **Segregação de funções (RN-05):** o solicitante pode decidir a própria requisição quando é seu aprovador designado, `admin` ou gestor do departamento. Deve haver bloqueio?
3. **Nome na auditoria vem do navegador (RN-04, RN-29):** `gestorName` não é verificado e `actor_id` não é gravado; quem decidiu não é provado no registro. Gravar o ator pelo token?
4. **Departamento como texto (RN-01, RN-10, RN-11):** variação de digitação ou aspas no nome tira a requisição da fila do gestor e o impede de decidir; sem aprovador nem gestor casando, só o `admin` decide ("Nenhum gestor designado" na visão de admin).
5. **Aprovador ausente ou inativo:** não se verifica se o aprovador designado está ativo ou tem número de WhatsApp; a requisição pode ficar parada até o `admin` agir (a unit só oferece a visão, sem aviso automático além do SLA).
6. **Regra em três cópias (RN-06):** `assertCanDecide`, `resolveLiderUserIds` e `resolveGestorUserIds` precisam andar juntas; os avisos não incluem o `admin`, que pode decidir sem ter sido avisado.
7. **Erros de carga engolidos (RN-08, RN-13):** falha no escopo trata o usuário como não gestor (pode perder o acesso sem aviso); falha na fila esconde a seção.
8. **Avisos disparados pela tela (RN-20, RN-23):** se o navegador fechar logo após a decisão, o status muda e os avisos não saem; não há reenvio.
9. **Reprovação do gestor é definitiva (RN-24):** só um novo pedido resolve; há intenção de permitir correção e reenvio como nas outras reprovações?
10. **Sem paginação nem limite (NFR):** a visão de admin e a fila carregam tudo.
11. **Testes:** nenhum para `api.ts`, `client.ts` nem para as duas seções de `approval.tsx`.
12. **Cobertura:** o gatilho `audit_logs_set_actor` e o comportamento de erro de `supabaseRest` foram conferidos depois (RN-27, RN-29); não li a parte de `approval.tsx` fora das seções do gestor; a migração que criou o valor `GESTOR` no enum continua ausente (L1 do `code-analysis.md`).

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `src/features/gestor/api.ts` | `getManagerScope`, `listGestorQueue`, `listAllGestorPending`, `assertIsAdmin`, `assertCanDecide`, `gestorApprove`, `gestorReject` | 🟢 |
| `src/features/gestor/client.ts` | `getManagerScopeClient`, `listGestorQueueClient`, `listAllGestorPendingClient`, `gestorApproveClient`, `gestorRejectClient` | 🟢 |
| `src/routes/approval.tsx` | `GestorSection`, `AguardandoGestorSection`, uso de `getManagerScopeClient`, `canAccess` | 🟢 (só os trechos do gestor) |
| `src/lib/server-auth.ts` | `verifyAccessToken` | 🟢 |
| `src/features/whatsapp/server.ts` | `resolveLiderUserIds` (cópia da regra) | 🟡 |
| `src/features/vpclick/server.ts` | `resolveGestorUserIds` (cópia da regra) | 🟡 |

## Decisões da Revisão (2026-11-29)

> Respostas do usuário à Revisão (`questions.md`). Registradas aqui; o código não foi alterado.

- **P5 — Intencional.** A decisão do gestor em duas gravações sem transação foi aceita (risco aceito).
