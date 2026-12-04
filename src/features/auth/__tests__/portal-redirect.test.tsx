import { render, renderHook, screen } from "@testing-library/react";
import { beforeEach, describe, expect, it, vi } from "vitest";
import { PortalRedirect, useRestoreReturnTo } from "@/features/auth/portal-redirect";
import { consumeReturnTo, saveReturnTo } from "@/lib/portal-login";

describe("PortalRedirect", () => {
  beforeEach(() => localStorage.clear());

  it("guarda o destino e sai para o portal", () => {
    const leave = vi.fn();

    render(<PortalRedirect returnTo="/approval?req=123" ssoError={false} leave={leave} />);

    expect(leave).toHaveBeenCalledWith("https://vpsistema.com");
    expect(consumeReturnTo(localStorage, Date.now())).toBe("/approval?req=123");
    expect(screen.queryByLabelText("Senha")).toBeNull();
  });

  it("com erro de SSO explica e espera o clique", () => {
    const leave = vi.fn();

    render(<PortalRedirect returnTo="/" ssoError leave={leave} />);

    expect(leave).not.toHaveBeenCalled();
    expect(screen.getByRole("link", { name: "Voltar ao portal" })).toHaveAttribute(
      "href",
      "https://vpsistema.com",
    );
  });
});

describe("useRestoreReturnTo", () => {
  beforeEach(() => localStorage.clear());

  it("reabre o destino quando a sessão chega pela raiz", () => {
    saveReturnTo("/approval?req=123", localStorage, Date.now());
    const go = vi.fn();

    const { rerender } = renderHook(({ ready }) => useRestoreReturnTo(ready, "/", go), {
      initialProps: { ready: false },
    });
    expect(go).not.toHaveBeenCalled();

    rerender({ ready: true });

    expect(go).toHaveBeenCalledTimes(1);
    expect(go).toHaveBeenCalledWith("/approval?req=123");
  });

  it("não desvia quem abriu outra página", () => {
    saveReturnTo("/approval?req=123", localStorage, Date.now());
    const go = vi.fn();

    renderHook(() => useRestoreReturnTo(true, "/quoting", go));

    expect(go).not.toHaveBeenCalled();
  });
});
