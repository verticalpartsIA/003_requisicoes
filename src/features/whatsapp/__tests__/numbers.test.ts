import { describe, expect, it } from "vitest";
import { uniqueNumbers } from "@/features/whatsapp/numbers";

describe("uniqueNumbers", () => {
  it("o mesmo aparelho escrito de jeitos diferentes recebe uma vez só", () => {
    expect(uniqueNumbers(["(11) 90000-0001", "11900000001", "11 90000 0002"])).toEqual([
      "11900000001",
      "11900000002",
    ]);
  });

  it("ignora vazios e nulos", () => {
    expect(uniqueNumbers(["", null, undefined, "  ", "11900000003"])).toEqual(["11900000003"]);
  });

  it("lista vazia continua vazia", () => {
    expect(uniqueNumbers([])).toEqual([]);
  });
});
