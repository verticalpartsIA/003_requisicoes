# ADR-009 — SSO com o portal vpsistema via `sso-proxy` e fluxo implícito

- **Status:** Aceita
- **Data aproximada:** 2026-10-01 (reconstruída pelo histórico do Git)
- **Confiança:** 🟢
- **Natureza:** ADR retroativo — decisão inferida do código, dos commits e dos relatórios; não há registro original da decisão.

## Contexto
O usuário logado no portal deve entrar direto no VPRequisições.

## Decisão
O portal gera um magic link (`auth.admin.generateLink`) por Edge Function `sso-proxy` e entrega `#access_token=` no hash; o cliente usa `createClient` com `flowType: "implicit"` e `detectSessionInUrl`. São **projetos Supabase distintos** — cookie compartilhado não funciona.

## Evidências
Commits 3769efa (tentativa com cookie compartilhado), f4538b0 (reversão); relatórios 2026-09-16 e 2026-10-01.

## Consequências
Mudar o `flowType` para PKCE quebra o SSO sem aviso. O tema é frágil a atualizações do `supabase-js`. O rastro de acesso (`track-activity`) é outro mecanismo, de telemetria.
