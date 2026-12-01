# Domínio — VPRequisições

> Detetive · Fontes: código (Arqueólogo), 329 commits (2025-01 → 2026-11-11), 19 relatórios em `docs/reports/`, `CHANGELOG.md`
> 🟢 CONFIRMADO · 🟡 INFERIDO · 🔴 LACUNA

## 1. Glossário

| Termo | Significado | Fonte |
|---|---|---|
| **Requisição / Ticket** | Pedido interno de compra/serviço. Número `M#-NNNNNN` (módulo + sequência de 6 dígitos) | 🟢 `generate_ticket_number` |
| **Módulo M1–M6** | Tipo do pedido: Produtos, Viagens, Serviços, Manutenção, Frete, Locação | 🟢 |
| **M7 — Quadro de Comando** | Especificação técnica de painel de elevador preenchida **pelo cliente** via link; fluxo separado | 🟢 |
| **V1…V5** | Etapas: V1 Requisição, V2 Cotação, V3 Aprovação, V4 Compra, V5 Recebimento | 🟢 |
| **Gestor / Ciência** | Etapa `GESTOR`: o gestor do solicitante **toma ciência**, não aprova financeiramente ("Gestor dá Ciência, não Aprovação", commit 1f1576f) | 🟢 |
| **Aprovador designado** | `profiles.approver_id`; carimbado na requisição no momento da criação | 🟢 |
| **Gestor de departamento** | `department_managers`; só decide se o solicitante **não** tem aprovador designado | 🟢 |
| **Cotador** | Papel que faz a cotação (V2); separado de `comprador` para parametrizar o aviso de WhatsApp (commit 77eaf4e) | 🟢 |
| **Comprador** | Papel que cota, compra (V4) e corrige preços | 🟢 |
| **Aprovador / Alçada (tier)** | Quem decide financeiramente (V3), por faixa de valor: Nível 1, 2 ou 3 | 🟢 |
| **Almoxarife / Expedição** | Almoxarife registra o recebimento (V5); `expedicao` recebe o WhatsApp de chegada de produto | 🟢 |
| **Edição (1ª, 2ª…)** | Contador `requisitions.edition`; cada edição o incrementa | 🟢 |
| **Devolver por falta de informação** | Comprador devolve na Cotação; ticket vai a REJEITADO e o solicitante pode editar e reenviar | 🟢 |
| **Multi-vencedor / cotação fracionada** | M1 multi-itens: cada item pode ter vencedor diferente (até 3 fornecedores por item) | 🟢 |
| **Recebimento por item** | M1: cada item é marcado recebido separadamente (`received_at`) | 🟢 |
| **Revenda / Consumo / Estoque** | `request_kind` do M1; "Estoque" repõe estoque Omie | 🟢 |
| **VPCON / VPER / VPP** | Códigos de produto do Omie (ex.: `VPER-1064n`, `VPP-1477`); `VPCON` opcional em Uso e Consumo | 🟡 |
| **Obra / Número da Obra** | Projeto de instalação de elevadores; obrigatório em M2/M5/M6 quando aplicável | 🟢 |
| **ART** | Anotação de Responsabilidade Técnica (M6 locação) | 🟡 |
| **Munck** | Caminhão com guindaste (M5 frete) | 🟡 |
| **Central de Eventos** | Serviço do portal `vpsistema` que recebe eventos assinados | 🟢 |
| **Monitor SLA** | Tela `/logs` (renomeada em 2026-07-22); `/movimentacoes` é a busca por ticket | 🟢 |
| **Link rápido** | Link de aprovação de 1 toque sem login, por WhatsApp | 🟢 |
| **VP Click** | Gestor de tarefas interno; recebe tarefas por etapa | 🟢 |
| **Evolution API / instância `pv360`** | Gateway de WhatsApp | 🟢 |

## 2. Regras de negócio

