# Dicionário de dados — VPRequisições

> Arqueólogo · Sessão 1 · Fontes: `database/001…038`, `src/lib/requisitions.ts`, `src/features/comando/types.ts`, rotas `src/routes/*.tsx`
> 🟢 lido no SQL/código · 🟡 inferido · 🔴 lacuna. Tabelas só listadas (sem colunas) ainda não foram lidas.

## 1. Enums

| Enum | Valores | Fonte |
|---|---|---|
| `requisition_module` | M1…M6 🟢 (M7 não está aqui; é tabela própria) | 001 |
| `requisition_urgency` | LOW · MEDIUM · HIGH · URGENT (rótulos Baixa/Média/Alta/Urgente) | 001 |
| `requisition_status` | RASCUNHO · ABERTO · COTAÇÃO · APROVAÇÃO · COMPRA · RECEBIMENTO · CONCLUÍDO · CANCELADO · REJEITADO **+ GESTOR** (🔴 L1: migração que o adicionou não está em `database/`) | 001 + uso |
| `quotation_status` | pending · quoting · awaiting_proposals · selecting_winner · completed | 001 |
| `approval_decision` | pending · approved · rejected | 001 |
| `receipt_condition` | ok · damaged · mismatch | 001 |
| `app_role` | admin · solicitante · comprador · aprovador · almoxarife · cotador (032) · expedicao (034) | 001/032/034 |

## 2. Tabelas do fluxo principal

### `requisitions` 🟢 (central)
| Coluna | Tipo | Obrig. | Observação |
|---|---|---|---|
| id | uuid PK | sim | `gen_random_uuid()` |
| ticket_sequence | bigint identity | — | alimenta o ticket |
| ticket_number | text UNIQUE | — | trigger: `<módulo>-<seq 6 dígitos>`, ex. `M1-000155` |
| module | requisition_module | sim | |
| title, description, justification | text | sim | M1: justificativa 10–500 chars (zod) |
| urgency | requisition_urgency | sim | padrão MEDIUM |
| status | requisition_status | sim | padrão ABERTO no banco; M1 insere `GESTOR` |
| estimated_cost | numeric(12,2) | não | M1 grava `null` |
| desired_date | date | não | |
| requester_profile_id | uuid → profiles | não | |
| requester_name / _email / _department | text | nome sim | |
| created_by | uuid → auth.users | não | |
| completed_at | timestamptz | não | só ao concluir |
| module_data | jsonb | sim, `{}` | forma por módulo (§3) |
| edition | int | sim, 1 | +1 a cada edição (009) |
| approver_id | uuid → profiles | não | carimbado por trigger `stamp_requisition_approver` (016) a partir de `profiles.approver_id` |
| created_at / updated_at | timestamptz | sim | `set_updated_at` |

### `requisition_items` 🟢 (007/023/024)
Itens de M1 (multi) e M2 (voo/hotel/carro/produto). Colunas conhecidas: `id`, `requisition_id`, `item_type` (check ampliado em 023), `description`, `status` (`pending`/`approved`/`rejected`), `product_code`, `quantity` (023), `received_at`, `received_by` (024). 🔴 demais colunas não vistas.

### `quotations` 🟢
`id`, `requisition_id` UNIQUE, `win_criteria`, `status quotation_status`, `winner_supplier_id → quotation_suppliers`, `buyer_id`, `started_at`, `completed_at`.

### `quotation_suppliers` 🟢
`id`, `quotation_id`, `supplier_name` (obrig.), `price numeric(12,2)`, `deadline date`, `notes`, `proposal_received bool`, `is_winner bool`, `item_id → requisition_items` (007). Unicidade ajustada em 011 e 029 (**vários lances por item**; multi-vencedor por item — ver relatório 2026-09-21).

