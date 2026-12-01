# Matriz Código ↔ Spec

> Gerada pelo Redator a partir de `git ls-files` (arquivos versionados, sem `.claude`, `.agents`, `.reversa`, `_reversa_sdd`, `reversaclaude`, `public/`, `docs/` e travas de pacote), cruzada com os arquivos citados nas 24 units de `_reversa_sdd/` (as 23 geradas pelo Redator mais `dashboard`, criada na Revisão).
> **Como a cobertura foi decidida (🟡 método automático):** 🟢 = o arquivo consta na tabela "Rastreabilidade de Código" de pelo menos uma unit; 🟡 = só é citado no texto de uma unit (ou a tabela o marca 🟡), ou é uma migração citada só pelo número; n/a = nenhuma unit o cita. Uma citação mostra que a unit **leu ou mencionou** o arquivo, não que o descreve por inteiro. Cada `requirements.md` informa seus limites de leitura.
> Legenda: 🟢 coberto · 🟡 coberto em parte ou só citado · n/a sem unit correspondente (candidato a análise adicional).

## Resumo

| Grupo | Arquivos | 🟢 | 🟡 | n/a |
|-------|---------:|---:|---:|----:|
| Raiz do repositório (configuração e documentação) | 18 | 2 | 4 | 12 |
| Build, servidor e deploy | 5 | 4 | 0 | 1 |
| Banco de dados (migrações SQL) | 39 | 16 | 19 | 4 |
| Supabase (configuração e funções) | 4 | 2 | 2 | 0 |
| Rotas e telas | 23 | 20 | 3 | 0 |
| Features (client, api e server por módulo) | 40 | 37 | 3 | 0 |
| Bibliotecas e componentes compartilhados | 26 | 17 | 3 | 6 |
| Interface base (shadcn/ui) | 47 | 1 | 0 | 46 |
| Testes | 23 | 4 | 13 | 6 |
| **Total** | **225** | **103** | **47** | **75** |

- **Cobertura (🟢 + 🟡) sobre todos os arquivos:** 66% (150 de 225); só 🟢: 45%.
- **Sem a interface base shadcn/ui (47 arquivos de biblioteca, sem regra de negócio):** 84% (150 de 178); só 🟢: 57%.

## Arquivos sem unit correspondente (n/a), exceto shadcn/ui

