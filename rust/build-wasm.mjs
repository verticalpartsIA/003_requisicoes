// Compila rust/quote-total para WASM e gera src/lib/quote-total-wasm.generated.ts
// com o binário embutido em base64 (sem plugin de Vite, funciona no SSR Node e
// no navegador). Rodar SÓ quando o Rust mudar; o resultado é commitado, então o
// build da Hostinger NÃO precisa de Rust. Requer: rustup target add wasm32-unknown-unknown
import { execFileSync } from "node:child_process";
import { readFileSync, writeFileSync } from "node:fs";
import { createHash } from "node:crypto";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));
const crate = join(here, "quote-total");
execFileSync("cargo", ["build", "--release", "--target", "wasm32-unknown-unknown"], {
  cwd: crate,
  stdio: "inherit",
});
const wasm = readFileSync(join(crate, "target/wasm32-unknown-unknown/release/quote_total.wasm"));
const sha = createHash("sha256").update(wasm).digest("hex").slice(0, 12);
const out =
  `// GERADO por rust/build-wasm.mjs a partir de rust/quote-total — não editar.\n` +
  `// wasm sha256: ${sha} (${wasm.length} bytes)\n` +
  `export const QUOTE_TOTAL_WASM_BASE64 =\n  "${wasm.toString("base64")}";\n`;
writeFileSync(join(here, "../src/lib/quote-total-wasm.generated.ts"), out);
console.log(`[wasm] ${wasm.length} bytes, sha256 ${sha}`);
