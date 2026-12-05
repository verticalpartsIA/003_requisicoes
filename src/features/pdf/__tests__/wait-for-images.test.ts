import { afterEach, describe, expect, it, vi } from "vitest";
import { waitForImages } from "../wait-for-images";

function docWith(imgs: Array<{ complete: boolean }>) {
  const els = imgs.map((i) => {
    const el = new EventTarget() as EventTarget & { complete: boolean };
    el.complete = i.complete;
    return el;
  });
  return { doc: { images: els } as unknown as Document, els };
}

afterEach(() => vi.useRealTimers());

describe("waitForImages", () => {
  it("sem imagens: resolve na hora, sem timer", async () => {
    vi.useFakeTimers();
    const { doc } = docWith([]);
    await waitForImages(doc); // se esperasse um timer, travaria com fake timers
    expect(vi.getTimerCount()).toBe(0);
  });

  it("imagens já completas: resolve na hora", async () => {
    vi.useFakeTimers();
    const { doc } = docWith([{ complete: true }, { complete: true }]);
    await waitForImages(doc);
    expect(vi.getTimerCount()).toBe(0);
  });

  it("espera load e error de todas as pendentes", async () => {
    const { doc, els } = docWith([{ complete: false }, { complete: false }, { complete: true }]);
    let resolved = false;
    const p = waitForImages(doc).then(() => (resolved = true));
    els[0].dispatchEvent(new Event("load"));
    await Promise.resolve();
    expect(resolved).toBe(false);
    els[1].dispatchEvent(new Event("error")); // imagem quebrada não trava
    await p;
    expect(resolved).toBe(true);
  });

  it("respeita o teto de tempo quando a imagem nunca carrega", async () => {
    vi.useFakeTimers();
    const { doc } = docWith([{ complete: false }]);
    let resolved = false;
    const p = waitForImages(doc, 3000).then(() => (resolved = true));
    await vi.advanceTimersByTimeAsync(2999);
    expect(resolved).toBe(false);
    await vi.advanceTimersByTimeAsync(1);
    await p;
    expect(resolved).toBe(true);
  });
});
