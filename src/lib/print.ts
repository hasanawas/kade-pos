import { db, getMeta } from './db';
import { money, qtyFmt } from './money';

const esc = (s: string) => s.replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]!);

export interface PrintSettings {
  paper: '58' | '80';
  showLocalNames: boolean;
}

export async function getPrintSettings(): Promise<PrintSettings> {
  const s = await getMeta<Partial<PrintSettings>>('settings', {});
  return { paper: s.paper ?? '80', showLocalNames: s.showLocalNames ?? true };
}

/** Build receipt HTML for a bill. The browser prints it at receipt width, so Sinhala and Tamil print as text the printer would not know. */
export async function receiptHtml(saleId: string, copy = false) {
  const sale = await db.sales.get(saleId);
  if (!sale) throw new Error('Bill not found');
  const [items, payments, store, staff, customer, settings] = await Promise.all([
    db.sale_items.where('sale_id').equals(saleId).sortBy('line_no'),
    db.payments.where('sale_id').equals(saleId).toArray(),
    db.stores.get(sale.store_id),
    db.staff.get(sale.staff_id),
    sale.customer_id ? db.customers.get(sale.customer_id) : Promise.resolve(undefined),
    getPrintSettings(),
  ]);
  const original = sale.original_sale_id ? await db.sales.get(sale.original_sale_id) : undefined;
  const d = new Date(sale.created_at);
  const lines = items
    .map((it) => {
      const local = settings.showLocalNames && it.name_local ? `<div class="r-local">${esc(it.name_local)}</div>` : '';
      const disc = it.discount_cents ? `<div class="r-row r-sub"><span>Discount</span><span>-${money(it.discount_cents)}</span></div>` : '';
      return `<div class="r-item"><div class="r-name">${esc(it.name)}</div>${local}
        <div class="r-row r-sub"><span>${qtyFmt(it.qty, it.unit)} × ${money(it.unit_price_cents)}</span><span>${money(it.line_total_cents)}</span></div>${disc}</div>`;
    })
    .join('');
  const pays = payments
    .map((p) => {
      const ref = p.reference && p.method !== 'cash' ? ` (${esc(p.reference)})` : '';
      const label = { cash: 'Cash', card: 'Card', credit: 'Credit (pay later)', bank: 'Bank transfer', qr: 'QR' }[p.method];
      const shown = p.method === 'cash' ? p.tendered_cents || p.amount_cents : p.amount_cents;
      const change = p.change_cents ? `<div class="r-row"><span>Change</span><span>${money(p.change_cents)}</span></div>` : '';
      return `<div class="r-row"><span>${label}${ref}</span><span>${money(shown)}</span></div>${change}`;
    })
    .join('');
  const title = sale.status === 'return' ? 'RETURN' : sale.status === 'voided' ? 'VOIDED' : '';
  return `<div class="receipt paper-${settings.paper}">
    <div class="r-center r-shop">${esc(store?.name ?? '')}</div>
    ${store?.address ? `<div class="r-center">${esc(store.address)}</div>` : ''}
    ${store?.phone ? `<div class="r-center">Tel: ${esc(store.phone)}</div>` : ''}
    ${store?.receipt_header ? `<div class="r-center">${esc(store.receipt_header)}</div>` : ''}
    <hr/>
    ${title ? `<div class="r-center r-big">${title}</div>` : ''}
    ${copy ? '<div class="r-center">*** COPY ***</div>' : ''}
    <div class="r-row"><span>Bill ${esc(sale.bill_no)}</span><span>${d.toLocaleDateString('en-GB')} ${d.toLocaleTimeString('en-GB', { hour: '2-digit', minute: '2-digit' })}</span></div>
    <div class="r-row"><span>Cashier: ${esc(staff?.name ?? '')}</span></div>
    ${customer ? `<div class="r-row"><span>Customer: ${esc(customer.name)}</span></div>` : ''}
    ${original ? `<div class="r-row"><span>For bill ${esc(original.bill_no)}</span></div>` : ''}
    <hr/>${lines}<hr/>
    <div class="r-row"><span>Subtotal</span><span>${money(sale.subtotal_cents)}</span></div>
    ${sale.discount_cents ? `<div class="r-row"><span>Discount</span><span>-${money(sale.discount_cents)}</span></div>` : ''}
    <div class="r-row r-big"><span>TOTAL (Rs)</span><span>${money(sale.total_cents)}</span></div>
    ${sale.tax_cents ? `<div class="r-row r-sub"><span>Includes tax</span><span>${money(sale.tax_cents)}</span></div>` : ''}
    <hr/>${pays}<hr/>
    <div class="r-center">Items: ${items.length}</div>
    ${store?.receipt_footer ? `<div class="r-center r-foot">${esc(store.receipt_footer).replace(/\n/g, '<br/>')}</div>` : ''}
  </div>`;
}

export async function printReceipt(saleId: string, copy = false) {
  const html = await receiptHtml(saleId, copy);
  let root = document.getElementById('print-root');
  if (!root) {
    root = document.createElement('div');
    root.id = 'print-root';
    document.body.appendChild(root);
  }
  root.innerHTML = html;
  const settings = await getPrintSettings();
  let style = document.getElementById('page-size') as HTMLStyleElement | null;
  if (!style) {
    style = document.createElement('style');
    style.id = 'page-size';
    document.head.appendChild(style);
  }
  style.textContent = `@page { size: ${settings.paper}mm auto; margin: 0; }`;
  // Give the browser a frame to lay out the receipt before the print dialog opens.
  await new Promise((r) => requestAnimationFrame(() => r(null)));
  window.print();
}
