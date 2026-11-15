import { describe, it, expect } from "vitest";
import { formatPrice } from "./format";

describe("formatPrice", () => {
  it("affiche deux décimales avec une virgule", () => {
    expect(formatPrice(1.2)).toBe("1,20 €");
  });

  it("gère les prix entiers", () => {
    expect(formatPrice(3)).toBe("3,00 €");
  });
});