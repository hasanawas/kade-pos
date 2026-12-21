import { db, getMeta, setMeta, type SyncedTable } from './db';
import type { BaseRow } from './types';

export const uuid = () => crypto.randomUUID();
export const nowIso = () => new Date().toISOString();

export interface ShopContext {
  tenant_id: string;
  store_id: string;
  device_id: string;
  bill_prefix: string;
}

let cached: ShopContext | null = null;

export async function getContext(): Promise<ShopContext> {
  if (cached) return cached;
  const ctx = await getMeta<ShopContext | null>('context', null);
  if (!ctx) throw new Error('Shop is not set up yet');
  cached = ctx;
  return ctx;
}

export async function setContext(ctx: ShopContext) {
  cached = ctx;
  await setMeta('context', ctx);
}

export function clearContextCache() {
  cached = null;
}

/** Fill the hidden shop, branch and sync columns of a new or changed row. */
export async function stamp<T extends object>(row: Partial<T> & Partial<BaseRow>): Promise<T & BaseRow> {
  const ctx = await getContext();
  const now = nowIso();
  return {
    ...(row as T),
    id: row.id ?? uuid(),
    tenant_id: ctx.tenant_id,
    store_id: row.store_id ?? ctx.store_id,
    created_at: row.created_at ?? now,
    updated_at: now,
    deleted_at: row.deleted_at ?? null,
    version: (row.version ?? 0) + 1,
  };
}

/**
 * Save a row and queue it for the cloud. Call inside a Dexie transaction that
 * includes the table and `db.outbox` when several rows must be saved together.
 */
export async function save<T extends object = Record<string, unknown>>(table: SyncedTable, row: Partial<T> & Partial<BaseRow>): Promise<T & BaseRow> {
  const full = await stamp<T>(row);
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  await (db.table(table) as any).put(full);
  await db.outbox.add({ table, row_id: full.id, queued_at: full.updated_at });
  return full;
}

export async function nextBillNo(): Promise<string> {
  const ctx = await getContext();
  const n = (await getMeta<number>('bill_counter', 0)) + 1;
  await setMeta('bill_counter', n);
  return `${ctx.bill_prefix}-${String(n).padStart(6, '0')}`;
}