| Arquivo | Observação |
|---------|-----------|
| `.env.example` | configuração ou ferramenta (lint, tipos, formatação), sem regra de negócio |
| `.gitattributes` | configuração ou ferramenta (lint, tipos, formatação), sem regra de negócio |
| `.gitignore` | configuração ou ferramenta (lint, tipos, formatação), sem regra de negócio |
| `.prettierignore` | configuração ou ferramenta (lint, tipos, formatação), sem regra de negócio |
| `.prettierrc` | configuração ou ferramenta (lint, tipos, formatação), sem regra de negócio |
| `bunfig.toml` | configuração ou ferramenta (lint, tipos, formatação), sem regra de negócio |
| `components.json` | configuração ou ferramenta (lint, tipos, formatação), sem regra de negócio |
| `database/006_fix_quotation_suppliers_id_default.sql` | correção de padrão de `id` em `quotation_suppliers`; não citada |
| `database/008_travel_docs_bucket.sql` | balde `travel-docs`, usado por M2, M5 e M6 (fotos e documentos); nenhuma unit descreve a política do balde |
| `database/009_edition_delete.sql` | políticas de edição e exclusão de requisição; não citada |
| `database/027_reopen_quotation_after_rejection.sql` | reabertura da cotação após reprovação; `cotacao` descreve o efeito sem citar o arquivo |
| `eslint.config.js` | configuração ou ferramenta (lint, tipos, formatação), sem regra de negócio |
| `src/__tests__/router-error.test.ts` | teste do tratamento de erro do roteador |
| `src/components/__tests__/app-sidebar.test.tsx` | teste do menu lateral; `autenticacao-e-papeis` descreve o menu sem citar o teste |
| `src/hooks/use-mobile.tsx` | gancho de tela pequena (shadcn) |
| `src/lib/__tests__/env.test.ts` | testa `getOmieEnv`, não `getSupabaseEnv`; não citado |
| `src/lib/__tests__/number.test.ts` | testa `parseBRLNumber`; não citado |
| `src/lib/field-error.ts` | ajudante de erro de campo; sem citação direta |
| `src/lib/html-entities.ts` | citada por nome em `estoque-omie` e `c4-components`, sem o caminho |
| `src/routeTree.gen.ts` | gerado pelo roteador; não editar à mão |
| `src/router.tsx` | criação do roteador e tratamento de erro genérico (CHANGELOG #135 e #136) |
| `src/styles.css` | estilos globais, sem regra de negócio |
| `src/test/setup.ts` | infraestrutura de teste |
| `src/test/test-utils.tsx` | infraestrutura de teste |
| `start.cjs` | configuração ou ferramenta (lint, tipos, formatação), sem regra de negócio |
| `tsconfig.json` | configuração ou ferramenta (lint, tipos, formatação), sem regra de negócio |
| `tsr.config.json` | configuração ou ferramenta (lint, tipos, formatação), sem regra de negócio |
| `vitest.config.ts` | configuração ou ferramenta (lint, tipos, formatação), sem regra de negócio |
| `wrangler.jsonc` | configuração ou ferramenta (lint, tipos, formatação), sem regra de negócio |

> **O Dashboard (`/`) ganhou unit na Revisão** (`dashboard/`, pergunta P12). Sobra sem unit própria o componente compartilhado `src/components/tickets-table.tsx` (usado por M1 a M6) e seu teste.

## Matriz por arquivo

### Raiz do repositório (configuração e documentação)

| Arquivo | Unit(s) correspondente(s) | Cobertura |
|---------|---------------------------|-----------|
| `.env.example` | — | n/a |
| `.gitattributes` | — | n/a |
| `.gitignore` | — | n/a |
| `.prettierignore` | — | n/a |
| `.prettierrc` | — | n/a |
| `CHANGELOG.md` | `central-eventos` | 🟢 |
| `CLAUDE.md` | `central-eventos`, `pdf`, `requisicoes-m2-viagens` | 🟡 |
| `DEPLOY_HOSTINGER.md` | `deploy-e-build` | 🟢 |
| `README.md` | `vpclick` | 🟡 |
| `bunfig.toml` | — | n/a |
| `components.json` | — | n/a |
| `eslint.config.js` | — | n/a |
| `package.json` | `deploy-e-build` | 🟡 |
| `tsconfig.json` | — | n/a |
| `tsr.config.json` | — | n/a |
| `vite.config.ts` | `deploy-e-build` | 🟡 |
| `vitest.config.ts` | — | n/a |
| `wrangler.jsonc` | — | n/a |

### Build, servidor e deploy

| Arquivo | Unit(s) correspondente(s) | Cobertura |
|---------|---------------------------|-----------|
| `.github/workflows/deploy.yml` | `deploy-e-build` | 🟢 |
| `boot.cjs` | `deploy-e-build` | 🟢 |
| `scripts/build.mjs` | `deploy-e-build` | 🟢 |
| `server.js` | `deploy-e-build` | 🟢 |
| `start.cjs` | — | n/a |

### Banco de dados (migrações SQL)

| Arquivo | Unit(s) correspondente(s) | Cobertura |
|---------|---------------------------|-----------|
| `database/001_initial_schema.sql` | `auditoria-e-logs`, `compra`, `cotacao`, `recebimento` | 🟢 |
| `database/002_auth_roles_rls.sql` | `auditoria-e-logs` | 🟢 |
| `database/003_assign_roles_template.sql` | `administracao`, `autenticacao-e-papeis` | 🟡 |
| `database/004_approval_tiers_and_admin.sql` | `aprovacao` | 🟢 |
| `database/004_user_roles_tier_settings.sql` | `administracao` | 🟢 |
| `database/005_fix_rls_requisitions_audit_logs.sql` | `autenticacao-e-papeis` | 🟡 |
| `database/006_fix_quotation_suppliers_id_default.sql` | — | n/a |
| `database/007_travel_items.sql` | `aprovacao`, `compra`, `cotacao`, `recebimento` | 🟡 |
| `database/008_travel_docs_bucket.sql` | — | n/a |
| `database/009_edition_delete.sql` | — | n/a |
| `database/010_department_managers.sql` | `administracao` | 🟢 |
| `database/011_fix_quotation_suppliers_unique_constraint.sql` | `cotacao` | 🟡 |
| `database/012_requisition_pdfs_bucket.sql` | `pdf` | 🟢 |
| `database/013_omie_stock_cache.sql` | `estoque-omie` | 🟡 |
| `database/014_omie_purchase_suggestions.sql` | `administracao`, `estoque-omie` | 🟡 |
| `database/015_comando_quadro_pedidos.sql` | `quadro-comando-m7` | 🟢 |
| `database/016_collaborator_approver.sql` | `administracao` | 🟢 |
| `database/017_omie_purchase_pending.sql` | `estoque-omie` | 🟡 |
| `database/018_omie_purchase_pending_cutoff.sql` | `estoque-omie` | 🟡 |
| `database/019_omie_purchase_orders_cron.sql` | `estoque-omie` | 🟡 |
| `database/020_omie_purchase_rounding_lot_coverage.sql` | `estoque-omie` | 🟡 |
| `database/021_omie_lot_suggestion_statistical_confidence.sql` | `estoque-omie` | 🟡 |
| `database/022_sync_omie_purchase_history_cron.sql` | `estoque-omie` | 🟡 |
| `database/023_m1_item_quotation.sql` | `cotacao`, `recebimento` | 🟡 |
| `database/024_m1_item_receipt.sql` | `administracao`, `recebimento` | 🟡 |
| `database/025_reopen_quotation_correction.sql` | `aprovacao`, `cotacao` | 🟢 |
| `database/026_profiles_whatsapp_number.sql` | `administracao` | 🟢 |
| `database/027_reopen_quotation_after_rejection.sql` | — | n/a |
| `database/028_whatsapp_notification_log.sql` | `central-eventos`, `whatsapp-sla-links-rapidos` | 🟢 |
| `database/029_quotation_suppliers_multi_bid_per_item.sql` | `cotacao` | 🟡 |
| `database/030_decode_omie_html_entities.sql` | `estoque-omie` | 🟡 |
| `database/031_decide_approval_items_atomic.sql` | `aprovacao` | 🟢 |
| `database/032_cotador_role.sql` | `autenticacao-e-papeis` | 🟡 |
| `database/033_cotador_role_rls.sql` | `aprovacao`, `autenticacao-e-papeis`, `cotacao` | 🟡 |
| `database/034_expedicao_role.sql` | `autenticacao-e-papeis` | 🟡 |
| `database/035_sla_breach_notifications.sql` | `central-eventos`, `whatsapp-sla-links-rapidos` | 🟢 |
| `database/036_approval_quick_links.sql` | `aprovacao` | 🟢 |
| `database/037_central_eventos_outbox.sql` | `central-eventos` | 🟢 |
| `database/038_quick_link_24h.sql` | `aprovacao` | 🟢 |

### Supabase (configuração e funções)

| Arquivo | Unit(s) correspondente(s) | Cobertura |
|---------|---------------------------|-----------|
| `supabase/functions/sync-omie-purchase-history/index.ts` | `estoque-omie` | 🟡 |
| `supabase/functions/sync-omie-purchase-orders/index.ts` | `estoque-omie` | 🟡 |
| `supabase/functions/sync-omie-sales-velocity/index.ts` | `estoque-omie` | 🟢 |
| `supabase/functions/sync-omie-stock/index.ts` | `estoque-omie` | 🟢 |

### Rotas e telas

| Arquivo | Unit(s) correspondente(s) | Cobertura |
|---------|---------------------------|-----------|
| `src/routes/__root.tsx` | `autenticacao-e-papeis` | 🟢 |
| `src/routes/admin.tsx` | `administracao` | 🟢 |
| `src/routes/analytics.tsx` | `analytics` | 🟡 |
| `src/routes/approval.tsx` | `aprovacao`, `gestor-departamento`, `requisicoes-m5-frete` | 🟢 |
| `src/routes/aprovar.$token.tsx` | `aprovacao`, `whatsapp-sla-links-rapidos` | 🟢 |
| `src/routes/comando.tsx` | `quadro-comando-m7` | 🟢 |
| `src/routes/estoque-omie.tsx` | `estoque-omie` | 🟡 |
| `src/routes/forgot-password.tsx` | `autenticacao-e-papeis` | 🟢 |
| `src/routes/freight.tsx` | `requisicoes-m5-frete` | 🟢 |
| `src/routes/index.tsx` | `dashboard` | 🟢 |
| `src/routes/login.tsx` | `autenticacao-e-papeis` | 🟢 |
| `src/routes/logs.tsx` | `auditoria-e-logs` | 🟢 |
| `src/routes/maintenance.tsx` | `requisicoes-m4-manutencao` | 🟢 |
| `src/routes/movimentacoes.tsx` | `movimentacoes`, `requisicoes-m6-locacao` | 🟢 |
| `src/routes/pedido-comando.$token.tsx` | `quadro-comando-m7` | 🟡 |
| `src/routes/products.tsx` | `requisicoes-m1-produtos` | 🟢 |
| `src/routes/purchasing.tsx` | `compra`, `requisicoes-m5-frete` | 🟢 |
| `src/routes/quoting.tsx` | `cotacao`, `requisicoes-m5-frete` | 🟢 |
| `src/routes/receipt.tsx` | `recebimento` | 🟢 |
| `src/routes/rental.tsx` | `requisicoes-m6-locacao` | 🟢 |
| `src/routes/reset-password.tsx` | `autenticacao-e-papeis` | 🟢 |
| `src/routes/services.tsx` | `requisicoes-m3-servicos` | 🟢 |
| `src/routes/trips.tsx` | `requisicoes-m2-viagens` | 🟢 |

### Features (client, api e server por módulo)

| Arquivo | Unit(s) correspondente(s) | Cobertura |
|---------|---------------------------|-----------|
| `src/features/admin/api.ts` | `administracao` | 🟢 |
| `src/features/admin/client.ts` | `administracao` | 🟢 |
| `src/features/admin/server.ts` | `administracao`, `autenticacao-e-papeis` | 🟢 |
| `src/features/analytics/api.ts` | `analytics`, `vpclick` | 🟢 |
| `src/features/analytics/approvals-by-level.ts` | `analytics` | 🟢 |
| `src/features/approvals/api.ts` | `aprovacao` | 🟡 |
| `src/features/approvals/client.ts` | `aprovacao` | 🟢 |
| `src/features/approvals/item-decisions.ts` | `aprovacao` | 🟢 |
| `src/features/approvals/quick-link.server.ts` | `aprovacao`, `whatsapp-sla-links-rapidos` | 🟢 |
| `src/features/approvals/quick-link.ts` | `aprovacao`, `whatsapp-sla-links-rapidos` | 🟢 |
| `src/features/auth/auth-context.tsx` | `autenticacao-e-papeis` | 🟢 |
| `src/features/comando/api.ts` | `quadro-comando-m7` | 🟢 |
| `src/features/comando/client.ts` | `quadro-comando-m7` | 🟢 |
| `src/features/comando/format.ts` | `quadro-comando-m7` | 🟢 |
| `src/features/comando/pdf-template.ts` | `pdf`, `quadro-comando-m7` | 🟡 |
| `src/features/comando/pdf.ts` | `pdf`, `quadro-comando-m7` | 🟢 |
| `src/features/comando/types.ts` | `quadro-comando-m7` | 🟢 |
| `src/features/dashboard/api.ts` | `dashboard` | 🟢 |
| `src/features/dashboard/client.ts` | `dashboard` | 🟢 |
| `src/features/gestor/api.ts` | `gestor-departamento` | 🟢 |
| `src/features/gestor/client.ts` | `gestor-departamento` | 🟢 |
| `src/features/logs/api.ts` | `auditoria-e-logs`, `movimentacoes`, `vpclick` | 🟢 |
| `src/features/omie/api.ts` | `estoque-omie` | 🟢 |
| `src/features/omie/client.ts` | `estoque-omie` | 🟢 |
| `src/features/pdf/client.ts` | `movimentacoes`, `pdf` | 🟢 |
| `src/features/pdf/template.ts` | `pdf`, `requisicoes-m3-servicos`, `requisicoes-m4-manutencao`, `requisicoes-m5-frete`, `requisicoes-m6-locacao` | 🟢 |
| `src/features/purchases/api.ts` | `compra` | 🟡 |
| `src/features/purchases/client.ts` | `compra` | 🟢 |
| `src/features/quotations/api.ts` | `cotacao` | 🟢 |
| `src/features/quotations/client.ts` | `cotacao` | 🟢 |
| `src/features/receipts/api.ts` | `recebimento` | 🟢 |
| `src/features/receipts/client.ts` | `recebimento` | 🟢 |
| `src/features/requisitions/api.ts` | `movimentacoes`, `requisicoes-m1-produtos`, `requisicoes-m2-viagens`, `requisicoes-m3-servicos`, `requisicoes-m4-manutencao`, `requisicoes-m5-frete`, `requisicoes-m6-locacao` | 🟢 |
| `src/features/requisitions/client.ts` | `requisicoes-m1-produtos`, `requisicoes-m2-viagens`, `requisicoes-m3-servicos`, `requisicoes-m4-manutencao`, `requisicoes-m5-frete`, `requisicoes-m6-locacao` | 🟢 |
| `src/features/vpclick/client.ts` | `vpclick` | 🟢 |
| `src/features/vpclick/server.ts` | `compra`, `gestor-departamento`, `recebimento`, `vpclick` | 🟢 |
| `src/features/whatsapp/client.ts` | `whatsapp-sla-links-rapidos` | 🟢 |
| `src/features/whatsapp/partial-approval.ts` | `whatsapp-sla-links-rapidos` | 🟢 |
| `src/features/whatsapp/returned-for-info.ts` | `whatsapp-sla-links-rapidos` | 🟢 |
| `src/features/whatsapp/server.ts` | `administracao`, `aprovacao`, `compra`, `gestor-departamento`, `recebimento`, `whatsapp-sla-links-rapidos` | 🟢 |

### Bibliotecas e componentes compartilhados

| Arquivo | Unit(s) correspondente(s) | Cobertura |
|---------|---------------------------|-----------|
| `src/components/access-guard.tsx` | `autenticacao-e-papeis`, `cotacao` | 🟢 |
| `src/components/app-sidebar.tsx` | `analytics`, `auditoria-e-logs`, `autenticacao-e-papeis`, `estoque-omie` | 🟢 |
| `src/components/tickets-table.tsx` | `dashboard` | 🟡 |
| `src/hooks/use-mobile.tsx` | — | n/a |
| `src/lib/approval.ts` | `administracao`, `cotacao` | 🟢 |
| `src/lib/audit-actions.ts` | `auditoria-e-logs`, `pdf`, `requisicoes-m2-viagens`, `vpclick` | 🟢 |
| `src/lib/auth-token-client.ts` | `administracao` | 🟢 |
| `src/lib/build-info.generated.ts` | `deploy-e-build` | 🟢 |
| `src/lib/csv.ts` | `movimentacoes` | 🟢 |
| `src/lib/env.ts` | `autenticacao-e-papeis`, `deploy-e-build` | 🟢 |
| `src/lib/excel-table.ts` | `movimentacoes` | 🟡 |
| `src/lib/field-error.ts` | — | n/a |
| `src/lib/html-entities.ts` | — | n/a |
| `src/lib/m5-freight-summary.ts` | `requisicoes-m5-frete` | 🟢 |
| `src/lib/number.ts` | `cotacao`, `requisicoes-m3-servicos`, `requisicoes-m5-frete` | 🟢 |
| `src/lib/requisitions.ts` | `dashboard`, `movimentacoes` | 🟢 |
| `src/lib/server-auth.ts` | `autenticacao-e-papeis`, `gestor-departamento` | 🟢 |
| `src/lib/supabase-browser.ts` | `autenticacao-e-papeis` | 🟢 |
| `src/lib/supabase-error.ts` | `autenticacao-e-papeis` | 🟢 |
| `src/lib/supabase-rest.ts` | `gestor-departamento`, `quadro-comando-m7` | 🟡 |
| `src/lib/track-activity.ts` | `autenticacao-e-papeis` | 🟢 |
| `src/lib/utils.ts` | `requisicoes-m2-viagens`, `requisicoes-m3-servicos` | 🟢 |
| `src/lib/version-check.ts` | `deploy-e-build` | 🟢 |
| `src/routeTree.gen.ts` | — | n/a |
| `src/router.tsx` | — | n/a |
| `src/styles.css` | — | n/a |

### Interface base (shadcn/ui)

47 arquivos em `src/components/ui/` (componentes shadcn/ui: botão, diálogo, tabela, formulário etc.). 46 deles **n/a**: biblioteca de interface sem regra de negócio, usada por todas as telas. O arquivo citado por alguma unit aparece na lista abaixo.

| Arquivo | Unit(s) correspondente(s) | Cobertura |
|---------|---------------------------|-----------|
| `src/components/ui/stepper.tsx` | `requisicoes-m4-manutencao`, `requisicoes-m5-frete`, `requisicoes-m6-locacao` | 🟢 |

### Testes

| Arquivo | Unit(s) correspondente(s) | Cobertura |
|---------|---------------------------|-----------|
| `src/__tests__/router-error.test.ts` | — | n/a |
| `src/components/__tests__/app-sidebar.test.tsx` | — | n/a |
| `src/components/__tests__/tickets-table.test.tsx` | `recebimento` | 🟡 |
| `src/features/analytics/__tests__/approvals-by-level.test.ts` | `analytics` | 🟡 |
| `src/features/approvals/__tests__/item-decisions.test.ts` | `aprovacao` | 🟡 |
| `src/features/approvals/__tests__/quick-link.server.test.ts` | `whatsapp-sla-links-rapidos` | 🟡 |
| `src/features/auth/__tests__/auth-context.test.tsx` | `autenticacao-e-papeis` | 🟢 |
| `src/features/logs/__tests__/product-codes.test.ts` | `auditoria-e-logs` | 🟡 |
| `src/features/pdf/__tests__/template.test.ts` | `pdf` | 🟢 |
| `src/features/whatsapp/__tests__/partial-approval.test.ts` | `whatsapp-sla-links-rapidos` | 🟡 |
| `src/features/whatsapp/__tests__/returned-for-info.test.ts` | `whatsapp-sla-links-rapidos` | 🟡 |
| `src/lib/__tests__/csv-and-entities.test.ts` | `movimentacoes` | 🟡 |
| `src/lib/__tests__/env.test.ts` | — | n/a |
| `src/lib/__tests__/number.test.ts` | — | n/a |
| `src/lib/__tests__/version-check.test.ts` | `deploy-e-build` | 🟡 |
| `src/routes/__tests__/analytics.test.tsx` | `compra`, `movimentacoes` | 🟡 |
| `src/routes/__tests__/index.test.tsx` | `dashboard` | 🟢 |
| `src/routes/__tests__/logs.test.tsx` | `movimentacoes` | 🟡 |
| `src/routes/__tests__/m1-products.test.tsx` | `requisicoes-m1-produtos` | 🟢 |
| `src/routes/__tests__/modules.test.tsx` | `recebimento`, `requisicoes-m6-locacao` | 🟡 |
| `src/routes/__tests__/workflows.test.tsx` | `compra`, `cotacao` | 🟡 |
| `src/test/setup.ts` | — | n/a |
| `src/test/test-utils.tsx` | — | n/a |

## Lacunas desta matriz

1. 🟡 A cobertura é **por citação**, calculada por script sobre o texto das specs; não prova que o comportamento do arquivo foi descrito por inteiro (veja a seção "Cobertura" de cada `requirements.md`).
2. 🟡 `src/components/tickets-table.tsx` (usado por M1 a M6) e `src/components/__tests__/tickets-table.test.tsx` não têm unit própria; as units de módulo citam `TicketsTable` sem o caminho do arquivo.
3. 🟡 Migrações 006, 008, 009 e 027 sem citação; a 008 (balde `travel-docs`) sustenta as fotos de M2, M5 e M6.
4. 🟡 Os arquivos de `supabase/` e o `wrangler.jsonc` não foram descritos de forma direta por nenhuma unit; `deploy-e-build` anota que o plugin de build (Cloudflare só no build) está fora do repositório.
5. 🟡 Arquivos de teste só entram quando alguma unit os cita; vários testes existem sem citação (ver tabela n/a).
6. 🟡 Correção feita ao montar esta matriz: `deploy-e-build` dizia que `version-check` não tinha teste, mas `src/lib/__tests__/version-check.test.ts` existe e cobre `clearSiteCacheAndReload`; as três specs da unit foram ajustadas.
7. 🟡 Os arquivos da lista são os rastreados pelo git; arquivos não versionados (por exemplo `.env` real, `dist/`, `node_modules/`) ficam de fora.
