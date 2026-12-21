import { db } from './db';

/** Stock is the sum of all movements for a product (never stored as a single number). */
export async function stockLevels(): Promise<Map<string, number>> {
  const map = new Map<string, number>();
  await db.stock_movements.each((m) => {
    if (m.deleted_at) return;
    map.set(m.product_id, (map.get(m.product_id) ?? 0) + m.qty);
  });
  for (const [k, v] of map) map.set(k, Math.round(v * 1000) / 1000);
  return map;
}

export async function customerBalances(): Promise<Map<string, number>> {
  const map = new Map<string, number>();
  await db.customer_ledger.each((e) => {
    map.set(e.customer_id, (map.get(e.customer_id) ?? 0) + e.amount_cents);
  });
  return map;
}

export async function customerBalance(customerId: string) {
  const rows = await db.customer_ledger.where('customer_id').equals(customerId).toArray();
  return rows.reduce((s, r) => s + r.amount_cents, 0);
}
