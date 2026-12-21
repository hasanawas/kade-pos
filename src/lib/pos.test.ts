import { beforeEach, describe, expect, it } from 'vitest';
import { staffByPin } from './auth';
import { parseCsv } from './csv';
import { db } from './db';
import { completeSale, emptyCart, lineFromProduct, returnItems, voidSale, cartTotals } from './sales';
import { setupShop, wipeDevice } from './setup';
import { closeShift, expectedCash, openShift } from './shifts';
import { customerBalance, stockLevels } from './stock';

async function freshShop(demo = false) {
  await wipeDevice();
  await setupShop({ shopName: 'Test Shop', address: '', phone: '', ownerName: 'Owner', ownerPin: '1234', withDemoData: demo });
  const owner = (await staffByPin('1234'))!;
  return { owner };
}

async function addProduct(name: string, price: number, stock: number, weight = false) {
  const { save } = await import('./ids');
  const p = await save('products', {
    name, name_si: '', name_ta: '', barcode: name, extra_barcodes: [], category_id: null,
    unit: weight ? 'kg' : 'each', sold_by_weight: weight, cost_cents: Math.round(price * 80), price_cents: price * 100,
    mrp_cents: price * 100, tax_rate: 0, reorder_level: 0, active: true,
  });
  await save('stock_movements', { product_id: p.id, qty: stock, reason: 'opening', source_id: null, note: '' });
  return (await db.products.get(p.id))!;
}

describe('sales', () => {
  beforeEach(async () => {
    await wipeDevice();
  });

  it('records a cash sale with change, lowers stock and numbers the bill', async () => {
    const { owner } = await freshShop();
    const soap = await addProduct('Soap', 160, 10);
    const rice = await addProduct('Rice', 260, 50, true);
    const cart = emptyCart();
    cart.lines.push(lineFromProduct(soap, 2), lineFromProduct(rice, 1.5));
    expect(cartTotals(cart).total).toBe(320_00 + 390_00);

    const sale = await completeSale(cart, [{ method: 'cash', amount_cents: 1000_00, tendered_cents: 1000_00 }], owner.id, null);
    expect(sale.bill_no).toBe('A-000001');
    expect(sale.total_cents).toBe(710_00);
    const pay = await db.payments.where('sale_id').equals(sale.id).first();
    expect(pay?.change_cents).toBe(290_00);
    expect(pay?.amount_cents).toBe(710_00);
    const levels = await stockLevels();
    expect(levels.get(soap.id)).toBe(8);
    expect(levels.get(rice.id)).toBe(48.5);
    // Every row is queued for the cloud and carries the hidden shop and branch IDs.
    expect(await db.outbox.count()).toBeGreaterThan(5);
    expect(sale.tenant_id).toBeTruthy();
    expect(sale.store_id).toBeTruthy();
  });

  it('refuses a payment below the total and credit without a customer', async () => {
    const { owner } = await freshShop();
    const soap = await addProduct('Soap', 160, 10);
    const cart = emptyCart();
    cart.lines.push(lineFromProduct(soap, 1));
    await expect(completeSale(cart, [{ method: 'cash', amount_cents: 100_00 }], owner.id, null)).rejects.toThrow();
    await expect(completeSale(cart, [{ method: 'credit', amount_cents: 160_00 }], owner.id, null)).rejects.toThrow(/customer/);
  });

  it('tracks credit sales and voids reverse stock and credit', async () => {
    const { owner } = await freshShop();
    const { save } = await import('./ids');
    const cust = await save('customers', { name: 'Mrs Perera', phone: '', credit_limit_cents: 0 });
    const milk = await addProduct('Milk', 540, 5);
    const cart = emptyCart();
    cart.customer_id = cust.id;
    cart.lines.push(lineFromProduct(milk, 2));
    const sale = await completeSale(cart, [{ method: 'credit', amount_cents: 1080_00 }], owner.id, null);
    expect(await customerBalance(cust.id)).toBe(1080_00);
    await voidSale(sale.id, owner.id, owner.id, 'wrong customer');
    expect(await customerBalance(cust.id)).toBe(0);
    expect((await stockLevels()).get(milk.id)).toBe(5);
    expect((await db.sales.get(sale.id))?.status).toBe('voided');
    await expect(voidSale(sale.id, owner.id, owner.id, 'again')).rejects.toThrow();
  });

  it('returns part of a bill and refunds cash in the shift', async () => {
    const { owner } = await freshShop();
    const shift = await openShift(owner.id, 5000_00);
    const tea = await addProduct('Tea', 450, 10);
    const cart = emptyCart();
    cart.lines.push(lineFromProduct(tea, 3));
    const sale = await completeSale(cart, [{ method: 'cash', amount_cents: 1350_00 }], owner.id, shift.id);
    const items = await db.sale_items.where('sale_id').equals(sale.id).toArray();
    const ret = await returnItems(sale, [{ item: items[0], qty: 1 }], owner.id, owner.id, shift.id, 'damaged');
    expect(ret.total_cents).toBe(-450_00);
    expect((await stockLevels()).get(tea.id)).toBe(8);
    expect(await expectedCash(shift)).toBe(5000_00 + 1350_00 - 450_00);
    const closed = await closeShift(shift, 5900_00);
    expect(closed.difference_cents).toBe(0);
  });

  it('loads the demo shop with history', async () => {
    await freshShop(true);
    expect(await db.products.count()).toBeGreaterThan(50);
    expect(await db.sales.count()).toBeGreaterThan(100);
    expect(await staffByPin('0000')).toBeTruthy();
    expect(await staffByPin('9999')).toBeUndefined();
  });
});

describe('csv', () => {
  it('parses quotes, commas and Sinhala text', () => {
    expect(parseCsv('name,price\n"Rice, samba",260\nසීනි,270\n')).toEqual([['name', 'price'], ['Rice, samba', '260'], ['සීනි', '270']]);
  });
});
