// Row shapes. Field names match the Postgres columns in supabase/migrations,
// so the same object can be stored locally and pushed to the cloud unchanged.

export interface BaseRow {
  id: string;
  tenant_id: string;
  store_id: string;
  created_at: string;
  updated_at: string;
  deleted_at: string | null;
  version: number;
}

export type Role = 'owner' | 'manager' | 'cashier';
export type Unit = 'each' | 'kg' | 'g' | 'l' | 'ml' | 'pack';
export type PaymentMethod = 'cash' | 'card' | 'credit' | 'bank' | 'qr';

export interface Store extends BaseRow {
  name: string;
  address: string;
  phone: string;
  receipt_header: string;
  receipt_footer: string;
}

export interface Staff extends BaseRow {
  name: string;
  role: Role;
  pin_hash: string;
  active: boolean;
  max_discount_pct: number;
}

export interface Category extends BaseRow {
  name: string;
  parent_id: string | null;
}

export interface Product extends BaseRow {
  name: string;
  name_si: string;
  name_ta: string;
  barcode: string;
  extra_barcodes: string[];
  category_id: string | null;
  unit: Unit;
  sold_by_weight: boolean;
  cost_cents: number;
  price_cents: number;
  mrp_cents: number;
  tax_rate: number;
  reorder_level: number;
  active: boolean;
}

export interface Customer extends BaseRow {
  name: string;
  phone: string;
  credit_limit_cents: number;
}

export interface Supplier extends BaseRow {
  name: string;
  phone: string;
}

export type SaleStatus = 'completed' | 'voided' | 'return';

export interface Sale extends BaseRow {
  device_id: string;
  staff_id: string;
  shift_id: string | null;
  bill_no: string;
  customer_id: string | null;
  subtotal_cents: number;
  discount_cents: number;
  tax_cents: number;
  total_cents: number;
  status: SaleStatus;
  original_sale_id: string | null;
  voided_by: string | null;
  void_reason: string | null;
}

export interface SaleItem extends BaseRow {
  sale_id: string;
  line_no: number;
  product_id: string;
  name: string;
  name_local: string;
  qty: number;
  unit: Unit;
  unit_price_cents: number;
  cost_cents: number;
  discount_cents: number;
  tax_rate: number;
  line_total_cents: number;
}

export interface Payment extends BaseRow {
  sale_id: string;
  method: PaymentMethod;
  amount_cents: number;
  tendered_cents: number;
  change_cents: number;
  reference: string;
}

export type StockReason = 'sale' | 'purchase' | 'adjustment' | 'return' | 'wastage' | 'void' | 'opening';

export interface StockMovement extends BaseRow {
  product_id: string;
  qty: number;
  reason: StockReason;
  source_id: string | null;
  note: string;
}

export interface Purchase extends BaseRow {
  supplier_id: string | null;
  invoice_no: string;
  total_cents: number;
  staff_id: string;
}

export interface PurchaseItem extends BaseRow {
  purchase_id: string;
  product_id: string;
  qty: number;
  cost_cents: number;
}

export interface CustomerLedger extends BaseRow {
  customer_id: string;
  amount_cents: number; // + customer owes more (credit sale), - repayment
  sale_id: string | null;
  note: string;
}

export interface Shift extends BaseRow {
  device_id: string;
  staff_id: string;
  opened_at: string;
  closed_at: string | null;
  opening_float_cents: number;
  expected_cash_cents: number | null;
  counted_cash_cents: number | null;
  difference_cents: number | null;
}

export interface AuditLog extends BaseRow {
  staff_id: string;
  approved_by: string | null;
  action: string;
  detail: string;
}

// Local-only tables
export interface OutboxEntry {
  seq?: number;
  table: string;
  row_id: string;
  queued_at: string;
}

export interface HeldBill {
  id: string;
  label: string;
  held_at: string;
  cart: unknown;
}

export interface Meta {
  key: string;
  value: unknown;
}
