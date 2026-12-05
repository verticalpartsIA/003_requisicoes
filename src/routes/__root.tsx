import { useCallback, useEffect, useState } from "react";
import {
  Outlet,
  Link,
  Navigate,
  createRootRoute,
  HeadContent,
  Scripts,
  useRouterState,
  useNavigate,
} from "@tanstack/react-router";
import { SidebarProvider, SidebarTrigger } from "@/components/ui/sidebar";
import { AppSidebar } from "@/components/app-sidebar";
import { Toaster } from "@/components/ui/sonner";
import { AuthProvider, useAuth } from "@/features/auth/auth-context";
import { startVersionCheck } from "@/lib/version-check";
import { trackEnter, trackExit } from "@/lib/track-activity";
import { PortalRedirect, useRestoreReturnTo } from "@/features/auth/portal-redirect";
import { signedOutAction } from "@/lib/portal-login";

import appCss from "../styles.css?url";

function NotFoundComponent() {
  return (
    <div className="flex min-h-screen items-center justify-center bg-background px-4">
      <div className="max-w-md text-center">
        <h1 className="text-7xl font-bold text-foreground">404</h1>
        <h2 className="mt-4 text-xl font-semibold text-foreground">Página não encontrada</h2>
        <p className="mt-2 text-sm text-muted-foreground">
          A página que você procura não existe ou foi movida.
        </p>
        <div className="mt-6">
          <Link
            to="/"
            className="inline-flex items-center justify-center rounded-md bg-primary px-4 py-2 text-sm font-medium text-primary-foreground transition-colors hover:bg-primary/90"
          >
            Início
          </Link>
        </div>
      </div>
    </div>
  );
}

export const Route = createRootRoute({
  head: () => ({
    meta: [
      { charSet: "utf-8" },
      { name: "viewport", content: "width=device-width, initial-scale=1" },
      { title: "VPRequisições — VerticalParts" },
      {
        name: "description",
        content: "Sistema de gestão de compras e requisições da VerticalParts",
      },
      { name: "author", content: "VerticalParts" },
      // A tradução automática do navegador (Edge/Chrome) troca os textos por
      // <font> e o React quebra com "removeChild ... not a child" ao fechar
      // diálogos. O app já é em português: desliga a oferta de tradução.
      { name: "google", content: "notranslate" },
      { property: "og:title", content: "VPRequisições — VerticalParts" },
      {
        property: "og:description",
        content: "Sistema de gestão de compras e requisições da VerticalParts",
      },
      { property: "og:type", content: "website" },
    ],
    links: [
      {
        rel: "stylesheet",
        href: appCss,
      },
    ],
  }),
  shellComponent: RootShell,
  component: RootComponent,
  notFoundComponent: NotFoundComponent,
});

function RootShell({ children }: { children: React.ReactNode }) {
  return (
    <html lang="pt-BR" translate="no">
      <head>
        <HeadContent />
      </head>
      <body>
        {children}
        <Toaster richColors />
        <Scripts />
      </body>
    </html>
  );
}

function RootComponent() {
  useEffect(() => startVersionCheck(), []);

  return (
    <AuthProvider>
      <ProtectedApp />
    </AuthProvider>
  );
}

function ProtectedApp() {
  const { isLoading, session, profile } = useAuth();
  const currentPath = useRouterState({
    select: (state) => state.location.pathname,
  });
  // pathname + querystring (ex.: "/approval?req=..."), pra deep-links de
  // WhatsApp sobreviverem ao redirect de login sem sessão — só pathname
  // perderia o "?req=..." e mandaria o usuário pra lista genérica.
  const currentHref = useRouterState({
    select: (state) => state.location.href,
  });

  // Lido no primeiro render, antes de qualquer navegação interna descartar o hash.
  const [initialHash] = useState(() => (typeof window === "undefined" ? "" : window.location.hash));

  const [bootVideoEnded, setBootVideoEnded] = useState(false);
  useEffect(() => {
    const fallback = setTimeout(() => setBootVideoEnded(true), 12000);
    return () => clearTimeout(fallback);
  }, []);

  // Rastro de acesso cross-sistema (timeline no portal vpsistema): dispara
  // "enter" uma única vez assim que a sessão autenticada resolver, e "exit"
  // em pagehide (preferível a beforeunload por causa do bfcache).
  const userEmail = session?.user?.email ?? null;
  const userName = profile?.full_name ?? userEmail;
  useEffect(() => {
    if (!userEmail) return;

    trackEnter(userEmail, userName);

    const handlePageHide = () => trackExit(userEmail, userName);
    window.addEventListener("pagehide", handlePageHide);
    return () => window.removeEventListener("pagehide", handlePageHide);
  }, [userEmail, userName]);

  const navigate = useNavigate();
  const openHref = useCallback(
    (href: string) => void navigate({ href, replace: true }),
    [navigate],
  );
  useRestoreReturnTo(!isLoading && bootVideoEnded && !!session, currentPath, openHref);

  if (isLoading || !bootVideoEnded) {
    return (
      <div className="flex min-h-screen items-center justify-center bg-background px-4">
        <div className="text-center">
          <p className="text-sm font-bold uppercase tracking-widest text-muted-foreground mb-3">
            Requisições
          </p>
          <video
            src="/boot-video.mp4"
            autoPlay
            muted
            playsInline
            onEnded={() => setBootVideoEnded(true)}
            onError={() => setBootVideoEnded(true)}
            className="w-full max-w-sm mx-auto rounded-xl shadow-lg"
          />
          <p className="font-light text-xl tracking-wide mt-4 text-vp-yellow">
            vprequisicoes.vpsistema.com
          </p>
          <div className="flex items-center justify-center gap-2 mt-4">
            <div className="h-4 w-4 animate-spin rounded-full border-2 border-vp-yellow/30 border-t-vp-yellow" />
            <p className="text-xs text-muted-foreground">Carregando...</p>
          </div>
        </div>
      </div>
    );
  }

  const isPublicRoute =
    currentPath === "/login" ||
    currentPath === "/reset-password" ||
    currentPath.startsWith("/pedido-comando/") ||
    currentPath.startsWith("/aprovar/");

  // Sem sessão: em produção a entrada é pelo portal; o formulário de senha
  // só existe em desenvolvimento.
  if (!session && (!isPublicRoute || currentPath === "/login")) {
    const action = signedOutAction({ isDev: import.meta.env.DEV, hash: initialHash });
    if (action !== "password-form") {
      return <PortalRedirect returnTo={currentHref} ssoError={action === "sso-error"} />;
    }
    if (currentPath !== "/login") {
      return <Navigate to="/login" search={{ redirect: currentHref }} />;
    }
  }

  if (session && currentPath === "/login") {
    return <Navigate to="/" />;
  }

  if (isPublicRoute) {
    return <Outlet />;
  }

  return (
    <SidebarProvider>
      <div className="min-h-screen flex w-full">
        <AppSidebar />
        <div className="flex-1 flex flex-col min-w-0">
          <header className="h-14 flex items-center border-b border-border bg-card px-4 sticky top-0 z-30">
            <SidebarTrigger className="mr-4" />
            <h1 className="text-sm font-semibold text-foreground">VPRequisições</h1>
          </header>
          <main className="flex-1 p-4 md:p-6">
            <Outlet />
          </main>
        </div>
      </div>
    </SidebarProvider>
  );
}
