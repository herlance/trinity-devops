import { describe, it, expect } from "vitest";
import { calculateTotal, getProducts } from "../src/services/products";

describe("calculateTotal", () => {
  it("additionne prix × quantité", () => {
    expect(calculateTotal([
      { price: 1.2, quantity: 2 },
      { price: 2.49, quantity: 1 },
    ])).toBe(4.89);
  });

  it("renvoie 0 pour un panier vide", () => {
    expect(calculateTotal([])).toBe(0);
  });
});

describe("getProducts", () => {
  it("renvoie des produits avec un prix positif", () => {
    const products = getProducts();
    expect(products.length).toBeGreaterThan(0);
    products.forEach((p) => expect(p.price).toBeGreaterThan(0));
  });
});