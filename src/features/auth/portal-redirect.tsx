import { useEffect } from "react";
import { PORTAL_URL, consumeReturnTo, saveReturnTo } from "@/lib/portal-login";

function replaceLocation(url: string) {
  window.location.replace(url);
}

/**
 * O SSO sempre devolve o usuário para a raiz. Quando a sessão chega ali,
 * reabre o destino guardado antes da ida ao portal.
 */
export function useRestoreReturnTo(
  ready: boolean,
  currentPath: string,
  go: (href: string) => void,
) {
  useEffect(() => {
    if (!ready || currentPath !== "/") return;
    const target = consumeReturnTo(window.localStorage, Date.now());
    if (target) go(target);
  }, [ready, currentPath, go]);
}

export function PortalRedirect({
  returnTo,
  ssoError,
  leave = replaceLocation,
}: {
  returnTo: string;
  ssoError: boolean;
  leave?: (url: string) => void;
}) {
  useEffect(() => {
    saveReturnTo(returnTo, window.localStorage, Date.now());
    // Com erro de SSO não redireciona sozinho: o usuário precisa ver o motivo.
    if (!ssoError) leave(PORTAL_URL);
  }, [leave, returnTo, ssoError]);

  return (
    <div className="flex min-h-screen items-center justify-center bg-background px-4">
      <div className="max-w-sm text-center">
        <h1 className="text-lg font-semibold text-foreground">
          {ssoError ? "Não foi possível entrar" : "Redirecionando ao portal..."}
        </h1>
        <p className="mt-2 text-sm text-muted-foreground">
          {ssoError
            ? "O link de acesso expirou ou já foi usado. Volte ao portal e clique em Requisições novamente."
            : "O acesso ao VPRequisições é feito pelo portal vpsistema.com. Entre lá e clique em Requisições."}
        </p>
        <a
          href={PORTAL_URL}
          className="mt-6 inline-flex items-center justify-center rounded-md bg-primary px-4 py-2 text-sm font-medium text-primary-foreground transition-colors hover:bg-primary/90"
        >
          Voltar ao portal
        </a>
      </div>
    </div>
  );
}
