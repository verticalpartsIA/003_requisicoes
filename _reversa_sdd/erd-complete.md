# ERD completo — VPRequisições

> Arquiteto · Fontes: `database/001…038`. Colunas só das tabelas lidas; as demais (🔴) aparecem sem atributos.

## 1. Núcleo do fluxo

```mermaid
erDiagram
  AUTH_USERS ||--o| PROFILES : "1:1 (handle_new_user)"
  AUTH_USERS ||--o{ USER_ROLES : tem
  PROFILES ||--o{ PROFILES : "approver_id"
  PROFILES ||--o{ REQUISITIONS : "requester_profile_id"
  PROFILES ||--o{ REQUISITIONS : "approver_id (carimbo)"
  REQUISITIONS ||--o| QUOTATIONS : "1:1 (requisition_id UNIQUE)"
  QUOTATIONS ||--o{ QUOTATION_SUPPLIERS : tem
  QUOTATIONS }o--o| QUOTATION_SUPPLIERS : "winner_supplier_id"
  REQUISITIONS ||--o{ REQUISITION_ITEMS : "itens M1 / M2"
  QUOTATION_SUPPLIERS }o--o| REQUISITION_ITEMS : item_id
  REQUISITIONS ||--o| APPROVALS : "1:1"
  QUOTATIONS ||--o{ APPROVALS : quotation_id
  APPROVALS ||--o{ APPROVAL_ITEMS : tem
  APPROVAL_ITEMS }o--|| REQUISITION_ITEMS : item_id
  REQUISITIONS ||--o| PURCHASES : "1:1"
  APPROVALS ||--o{ PURCHASES : approval_id
  REQUISITIONS ||--o| RECEIPTS : "1:1"
  PURCHASES ||--o{ RECEIPTS : purchase_id
  REQUISITIONS ||--o{ AUDIT_LOGS : "cascade"
  REQUISITIONS ||--o{ SLA_NOTIFICATIONS : "PK (requisition_id, stage)"
  REQUISITIONS ||--o{ WHATSAPP_NOTIFICATION_LOG : requisition_id
  APPROVALS ||--o{ APPROVAL_QUICK_LINKS : approval_id
  DEPARTMENT_MANAGERS }o--|| AUTH_USERS : manager_user_id

  REQUISITIONS {
    uuid id PK
    bigint ticket_sequence
    text ticket_number UK
    enum module "M1..M6"
    text title
    text description
    text justification
    enum urgency
    enum status "GESTOR..CONCLUIDO"
    numeric estimated_cost
    date desired_date
    uuid requester_profile_id FK
    text requester_name
    text requester_email
    text requester_department
    uuid created_by FK
    uuid approver_id FK
    int edition
    jsonb module_data
    timestamptz completed_at
  }
  REQUISITION_ITEMS {
    uuid id PK
    uuid requisition_id FK
    text item_type "voo hotel carro produto"
    text description
    text status "pending quoted approved rejected"
    text product_code
    numeric quantity
    timestamptz received_at
    uuid received_by FK
  }
  QUOTATIONS {
    uuid id PK
    uuid requisition_id UK
    text win_criteria
    enum status
    uuid winner_supplier_id FK
    uuid buyer_id FK
  }
  QUOTATION_SUPPLIERS {
    uuid id PK
    uuid quotation_id FK
    uuid item_id FK
    text supplier_name
    numeric price
    date deadline
    bool proposal_received
    bool is_winner
  }
  APPROVALS {
    uuid id PK
    uuid requisition_id UK
    uuid quotation_id FK
    int approval_level "1..3"
    numeric total_value
    enum decision
    text justification
    uuid approver_id FK
    timestamptz decided_at
  }
  APPROVAL_ITEMS {
    uuid id PK
    uuid approval_id FK
    uuid item_id FK
    text item_type
    text supplier_name
    numeric price
    text decision
    text notes
    timestamptz decided_at
  }
  PURCHASES {
    uuid id PK
    uuid requisition_id UK
    uuid approval_id FK
    text supplier_name
    numeric supplier_price
    text purchase_order_number
    text invoice_number
    text payment_method
    bool requires_receipt
    timestamptz purchased_at
  }
  RECEIPTS {
    uuid id PK
    uuid requisition_id UK
    uuid purchase_id FK
    text deliverer_name
    text carrier_company
    enum condition "ok damaged mismatch"
    text notes
    timestamptz received_at
  }
  AUDIT_LOGS {
    uuid id PK
    uuid requisition_id FK
    text ticket_number
    text action
    enum old_status
    enum new_status
    uuid actor_id FK
    text actor_name
    jsonb details
  }
  PROFILES {
    uuid id PK
    text full_name
    text department
    text email
    uuid approver_id FK
    bool active
    text whatsapp_number
  }
  USER_ROLES {
    uuid id PK
    uuid user_id FK
    enum role "admin solicitante comprador aprovador almoxarife cotador expedicao"
    smallint approval_tier "1..3"
  }
```
Observação: `quotation_suppliers` ganhou unicidade por item em 029 (vários lances por item); `purchases.item_id` existe (007). Cardinalidades 1:1 vêm de `requisition_id UNIQUE`.