### Criação e edição
- **RN-01** Toda requisição M1–M6 nasce em `GESTOR` (7058004; hoje confirmado só para M1 no código lido — 🟡 para M2–M6, ver L13).
- **RN-02** O aprovador designado do solicitante é gravado na criação (trigger 016); busca por `requester_profile_id` ou e-mail (case-insensitive). 🟢
- **RN-03** M1 sem trava de quantidade em pedidos de Estoque: o mínimo do Omie é piso, não teto (#127). 🟢
- **RN-04** Justificativa M1: 10–500 caracteres; descrição do item ≥ 5; ≤ 5 links de referência (zod no servidor). 🟢
- **RN-05** Nº da Obra é obrigatório quando a finalidade é OBRA (M2) ou obra=sim (M5/M6) (6e93f2e). 🟢
- **RN-06** M2 com **menos de 5 dias de antecedência** vira `URGENT`; exige justificativa e dispara tarefa de escalonamento ao aprovador (`GESTOR_URGENT` no VP Click). Duração > 7 dias → `HIGH`, senão `MEDIUM`. 🟢
- **RN-07** Editar incrementa `edition`; datas não podem "voltar 1 dia" ao reabrir (7ebeab3). 🟢
- **RN-08** Qualquer ticket pode ser **duplicado**, mesmo cancelado/concluído (#91). 🟢
- **RN-09** Só `admin` exclui requisição. 🟢

### Etapa GESTOR
- **RN-10** Decide: aprovador designado; ou `admin`; ou, **só se não houver aprovador designado**, gestor do departamento. 🟢
- **RN-11** O departamento é comparado por **igualdade exata de texto**; por isso o campo virou seleção (#84). 🟢
- **RN-12** Admin enxerga e decide todas as requisições presas em GESTOR (#87). 🟢
- **RN-13** Reprovar no GESTOR exige motivo (≤ 500) e **não permite reenvio automático** — a edição só reabre ticket cujo último motivo foi devolução na cotação ou reprovação financeira. 🟢

### Cotação (V2)
- **RN-14** Vencedor precisa ter preço. 🟢
- **RN-15** Valores em pt-BR são lidos com `parseBRLNumber` ("1.234,56", "R$"); antes isso gerava `NaN`→`null` (4a89729). 🟢
- **RN-16** M1 fracionado: preço da linha = unitário × quantidade (db9f4d1); aprovação única pelo total dos vencedores. 🟢
- **RN-17** M2: 1 fornecedor por item (voo/hotel/carro), sem comparação. 🟢
- **RN-18** Comprador/cotador pode **devolver por falta de informação**, com motivo (#74). 🟢
- **RN-19** Corrigir preço pós-aprovação: só em COMPRA, com motivo; reabre a aprovação (#90). 🟢

### Aprovação (V3)
- **RN-20** Alçada pelo total: ≤ `tier1_max` → N1; ≤ `tier2_max` → N2; senão N3. Padrões R$ 1.500 / R$ 3.500, configuráveis em `settings`. Houve bug com limites fixos 1500/3000 no servidor (corrigido, 4a89729). 🟢
- **RN-21** Aprovador decide se tem tier ≥ nível; admin também. 🟢
- **RN-22** Em multi-itens, **todos** os itens precisam de decisão; reprovar exige motivo (vai ao solicitante); só aprovados seguem para COMPRA; todos reprovados → REJEITADO. 🟢
- **RN-23** Link rápido decide o ticket **inteiro** e vale 24 h, uso único. 🟢
- **RN-24** Custo médio Omie é mostrado ao vivo na aprovação (M1); `cmc=0` significa "sem histórico", não "custo zero". 🟢

### Compra e recebimento
- **RN-25** `requires_receipt=false` conclui direto; `true` vai a RECEBIMENTO. 🟢
- **RN-26** Recebimento `damaged`/`mismatch` exige descrição e **devolve o ticket a COMPRA**. 🟢
- **RN-27** Recebimento parcial por item no M1. 🟢
- **RN-28** Aviso de chegada vai à `expedicao` em todo recebimento (b87d67a). 🟢

### SLA e notificações
- **RN-29** Metas: GESTOR 24 h · COTAÇÃO 72 h (inclui ABERTO) · APROVAÇÃO 72 h · COMPRA 48 h · RECEBIMENTO 168 h. 🟢
- **RN-30** Aviso de vencido: só até 168 h além da meta; 1 por ticket+etapa a cada 20 h; verificação a cada 4 h. 🟢
- **RN-31** "Em risco" na análise: > 75 % da meta. 🟢
- **RN-32** Envio de WhatsApp **nunca** derruba o fluxo; tudo é logado. 🟢
- **RN-33** Rótulos de auditoria: "Ciência confirmada pelo gestor" — nunca "aprovada pelo gestor". 🟢

### Omie / compras
- **RN-34** Lote mínimo/múltiplo só vale após confirmação do comprador. 🟢
- **RN-35** Sugestão de lote só com repetição da mesma quantidade em ≥ 2 pedidos. 🟢
- **RN-36** Estoque-alvo = 90 dias + lead time; arredondar sempre para cima. 🟢
- **RN-37** Texto vindo do Omie tem entidades HTML decodificadas; CSV escapa campos (#113). 🟢

### M7
- **RN-38** Link de preenchimento expira em 7 dias; resposta enviada é imutável até reabertura interna. 🟢
- **RN-39** Anexo ≤ 10 MB. 🟢

## 3. Comentários e TODOs relevantes (evidência)
- `audit-actions.ts`: a etapa GESTOR é **só ciência**, "essa palavra já causou confusão real". 🟢
- `quotations/client.ts`: log `QUOTATION_RETURNED_FOR_INFO` gravado antes do status, senão o ticket fica preso. 🟢
- `035`: backlog decidido pelo usuário ao ver 25 tickets vencidos (alguns com 1000+ h) → corte de 168 h. 🟢
- `SLA` e `STAGE_TARGETS` duplicados: "se mudar lá, precisa mudar aqui". 🟢

## 4. Lacunas 🔴
- Política de **cancelamento** (`CANCELADO`) e **rascunho** (`RASCUNHO`): enum existe, fluxo não encontrado.
- Quem pode **reabrir** um pedido M7 respondido.
- Regra de **aprovador substituto** (férias/ausência) — não encontrada.
- Alçada para requisição **sem valor** (ex.: M3/M4 sem cotação): não confirmada.
