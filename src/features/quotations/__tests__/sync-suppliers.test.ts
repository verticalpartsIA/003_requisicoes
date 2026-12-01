import { beforeEach, describe, expect, it, vi } from "vitest";

type Call = { table: string; op: string; arg?: unknown };
const calls: Call[] = [];
let storedSuppliers: Array<Record<string, unknown>> = [];

vi.mock("@/lib/supabase-browser", () => {
  const makeBuilder = (table: string) => {
    let op = "select";
    let terminal: "maybeSingle" | "single" | null = null;
    const builder: Record<string, unknown> = {};
    const chain = (name: string, record = false) => {
      builder[name] = (arg?: unknown) => {
        if (record) {
          op = name;
          calls.push({ table, op: name, arg });
        }
        return builder;
      };
    };
    ["update", "delete", "insert", "upsert"].forEach((n) => chain(n, true));
    ["select", "eq", "in", "order", "limit"].forEach((n) => chain(n));
    builder.maybeSingle = () => {
      terminal = "maybeSingle";
      return builder;
    };
    builder.single = () => {
      terminal = "single";
      return builder;
    };
    builder.then = (resolve: (v: unknown) => unknown) => {
      let data: unknown = null;
      if (table === "quotations" && terminal) data = { id: "q1", status: "pending" };
      else if (table === "requisitions" && terminal) data = { id: "r1", ticket_number: "M1-1" };
      else if (table === "quotation_suppliers" && op === "select") data = storedSuppliers;
      return Promise.resolve({ data, error: null }).then(resolve);
    };
    return builder;
  };
  return { supabaseBrowser: { from: (table: string) => makeBuilder(table) } };
});

import { saveQuotationSuppliersClient } from "@/features/quotations/client";

const entry = (name: string, id?: string) => ({
  id,
  name,
  price: "",
  deadline: "",
  notes: "",
  proposalReceived: false,
});

const supplierCalls = (op: string) =>
  calls.filter((c) => c.table === "quotation_suppliers" && c.op === op);

describe("saveQuotationSuppliersClient / syncSuppliers", () => {
  beforeEach(() => {
    calls.length = 0;
    storedSuppliers = [];
  });

  it("1 fornecedor já salvo + 2 novos: novos vão por insert, sem id null", async () => {
    await saveQuotationSuppliersClient("r1", [
      entry("LORENFLEX", "s1"),
      entry("SALES"),
      entry("LEPOX"),
    ]);

    const upserts = supplierCalls("upsert");
    const inserts = supplierCalls("insert");

    expect(upserts).toHaveLength(1);
    expect(upserts[0].arg).toEqual([
      expect.objectContaining({ id: "s1", supplier_name: "LORENFLEX" }),
    ]);

    expect(inserts).toHaveLength(1);
    const inserted = inserts[0].arg as Array<Record<string, unknown>>;
    expect(inserted.map((r) => r.supplier_name)).toEqual(["SALES", "LEPOX"]);
    inserted.forEach((row) => expect(row).not.toHaveProperty("id"));
  });

  it("primeira gravação (todos novos): só insert, sem upsert", async () => {
    await saveQuotationSuppliersClient("r1", [entry("A"), entry("B")]);

    expect(supplierCalls("upsert")).toHaveLength(0);
    expect(supplierCalls("insert")).toHaveLength(1);
  });

  it("todos já salvos: só upsert, sem insert", async () => {
    await saveQuotationSuppliersClient("r1", [entry("A", "s1"), entry("B", "s2")]);

    expect(supplierCalls("upsert")).toHaveLength(1);
    expect(supplierCalls("insert")).toHaveLength(0);
  });
});