### `approvals` 🟢
`id`, `requisition_id` UNIQUE, `quotation_id`, `approval_level int 1..3` (obrig.), `total_value`, `decision`, `justification`, `approver_id`, `decided_at`. Trigger `enforce_approvals_reopen_transition` (025).

### `approval_items` 🟢 (007)
Decisão por item: `approval_id`, `item_id → requisition_items`, `item_type`, `supplier_name`, `price`, `decision` (`pending|approved|rejected`), `notes`, `decided_at`. Único por (`approval_id`,`item_id`). 🔴 tipos exatos.

### `purchases` 🟢
`id`, `requisition_id` UNIQUE, `approval_id`, `supplier_name`, `supplier_price`, `purchase_order_number`, `invoice_number`, `payment_method`, `notes`, `requires_receipt bool` (padrão true), `buyer_id`, `purchased_at`, `item_id` (007).

### `receipts` 🟢
`id`, `requisition_id` UNIQUE, `purchase_id`, `deliverer_name`, `carrier_company`, `condition receipt_condition` (obrig.), `notes`, `received_by`, `received_at`.

### `audit_logs` 🟢
`id`, `requisition_id` (cascade), `ticket_number`, `action text` (obrig.), `old_status`, `new_status`, `actor_id`, `actor_name`, `details jsonb`, `created_at`. Trigger `set_audit_actor` (002) preenche o ator. Códigos de ação: ver `src/lib/audit-actions.ts` (fonte única, 24 códigos).

## 3. Formas de `module_data` (JSONB)

| Módulo | Campos (🟢 das rotas) |
|---|---|
| **M1** | `items[]{product_code, product_name, quantity, description, technical_specs, brand_preference, model_reference, reference_links[], online_purchase_suggestion, photo_path, stock_snapshot{estoque_fisico, estoque_reservado, estoque_disponivel, estoque_minimo, quantidade_maxima}}`, `delivery_location`, `request_kind (consumo|revenda|estoque)`, `revenda`, `pedido_venda_numero`, `pedido_venda_vendedor`. Legado: campos únicos `product_name`, `quantity`… |
| **M2** | `traveler_name`, `travelers[]`, `origin_city`, `destination_city`, `departure_date`, `return_date`, `duration_days`, `transport_mode`, `flight_class`, `flight_time_preference`, `flight_baggage`, `needs_hotel`, `hotel_nights`, `needs_local_car`, `car_rental_days`, `purposes[]`, `project_number` (se OBRA), `short_notice_justification` |
| **M3** | `service_type`, `scope_of_work`, `deliverables`, `execution_location`, `measurement_criteria`, `pre_negotiated_price`, `milestones` |
| **M4** | `equipment_name`, `equipment_tag`, `sector`, `maintenance_type`, `machine_down` |
| **M5** | `origin_address`, `destination_address`, `vehicle_type`, `is_construction_site`, `project_number`, `client_name`, `site_supervisor`, `cargo_type`, `elevator_items[]`, `receiver_name`, `receiver_phone`, `unloading_location`, `unloading_date`, `service_time`, `allowed_schedule`, `access_restriction`, `needs_city_hall_authorization`, `cargo_photo_path`, `cargo_photo_description`, `cargo_photos_paths[]`, `weight_kg`, `dimensions`, `cargo_height_m`, `cargo_length_m`, `fragile`, `declared_value`, `insurance_cost`, `needs_transport` … (🟡 lista cortada na leitura) |
| **M6** | `categories[]`, `category`, `specs`, `quantity`, `is_construction_site`, `project_number`, `needs_art`, `art_status`, `needs_security_induction`, `client_norm_path`, `start_date`, `end_date`, `rental_days`, `delivery_location`, `long_rental` |

## 4. Identidade e permissões

