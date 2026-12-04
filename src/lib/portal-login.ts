/**
 * Em produção a entrada no app é só pelo portal central (SSO via sso-proxy).
 * O portal sempre devolve o usuário para a raiz do domínio, então o destino
 * de um deep-link (ex.: "/approval?req=..." vindo do WhatsApp) é guardado
 * aqui antes de sair e reaberto quando a sessão chegar.
 */

export const PORTAL_URL = "https://vpsistema.com";

const RETURN_TO_KEY = "vpreq:return-to";
const RETURN_TO_TTL_MS = 30 * 60_000;
const AUTH_PATHS = ["/login", "/reset-password", "/forgot-password"];

export type SignedOutAction = "password-form" | "portal" | "sso-error";

/** O que fazer com quem chega sem sessão a uma rota protegida (ou a /login). */
export function signedOutAction({
  isDev,
  hash,
}: {
  isDev: boolean;
  hash: string;
}): SignedOutAction {
  // O SSO não alcança o localhost (o redirectTo do portal é o de produção).
  if (isDev) return "password-form";
  return hasSsoError(hash) ? "sso-error" : "portal";
}

/** Link mágico expirado ou já usado volta como "#error=..." sem sessão. */
export function hasSsoError(hash: string): boolean {
  const params = new URLSearchParams(hash.replace(/^#/, ""));
  return params.has("error") || params.has("error_code");
}

/** Aceita só caminhos internos, para o destino guardado não virar open redirect. */
function toReturnPath(href: string): string | null {
  if (!href.startsWith("/") || href.startsWith("//") || href.includes("\\")) return null;

  const url = new URL(href, PORTAL_URL);
  if (url.pathname === "/login") {
    const redirect = url.searchParams.get("redirect");
    return redirect && !redirect.startsWith("/login") ? toReturnPath(redirect) : null;
  }

  if (href === "/" || AUTH_PATHS.includes(url.pathname)) return null;
  return href;
}

export function saveReturnTo(href: string, storage: Storage, now: number): void {
  const path = toReturnPath(href);
  if (!path) return;
  // localStorage porque o portal abre o app em uma aba nova.
  storage.setItem(RETURN_TO_KEY, JSON.stringify({ path, expiresAt: now + RETURN_TO_TTL_MS }));
}

export function consumeReturnTo(storage: Storage, now: number): string | null {
  const raw = storage.getItem(RETURN_TO_KEY);
  if (!raw) return null;
  storage.removeItem(RETURN_TO_KEY);

  try {
    const { path, expiresAt } = JSON.parse(raw) as { path?: unknown; expiresAt?: unknown };
    if (typeof path !== "string" || typeof expiresAt !== "number" || now > expiresAt) return null;
    return toReturnPath(path);
  } catch {
    return null;
  }
}
