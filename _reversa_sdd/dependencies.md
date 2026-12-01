# Dependências — VPRequisições

> Gerado pelo Scout em 2026-11-29 · Fonte: `package.json` (+ `package-lock.json`, `bun.lockb`) · Commit `02e0eab`

- **Gerenciador:** npm (lockfile `package-lock.json`); existe também `bun.lockb`/`bunfig.toml` (resquício Lovable) 🟡
- **Runtime exigido:** Node ≥ 22.12.0 · módulo ESM (`"type": "module"`)
- Pacote nomeado `tanstack_start_ts` (nome genérico do template) 🟢

## Frameworks centrais 🟢

| Pacote | Versão | Papel |
|---|---|---|
| `@tanstack/react-start` | ^1.167.14 | Framework full-stack (SSR + `createServerFn`) |
| `@tanstack/react-router` | ^1.168.0 | Roteamento por arquivos |
| `@tanstack/router-plugin` | ^1.167.10 | Gera `routeTree.gen.ts` |
| `@tanstack/react-query` | ^5.83.0 | Cache/estado de servidor |
| `@tanstack/react-virtual` | ^3.14.8 | Listas virtualizadas |
| `react` / `react-dom` | ^19.2.0 | UI |
| `vite` | ^7.3.1 | Build/dev |
| `@lovable.dev/vite-tanstack-config` | ^1.4.0 | Config Vite padrão (plugins já embutidos) |
| `@cloudflare/vite-plugin` | ^1.25.5 | Build para Workers (não usado em produção Hostinger) 🟡 |

## Dados e backend 🟢

| Pacote | Versão | Papel |
|---|---|---|
| `@supabase/supabase-js` | ^2.105.1 | Auth, Postgres (RLS), Storage |
| `zod` | ^3.24.2 | Validação |
| `react-hook-form` + `@hookform/resolvers` | ^7.71.2 / ^5.2.2 | Formulários |

## UI 🟢

Tailwind CSS ^4.2.1 (`@tailwindcss/vite`), `tw-animate-css`, `tailwind-merge`, `class-variance-authority`, `clsx`; 27 pacotes `@radix-ui/react-*` (shadcn/ui, 47 componentes em `src/components/ui/`); `lucide-react` ^0.575.0, `sonner` ^2.0.7, `cmdk`, `vaul`, `embla-carousel-react`, `input-otp`, `react-day-picker` ^9.14.0, `react-resizable-panels`, `recharts` ^2.15.4, `date-fns` ^4.1.0.

## PDF 🟢

`html2canvas-pro` ^2.2.1 + `jspdf` ^4.2.1 — geração de PDF 100% no navegador (iframe oculto → canvas → PDF → bucket `requisition-pdfs`).

## Desenvolvimento e qualidade 🟢

| Pacote | Versão |
|---|---|
| `typescript` | ^5.8.3 |
| `vitest` | ^4.1.5 |
| `jsdom` | ^29.1.1 |
| `@testing-library/react` / `jest-dom` / `user-event` | ^16.3.2 / ^6.9.1 / ^14.6.1 |
| `eslint` (+ `typescript-eslint` ^8.56.1, `react-hooks`, `react-refresh`) | ^9.32.0 |
| `prettier` (+ `eslint-plugin-prettier`, `eslint-config-prettier`) | ^3.7.3 |

Observação: o ESLint aplica Prettier como erro de lint.

## Scripts npm 🟢

| Script | Comando |
|---|---|
| `dev` | `vite dev` |
| `build` | `node scripts/build.mjs` |
| `build:dev` | `vite build --mode development` |
| `start` | `node server.js` |
| `preview` | `vite preview` |
| `test` / `test:watch` | `vitest run` / `vitest` |
| `typecheck` | `tsc --noEmit` |
| `lint` / `format` | `eslint .` / `prettier --write .` |

## Dependências externas de runtime (serviços) 🟡

Confirmadas pelo código/CHANGELOG, detalhe a cargo do Arqueólogo/Arquiteto: Supabase (Auth/DB/Storage/Edge/pg_cron/pg_net/Vault), Omie (API ERP), WhatsApp (via MCP/gateway VerticalParts), portal `vpsistema` (SSO, `track-activity`, Central de Eventos `eventos-ingest`), VP Click, Hostinger (Passenger/Node 22).

## Riscos observados 🟡

- `npm install` gerou ruído no lockfile (marcas `dev` de pacotes opcionais por plataforma); usar `npm ci` em CI.
- `npm audit` reporta vulnerabilidades (não detalhadas aqui; fora do escopo do Scout).
- Dois lockfiles (`package-lock.json` e `bun.lockb`) podem divergir.
