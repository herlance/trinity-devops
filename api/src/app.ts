import express from "express";
import cors from "cors";
import { getProducts } from "./services/products";

export const app = express();

app.use(cors());
app.use(express.json());

app.get("/health", (_req, res) => {
  res.status(200).json({ status: "ok" });
});

app.get("/products", (_req, res) => {
  res.json(getProducts());
});