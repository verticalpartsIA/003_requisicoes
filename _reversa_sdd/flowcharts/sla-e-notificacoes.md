# Fluxograma — SLA (pg_cron) e Central de Eventos

```mermaid
flowchart TD
  CR[pg_cron a cada 4h] --> F[sla_active_breaches: etapa vencida há 0–168h além da meta, sem aviso nas últimas 20h]
  F --> S{tem WhatsApp e apikey?}
  S -- sim --> EV[pg_net → Evolution API]
  S -- não --> SK[(whatsapp_notification_log: skipped)]
  F --> NT[(sla_notifications upsert)]
  NT --> TR[trigger central_outbox_sla]
  TR --> OB[(central_eventos_outbox)]
  CRM[pg_cron a cada minuto] --> PUB[central_eventos_publicar: HMAC-SHA256 → eventos-ingest]
  OB --> PUB
  PUB --> RT{resposta}
  RT -- 2xx --> DONE[entregue]
  RT -- 400/401/403/404/413 --> DEF[falha definitiva]
  RT -- outro --> RETRY[retentativa crescente, até 8x]
```
Metas (h): GESTOR 24 · COTAÇÃO 72 (ABERTO+COTAÇÃO) · APROVAÇÃO 72 · COMPRA 48 · RECEBIMENTO 168.