| Tabela | Colunas / regras |
|---|---|
| `profiles` 🟢 | `id → auth.users`, `full_name`, `department`, `email`, `approver_id → profiles` (016), `active bool` (016), `whatsapp_number` (026) |
| `user_roles` 🟢 | `id`, `user_id`, `role app_role`, `approval_tier smallint 1..3` (só `aprovador`), UNIQUE(user_id, role) |
| `settings` 🟢 | `key` PK, `value text`, `updated_at`; padrões `tier1_max=1500.00`, `tier2_max=3500.00` |
| `department_managers` 🟢 | gestores por departamento (010): `id`, `department`, `manager_user_id` 🟡 |

## 5. Notificações e eventos

| Tabela | Colunas |
|---|---|
| `whatsapp_notification_log` 🟢 | `stage`, `requisition_id`, `ticket_number`, `recipient_number`, `status (sent|error|skipped_no_apikey|skipped_no_number)`, `http_status`, `error_detail`, `created_at` |
| `sla_notifications` 🟢 | PK (`requisition_id`,`stage`), `last_notified_at` |
| `approval_quick_links` 🟢 | `id`, `token_hash UNIQUE`, `approval_id`, `approver_id`, `expires_at`, `used_at`, `used_decision`, `created_at` |
| `central_eventos_outbox` 🟡 | fila de eventos (037); índice `central_eventos_outbox_fila_idx` |

## 6. M7 — Quadro de Comando 🟢

| Tabela | Colunas |
|---|---|
| `comando_pedidos` | `id`, `numero_documento` (gerado), `token` (gerado), `status` (rascunho/enviado/visualizado/respondido), `cliente_nome`, `cliente_telefone`, `cliente_email`, `projeto_numero`, `observacoes_internas`, `respostas jsonb`, `requisition_id`, `created_by`, `enviado_at/by`, `visualizado_at`, `respondido_at`, `expires_at`, `reaberto_at/by`, timestamps |
| `comando_anexos` | `id`, `pedido_id`, `secao`, `file_path`, `file_name`, `file_size`, `mime_type`, `created_at` |
| `comando_auditoria` | `id`, `pedido_id`, `evento (criado|enviado|visualizado|respondido|reaberto)`, `ip`, `user_agent`, `created_at` |
Seções de `respostas`: `comerciais`, `motor`, `encoder`, `botoeira`, `porta_cabina`, `porta_pavimento`, `distancias`, `observacoes`.

## 7. Omie (cache e sugestão de compra) 🟡
`omie_stock_cache` (+`cmc`, `lead_time_dias`, `unidade`), `omie_sync_cursor`, `omie_products_staging`, `omie_sales_velocity`, `omie_velocity_cursor`, `omie_velocity_staging`, `omie_purchase_orders`, `omie_purchase_pending`, `omie_purchase_lot_config` (`codigo` PK, `multiplo_compra`, `lote_minimo`, `confirmado`, `sugerido_multiplo`, `sugerido_lote_minimo`, `updated_by`, `updated_by_name`, `updated_at`, +`historico_total_pedidos`, `historico_moda_frequencia`). 🔴 demais tabelas sem colunas lidas.

## 8. Storage
Buckets `travel-docs` (008) e `requisition-pdfs` (012), ambos com upload/leitura para `authenticated`; M7 usa caminhos em `comando_anexos.file_path` (bucket 🔴).

## 9. Funções / triggers / jobs
`set_updated_at`, `generate_ticket_number`, `handle_new_user` (cria `profiles` a partir de `auth.users`), `set_audit_actor`, `stamp_requisition_approver`, `private.has_role/has_any_role/can_view_requisition/can_approve_level`, `decide_approval_items` (RPC, 031), `quick_decide_approval` (036/038), `private.sla_active_breaches/sla_check_and_notify` (035), `private.central_outbox_sla/central_eventos_conferir/central_eventos_publicar` (037), `gerar_token_comando`, `gerar_numero_documento_comando` (015). Jobs `pg_cron`: stock (013), sales velocity/purchase history (014/022), purchase orders (019), `sla-breach-check-4h` (035), publicação da Central de Eventos (a cada minuto, 037).
