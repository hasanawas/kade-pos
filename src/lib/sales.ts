import { db } from './db';
import { getContext, nextBillNo, nowIso, save, uuid } from './ids';
import { inclusiveTax } from './money';
import type { PaymentMethod, Product, Sale, SaleItem, Unit } from './types';

export interface CartLine {
  key: string;
  product_id: string;
  name: string;
  name_local: string;
  unit: Unit;
  sold_by_weight: boolean;
  qty: number;
  unit_price_cents: number;
  cost_cents: number;
  tax_rate: number;
  discount_cents: number;
}

export interface Cart {
  lines: CartLine[];
  bill_discount_cents: number;
  customer_id: string | null;
}

export interface PaymentInput {
  method: PaymentMethod;
  amount_cents: number;
  tendered_cents?: number;
  reference?: string;
}

export const emptyCart = (): Cart => ({ lines: [], bill_discount_cents: 0, customer_id: null });

export function lineFromProduct(p: Product, qty = 1): CartLine {
  return {
    key: uuid(),
    product_id: p.id,
    name: p.name,
    name_local: p.name_si || p.name_ta || '',
    unit: p.unit,
    sold_by_weight: p.sold_by_weight,
    qty,
    unit_price_cents: p.price_cents,
    cost_cents: p.cost_cents,
    tax_rate: p.tax_rate,
    discount_cents: 0,
  };
}

export const lineGross = (l: CartLine) => Math.round(l.unit_price_cents * l.qty);
export const lineTotal = (l: CartLine) => lineGross(l) - l.discount_cents;

export function cartTotals(cart: Cart) {
  const subtotal = cart.lines.reduce((s, l) => s + lineGross(l), 0);
  const lineDiscounts = cart.lines.reduce((s, l) => s + l.discount_cents, 0);
  const discount = lineDiscounts + cart.bill_discount_cents;
  const total = Math.max(0, subtotal - discount);
  // Spread the bill discount across lines by value to work out included tax.
  const afterLine = subtotal - lineDiscounts;
  const tax = cart.lines.reduce((s, l) => {
    const share = afterLine > 0 ? lineTotal(l) - (cart.bill_discount_cents * lineTotal(l)) / afterLine : 0;
    return s + inclusiveTax(Math.round(share), l.tax_rate);
  }, 0);
  const items = cart.lines.reduce((s, l) => s + (l.sold_by_weight ? 1 : l.qty), 0);
  return { subtotal, discount, total, tax, items };
}

/** Write a finished bill, its lines, payments, stock and credit entries in one local transaction. */
export async function completeSale(
  cart: Cart,
  payments: PaymentInput[],
  staffId: string,
  shiftId: string | null,
): Promise<Sale> {
  const t = cartTotals(cart);
  const paid = payments.reduce((s, p) => s + p.amount_cents, 0);
  if (cart.lines.length === 0) throw new Error('The bill is empty');
  if (paid < t.total) throw new Error('Payment is less than the bill total');
  const credit = payments.filter((p) => p.method === 'credit').reduce((s, p) => s + p.amount_cents, 0);
  if (credit > 0 && !cart.customer_id) throw new Error('Choose a customer for a credit sale');

  const ctx = await getContext();
  return db.transaction('rw', [db.sales, db.sale_items, db.payments, db.stock_movements, db.customer_ledger, db.outbox, db.meta], async () => {
    const saleId = uuid();
    const sale = await save<Sale>('sales', {
      id: saleId,
      device_id: ctx.device_id,
      staff_id: staffId,
      shift_id: shiftId,
      bill_no: await nextBillNo(),
      customer_id: cart.customer_id,
      subtotal_cents: t.subtotal,
      discount_cents: t.discount,
      tax_cents: t.tax,
      total_cents: t.total,
      status: 'completed',
      original_sale_id: null,
      voided_by: null,
      void_reason: null,
    } as Sale);

    for (const [i, l] of cart.lines.entries()) {
      await save<SaleItem>('sale_items', {
        sale_id: saleId,
        line_no: i + 1,
        product_id: l.product_id,
        name: l.name,
        name_local: l.name_local,
        qty: l.qty,
        unit: l.unit,
        unit_price_cents: l.unit_price_cents,
        cost_cents: l.cost_cents,
        discount_cents: l.discount_cents,
        tax_rate: l.tax_rate,
        line_total_cents: lineTotal(l),
      } as SaleItem);
      await save('stock_movements', { product_id: l.product_id, qty: -l.qty, reason: 'sale', source_id: saleId, note: '' });
    }

    // Change is only given from cash, and only on the last cash payment.
    let overpay = paid - t.total;
    for (const p of [...payments].reverse()) {
      let change = 0;
      if (p.method === 'cash' && overpay > 0) {
        change = Math.min(overpay, p.amount_cents);
        overpay -= change;
      }
      await save('payments', {
        sale_id: saleId,
        method: p.method,
        amount_cents: p.amount_cents - change,
        tendered_cents: p.tendered_cents ?? p.amount_cents,
        change_cents: change,
        reference: p.reference ?? '',
      });
    }

    if (credit > 0 && cart.customer_id) {
      await save('customer_ledger', { customer_id: cart.customer_id, amount_cents: credit, sale_id: saleId, note: `Credit bill ${sale.bill_no}` });
    }
    return sale;
  });
}

