import { describe, it, expect } from "vitest";
import request from "supertest";
import { app } from "../src/app";

describe("API", () => {
  it("GET /health répond 200 et ok", async () => {
    const res = await request(app).get("/health");
    expect(res.status).toBe(200);
    expect(res.body).toEqual({ status: "ok" });
  });

  it("GET /products renvoie une liste", async () => {
    const res = await request(app).get("/products");
    expect(res.status).toBe(200);
    expect(Array.isArray(res.body)).toBe(true);
  });
});