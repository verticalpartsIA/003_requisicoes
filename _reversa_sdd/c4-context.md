# C4 — Nível 1: Contexto

> Arquiteto · 🟢 confirmado · 🟡 inferido

```mermaid
C4Context
  title VPRequisições — Contexto do sistema

  Person(solic, "Solicitante", "Qualquer colaborador: cria requisições M1–M6")
  Person(gestor, "Gestor / aprovador designado", "Dá ciência (GESTOR)")
  Person(cot, "Cotador / Comprador", "Cota (V2) e compra (V4)")
  Person(apr, "Aprovador (N1–N3)", "Aprova por alçada (V3)")
  Person(alm, "Almoxarife / Expedição", "Registra recebimento (V5)")
  Person(adm, "Administrador", "Usuários, papéis, alçadas, departamentos")
  Person(cli, "Cliente final", "Preenche o Quadro de Comando (M7) por link")

  System(vpreq, "VPRequisições", "Requisições internas de compra e serviço, de GESTOR a CONCLUÍDO")

  System_Ext(sup, "Supabase", "Auth, Postgres (RLS), Storage, Edge Functions, pg_cron")
  System_Ext(omie, "Omie ERP", "Estoque, custo médio, pedidos de compra, requisição de compra")
  System_Ext(evo, "Evolution API (WhatsApp)", "Instância pv360: avisos e links")
  System_Ext(portal, "Portal vpsistema.com", "SSO (sso-proxy), rastro de acesso, Central de Eventos")
  System_Ext(vpc, "VP Click", "Tarefas por etapa (Supabase próprio)")
  System_Ext(host, "Hostinger (Node/Passenger)", "Hospedagem do app")
  System_Ext(gh, "GitHub / Actions", "Código e deploy por SSH")

  Rel(solic, vpreq, "Cria e acompanha", "HTTPS")
  Rel(gestor, vpreq, "Ciência", "HTTPS")
  Rel(cot, vpreq, "Cota e compra", "HTTPS")
  Rel(apr, vpreq, "Aprova (tela ou link rápido)", "HTTPS")
  Rel(alm, vpreq, "Registra recebimento", "HTTPS")
  Rel(adm, vpreq, "Administra", "HTTPS")
  Rel(cli, vpreq, "Responde formulário por token", "HTTPS")

  Rel(vpreq, sup, "Dados, auth, arquivos", "supabase-js / PostgREST / GoTrue")
  Rel(vpreq, omie, "Consulta e cria requisição de compra", "JSON/HTTPS app_key+secret")
  Rel(vpreq, evo, "Envia texto", "REST + apikey")
  Rel(sup, evo, "Aviso de SLA (pg_net)", "REST")
  Rel(sup, omie, "Sincroniza estoque e pedidos (Edge)", "JSON/HTTPS")
  Rel(portal, vpreq, "Entrega sessão no hash da URL", "#access_token (implicit flow)")
  Rel(vpreq, portal, "enter/exit e eventos de SLA", "HTTPS, track_key / HMAC-SHA256")
  Rel(vpreq, vpc, "Cria/atualiza tarefas", "PostgREST + service key")
  Rel(gh, host, "Deploy", "SSH :65002")
  Rel(host, vpreq, "Executa", "Passenger")
```

## Personas e papéis (🟢)
`solicitante`, gestor (aprovador designado ou de departamento), `cotador`, `comprador`, `aprovador` (tier 1–3), `almoxarife`, `expedicao`, `admin`; cliente final sem conta (M7).

## Fronteiras de confiança
| Fronteira | Proteção | Obs. |
|---|---|---|
| Browser → Supabase | JWT do usuário + RLS | caminho principal |
| Browser → server function | `accessToken` no corpo (quando implementado) | 24 de 40 funções sem verificação |
| Link rápido / M7 | token aleatório (hash no banco) | sem sessão |
| App → Omie | `OMIE_APP_KEY/SECRET` obrigatórias | sem padrão no código desde #128 |
| App → Evolution | `EVOLUTION_APIKEY` | há valores padrão no código (IP; chave em M7) |
| Supabase → Central de Eventos | HMAC-SHA256 (segredo no Vault) | modo sombra |
