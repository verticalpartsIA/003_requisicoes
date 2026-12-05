import { beforeEach, describe, expect, it } from "vitest";
import {
  PORTAL_URL,
  consumeReturnTo,
  hasSsoError,
  saveReturnTo,
  signedOutAction,
} from "@/lib/portal-login";

const MINUTE = 60_000;
const NOW = 1_800_000_000_000;

describe("portal-login", () => {
  beforeEach(() => localStorage.clear());

  it("aponta para o portal central", () => {
    expect(PORTAL_URL).toBe("https://vpsistema.com");
  });

  describe("signedOutAction", () => {
    it("mantém o formulário de senha só em desenvolvimento", () => {
      expect(signedOutAction({ isDev: true, hash: "" })).toBe("password-form");
    });

    it("em produção manda para o portal", () => {
      expect(signedOutAction({ isDev: false, hash: "" })).toBe("portal");
    });

    it("não redireciona sozinho quando o link do SSO voltou com erro", () => {
      const hash = "#error=access_denied&error_code=otp_expired";
      expect(signedOutAction({ isDev: false, hash })).toBe("sso-error");
    });
  });

  describe("hasSsoError", () => {
    it("reconhece erro devolvido pelo Supabase no hash", () => {
      expect(hasSsoError("#error=access_denied")).toBe(true);
      expect(hasSsoError("#error_code=otp_expired")).toBe(true);
    });

    it("ignora hash de sessão válida ou vazio", () => {
      expect(hasSsoError("#access_token=abc&refresh_token=def")).toBe(false);
      expect(hasSsoError("")).toBe(false);
    });
  });

  describe("destino de retorno", () => {
    it("guarda o deep-link e entrega uma única vez", () => {
      saveReturnTo("/approval?req=123", localStorage, NOW);

      expect(consumeReturnTo(localStorage, NOW + MINUTE)).toBe("/approval?req=123");
      expect(consumeReturnTo(localStorage, NOW + MINUTE)).toBeNull();
    });

    it("extrai o destino de um link antigo para /login", () => {
      saveReturnTo("/login?redirect=%2Fapproval%3Freq%3D123", localStorage, NOW);

      expect(consumeReturnTo(localStorage, NOW)).toBe("/approval?req=123");
    });

    it("expira depois de 30 minutos", () => {
      saveReturnTo("/approval?req=123", localStorage, NOW);

      expect(consumeReturnTo(localStorage, NOW + 31 * MINUTE)).toBeNull();
    });

    it("não apaga um destino guardado quando a nova visita é à raiz", () => {
      saveReturnTo("/approval?req=123", localStorage, NOW);
      saveReturnTo("/", localStorage, NOW);
      saveReturnTo("/login?redirect=%2F", localStorage, NOW);

      expect(consumeReturnTo(localStorage, NOW)).toBe("/approval?req=123");
    });

    it.each([
      "https://exemplo.com/x",
      "//exemplo.com",
      "/\\exemplo.com",
      "/login?redirect=%2F%2Fexemplo.com",
      "/reset-password",
    ])("recusa o destino %s", (href) => {
      saveReturnTo(href, localStorage, NOW);

      expect(consumeReturnTo(localStorage, NOW)).toBeNull();
    });

    it("ignora conteúdo corrompido no storage", () => {
      localStorage.setItem("vpreq:return-to", "{quebrado");

      expect(consumeReturnTo(localStorage, NOW)).toBeNull();
    });
  });
});
