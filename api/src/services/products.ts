export type Product = {
  id: number;
  name: string;
  price: number;
  stock: number;
};

const products: Product[] = [
  { id: 1, name: "Baguette", price: 1.2, stock: 50 },
  { id: 2, name: "Lait demi-écrémé 1L", price: 1.05, stock: 120 },
  { id: 3, name: "Pomes Golden 1kg", price: 2.49, stock: 35 },
  { id: 4, name: "Eau minérale", price: 1.61, stock: 60}
];

export function getProducts(): Product[] {
  return products;
}

export function calculateTotal(items: { price: number; quantity: number }[]): number {
  const total = items.reduce((sum, item) => sum + item.price * item.quantity, 0);
  return Math.round(total * 100) / 100;
}