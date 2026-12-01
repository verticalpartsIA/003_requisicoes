# ADR-007 — SLA calculado no Postgres e publicação na Central de Eventos em modo sombra

- **Status:** Em validação
- **Data aproximada:** 2026-09-24 (reconstruída pelo histórico do Git)
- **Confiança:** 🟢
- **Natureza:** ADR retroativo — decisão inferida do código, dos commits e dos relatórios; não há registro original da decisão.

## Contexto
O aviso de vencimento não pode depender do app estar de pé.

## Decisão
`pg_cron` a cada 4 h → `sla_check_and_notify()` → WhatsApp por `pg_net`; corte de 168 h de atraso; 1 aviso/20 h por ticket+etapa; trigger copia o aviso para `central_eventos_outbox`, publicado por HMAC-SHA256 com retentativas (migração 037), desligado até existir segredo no Vault.

## Evidências
Commits 30ad2c4, 40bd84d, c56adfa; migrações 035 e 037; relatório 2026-09-24.

## Consequências
A meta por etapa está duplicada em SQL e em `analytics/api.ts`. A 035 deixa a chave da Evolution em branco no SQL (preenchimento manual) — sem trilha no repositório de como ficou em produção.