## 2. M7 — Quadro de Comando

```mermaid
erDiagram
  COMANDO_PEDIDOS ||--o{ COMANDO_ANEXOS : tem
  COMANDO_PEDIDOS ||--o{ COMANDO_AUDITORIA : tem
  COMANDO_PEDIDOS }o--o| REQUISITIONS : "requisition_id (opcional)"
  COMANDO_PEDIDOS {
    uuid id PK
    text numero_documento
    text token UK
    text status "rascunho enviado visualizado respondido"
    text cliente_nome
    text cliente_telefone
    text cliente_email
    text projeto_numero
    text observacoes_internas
    jsonb respostas
    timestamptz expires_at
    timestamptz enviado_at
    timestamptz visualizado_at
    timestamptz respondido_at
    timestamptz reaberto_at
  }
  COMANDO_ANEXOS {
    uuid id PK
    uuid pedido_id FK
    text secao
    text file_path
    text file_name
    int file_size
    text mime_type
  }
  COMANDO_AUDITORIA {
    uuid id PK
    uuid pedido_id FK
    text evento
    text ip
    text user_agent
  }
```

## 3. Omie (cache, sugestão e sincronização) 🟡

```mermaid
erDiagram
  OMIE_STOCK_CACHE ||--o| OMIE_PURCHASE_LOT_CONFIG : "codigo"
  OMIE_STOCK_CACHE ||--o| OMIE_SALES_VELOCITY : "codigo"
  OMIE_STOCK_CACHE ||--o{ OMIE_PURCHASE_ORDERS : "codigo"
  OMIE_STOCK_CACHE ||--o| OMIE_PURCHASE_PENDING : "codigo"
  OMIE_SYNC_CURSOR ||--o{ OMIE_PRODUCTS_STAGING : fase
  OMIE_VELOCITY_CURSOR ||--o{ OMIE_VELOCITY_STAGING : fase
  OMIE_STOCK_CACHE {
    text codigo
    numeric cmc
    int lead_time_dias
    text unidade
  }
  OMIE_PURCHASE_LOT_CONFIG {
    text codigo PK
    numeric multiplo_compra
    numeric lote_minimo
    bool confirmado
    numeric sugerido_multiplo
    numeric sugerido_lote_minimo
    int historico_total_pedidos
    int historico_moda_frequencia
  }
```
As relações por `codigo` são inferidas (não há FK declarada nas migrações lidas). 🔴 colunas de `omie_sales_velocity`, `omie_purchase_orders`, `omie_purchase_pending`, staging e cursores.

## 4. Eventos e configuração

```mermaid
erDiagram
  SLA_NOTIFICATIONS ||--o| CENTRAL_EVENTOS_OUTBOX : "trigger central_outbox_sla"
  SETTINGS {
    text key PK
    text value
    timestamptz updated_at
  }
  DEPARTMENT_MANAGERS {
    uuid id PK
    text department
    uuid manager_user_id FK
  }
  WHATSAPP_NOTIFICATION_LOG {
    text stage
    uuid requisition_id
    text ticket_number
    text recipient_number
    text status
    int http_status
    text error_detail
  }
  APPROVAL_QUICK_LINKS {
    uuid id PK
    text token_hash UK
    uuid approval_id FK
    uuid approver_id FK
    timestamptz expires_at
    timestamptz used_at
    text used_decision
  }
```
`settings` guarda `tier1_max` e `tier2_max`; `department_managers` 🟡 colunas pela migração 010 (corpo lido só nas policies).