/** Cancel a completed bill: put stock back, reverse credit, mark it voided, and log who approved it. */
export async function voidSale(saleId: string, staffId: string, approvedBy: string, reason: string) {
  return db.transaction('rw', [db.sales, db.sale_items, db.payments, db.stock_movements, db.customer_ledger, db.audit_log, db.outbox], async () => {
    const sale = await db.sales.get(saleId);
    if (!sale) throw new Error('Bill not found');
    if (sale.status !== 'completed') throw new Error('Only a completed bill can be voided');
    const returns = await db.sales.where('original_sale_id').equals(saleId).count();
    if (returns > 0) throw new Error('This bill has returns. Use a return instead of a void.');
    const items = await db.sale_items.where('sale_id').equals(saleId).toArray();
    for (const it of items) {
      await save('stock_movements', { product_id: it.product_id, qty: it.qty, reason: 'void', source_id: saleId, note: reason });
    }
    const credit = (await db.customer_ledger.where('customer_id').equals(sale.customer_id ?? '').toArray()).filter((e) => e.sale_id === saleId);
    for (const c of credit) {
      await save('customer_ledger', { customer_id: c.customer_id, amount_cents: -c.amount_cents, sale_id: saleId, note: `Void of ${sale.bill_no}` });
    }
    await save('sales', { ...sale, status: 'voided', voided_by: approvedBy, void_reason: reason });
    await save('audit_log', { staff_id: staffId, approved_by: approvedBy, action: 'void', detail: `${sale.bill_no}: ${reason}` });
  });
}

export interface ReturnLine {
  item: SaleItem;
  qty: number;
}

/** Return items from a past bill. Creates a new bill with negative lines, refunded in cash or to credit. */
export async function returnItems(original: Sale, lines: ReturnLine[], staffId: string, approvedBy: string, shiftId: string | null, reason: string) {
  const ctx = await getContext();
  const picked = lines.filter((l) => l.qty > 0);
  if (picked.length === 0) throw new Error('Choose at least one item to return');
  return db.transaction('rw', [db.sales, db.sale_items, db.payments, db.stock_movements, db.customer_ledger, db.audit_log, db.outbox, db.meta], async () => {
    const saleId = uuid();
    let total = 0;
    let tax = 0;
    for (const { item, qty } of picked) {
      const value = Math.round((item.line_total_cents * qty) / item.qty);
      total += value;
      tax += inclusiveTax(value, item.tax_rate);
    }
    const sale = await save<Sale>('sales', {
      id: saleId,
      device_id: ctx.device_id,
      staff_id: staffId,
      shift_id: shiftId,
      bill_no: await nextBillNo(),
      customer_id: original.customer_id,
      subtotal_cents: -total,
      discount_cents: 0,
      tax_cents: -tax,
      total_cents: -total,
      status: 'return',
      original_sale_id: original.id,
      voided_by: null,
      void_reason: reason,
    } as Sale);
    for (const { item, qty } of picked) {
      const value = Math.round((item.line_total_cents * qty) / item.qty);
      await save('sale_items', { ...item, id: uuid(), created_at: undefined, version: 0, sale_id: saleId, qty: -qty, discount_cents: 0, line_total_cents: -value });
      await save('stock_movements', { product_id: item.product_id, qty, reason: 'return', source_id: saleId, note: reason });
    }
    const paidByCredit = (await db.payments.where('sale_id').equals(original.id).toArray()).some((p) => p.method === 'credit');
    if (paidByCredit && original.customer_id) {
      await save('customer_ledger', { customer_id: original.customer_id, amount_cents: -total, sale_id: saleId, note: `Return on ${original.bill_no}` });
      await save('payments', { sale_id: saleId, method: 'credit', amount_cents: -total, tendered_cents: 0, change_cents: 0, reference: '' });
    } else {
      await save('payments', { sale_id: saleId, method: 'cash', amount_cents: -total, tendered_cents: 0, change_cents: 0, reference: 'refund' });
    }
    await save('audit_log', { staff_id: staffId, approved_by: approvedBy, action: 'return', detail: `${sale.bill_no} returns items from ${original.bill_no}: ${reason}` });
    return sale;
  });
}

export async function returnedQtyByItem(originalId: string): Promise<Map<string, number>> {
  const returns = await db.sales.where('original_sale_id').equals(originalId).toArray();
  const map = new Map<string, number>();
  for (const r of returns) {
    const items = await db.sale_items.where('sale_id').equals(r.id).toArray();
    for (const it of items) map.set(it.product_id, (map.get(it.product_id) ?? 0) + -it.qty);
  }
  return map;
}

export const startOfDay = (d = new Date()) => {
  const x = new Date(d);
  x.setHours(0, 0, 0, 0);
  return x;
};

export const nowStamp = nowIso;
