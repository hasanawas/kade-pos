import Dexie, { type Table } from 'dexie';
import type {
  AuditLog, Category, Customer, CustomerLedger, HeldBill, Meta, OutboxEntry, Payment,
  Product, Purchase, PurchaseItem, Sale, SaleItem, Shift, Staff, StockMovement, Store, Supplier,
} from './types';

export class PosDB extends Dexie {
  stores!: Table<Store, string>;
  staff!: Table<Staff, string>;
  categories!: Table<Category, string>;
  products!: Table<Product, string>;
  customers!: Table<Customer, string>;
  suppliers!: Table<Supplier, string>;
  sales!: Table<Sale, string>;
  sale_items!: Table<SaleItem, string>;
  payments!: Table<Payment, string>;
  stock_movements!: Table<StockMovement, string>;
  purchases!: Table<Purchase, string>;
  purchase_items!: Table<PurchaseItem, string>;
  customer_ledger!: Table<CustomerLedger, string>;
  shifts!: Table<Shift, string>;
  audit_log!: Table<AuditLog, string>;
  outbox!: Table<OutboxEntry, number>;
  held_bills!: Table<HeldBill, string>;
  meta!: Table<Meta, string>;

  constructor(name = 'grocery-pos') {
    super(name);
    this.version(1).stores({
      stores: 'id, updated_at',
      staff: 'id, updated_at',
      categories: 'id, updated_at',
      products: 'id, barcode, *extra_barcodes, name, category_id, updated_at',
      customers: 'id, name, phone, updated_at',
      suppliers: 'id, updated_at',
      sales: 'id, created_at, bill_no, customer_id, shift_id, staff_id, original_sale_id, updated_at',
      sale_items: 'id, sale_id, product_id, line_no, created_at, updated_at',
      payments: 'id, sale_id, created_at, updated_at',
      stock_movements: 'id, product_id, created_at, updated_at',
      purchases: 'id, created_at, updated_at',
      purchase_items: 'id, purchase_id, product_id, updated_at',
      customer_ledger: 'id, customer_id, created_at, updated_at',
      shifts: 'id, device_id, closed_at, opened_at, updated_at',
      audit_log: 'id, created_at, updated_at',
      outbox: '++seq, table, row_id',
      held_bills: 'id',
      meta: 'key',
    });
  }
}

export const db = new PosDB();

/** Tables that are copied to and from the cloud. Order matters for pushes (parents first). */
export const SYNCED_TABLES = [
  'stores', 'staff', 'categories', 'products', 'customers', 'suppliers',
  'shifts', 'sales', 'sale_items', 'payments', 'stock_movements',
  'purchases', 'purchase_items', 'customer_ledger', 'audit_log',
] as const;
export type SyncedTable = (typeof SYNCED_TABLES)[number];

export async function getMeta<T>(key: string, fallback: T): Promise<T> {
  const m = await db.meta.get(key);
  return (m?.value as T) ?? fallback;
}

export async function setMeta(key: string, value: unknown) {
  await db.meta.put({ key, value });
}
