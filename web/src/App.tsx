import { useEffect, useState } from "react";
import { formatPrice } from "./utils/format";

type Product = {
  id: number;
  name: string;
  price: number;
  stock: number;
};

const API_URL = import.meta.env.VITE_API_URL ?? "http://localhost:3000";

export default function App() {
  const [products, setProducts] = useState<Product[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    fetch(`${API_URL}/products`)
      .then((res) => {
        if (!res.ok) throw new Error(`Erreur ${res.status}`);
        return res.json();
      })
      .then(setProducts)
      .catch((err) => setError(err.message))
      .finally(() => setLoading(false));
  }, []);

  return (
    <main className="min-h-screen bg-gray-50 p-8">
      <h1 className="mb-6 text-2xl font-bold">Trinity · Produits</h1>

      {loading && <p>Chargement…</p>}
      {error && <p className="text-red-600">Impossible de joindre l'API : {error}</p>}

      <ul className="grid gap-4 sm:grid-cols-3">
        {products.map((p) => (
          <li key={p.id} className="rounded-lg bg-white p-4 shadow">
            <p className="font-semibold">{p.name}</p>
            <p>{formatPrice(p.price)}</p>
            <p className="text-sm text-gray-500">Stock : {p.stock}</p>
          </li>
        ))}
      </ul>
    </main>
  );
}