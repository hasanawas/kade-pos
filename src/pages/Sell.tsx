import { useLiveQuery } from 'dexie-react-hooks';
import { useEffect, useMemo, useRef, useState } from 'react';
import { Link } from 'react-router-dom';
import { ManagerApproval } from '../components/ManagerApproval';
import { Modal } from '../components/Modal';
import { db } from '../lib/db';
import { nowIso, uuid } from '../lib/ids';
import { money, qtyFmt, rs, toCents } from '../lib/money';
import { printReceipt } from '../lib/print';
import { cartTotals, completeSale, emptyCart, lineFromProduct, lineGross, lineTotal, type Cart, type PaymentInput } from '../lib/sales';
import { useSession } from '../lib/session';
import { customerBalance, stockLevels } from '../lib/stock';
import type { PaymentMethod, Product } from '../lib/types';
import { OpenShiftForm } from './Shift';

const CART_KEY = 'pos.cart';

function matches(p: Product, q: string) {
  const s = q.toLowerCase();
  return p.name.toLowerCase().includes(s) || p.name_si.includes(q) || p.name_ta.includes(q) || p.barcode.startsWith(q);
}

export default function Sell() {
  const { staff, shift } = useSession();
  const products = useLiveQuery(() => db.products.filter((p) => p.active && !p.deleted_at).toArray(), [], []);
  const customers = useLiveQuery(() => db.customers.filter((c) => !c.deleted_at).sortBy('name'), [], []);
  const held = useLiveQuery(() => db.held_bills.toArray(), [], []);
  const [cart, setCart] = useState<Cart>(() => {
    try {
      return JSON.parse(sessionStorage.getItem(CART_KEY) ?? '') as Cart;
    } catch {
      return emptyCart();
    }
  });
  const [q, setQ] = useState('');
  const [hi, setHi] = useState(0);
  const [weighFor, setWeighFor] = useState<Product | null>(null);
  const [paying, setPaying] = useState(false);
  const [showHeld, setShowHeld] = useState(false);
  const [browse, setBrowse] = useState(false);
  const [approval, setApproval] = useState<{ reason: string; then: () => void } | null>(null);
  const [toast, setToast] = useState<string>('');
  const [error, setError] = useState('');
  const search = useRef<HTMLInputElement>(null);

  useEffect(() => sessionStorage.setItem(CART_KEY, JSON.stringify(cart)), [cart]);

  const results = useMemo(() => (q.trim().length >= 2 ? products.filter((p) => matches(p, q.trim())).slice(0, 8) : []), [q, products]);
  const totals = cartTotals(cart);

  const focusSearch = () => setTimeout(() => search.current?.focus(), 0);

  useEffect(() => {
    const k = (e: KeyboardEvent) => {
      if (modalOpen) return;
      if (e.key === 'F2') { e.preventDefault(); focusSearch(); }
      if (e.key === 'F4') { e.preventDefault(); if (cart.lines.length) setPaying(true); }
      if (e.key === 'F8') { e.preventDefault(); void hold(); }
    };
    window.addEventListener('keydown', k);
    return () => window.removeEventListener('keydown', k);
  });

  const add = (p: Product, qty = 1) => {
    setError('');
    if (p.sold_by_weight && qty === 1) {
      setWeighFor(p);
      return;
    }
    setCart((c) => {
      const idx = c.lines.findIndex((l) => l.product_id === p.id && !l.sold_by_weight && l.discount_cents === 0);
      if (idx >= 0 && !p.sold_by_weight) {
        const lines = [...c.lines];
        lines[idx] = { ...lines[idx], qty: lines[idx].qty + qty };
        return { ...c, lines };
      }
      return { ...c, lines: [...c.lines, lineFromProduct(p, qty)] };
    });
    setQ('');
    setHi(0);
    focusSearch();
  };

  const onEnter = () => {
    const code = q.trim();
    if (!code) {
      if (cart.lines.length) setPaying(true);
      return;
    }
    const byCode = products.find((p) => p.barcode === code || p.extra_barcodes?.includes(code));
    if (byCode) return add(byCode);
    if (results[hi]) return add(results[hi]);
    setError(`No product with barcode or name "${code}"`);
    setQ('');
  };

  const setLine = (key: string, patch: Partial<Cart['lines'][number]>) =>
    setCart((c) => ({ ...c, lines: c.lines.map((l) => (l.key === key ? { ...l, ...patch } : l)) }));

  const withinLimit = (discount: number, base: number) => base <= 0 || (discount / base) * 100 <= staff.max_discount_pct + 1e-9;

  const [discountFor, setDiscountFor] = useState<{ key: string | null } | null>(null);
  const askDiscount = (key: string | null) => setDiscountFor({ key });
  const discountBase = (key: string | null) => {
    const line = key ? cart.lines.find((l) => l.key === key) : null;
    return line ? lineGross(line) : totals.subtotal - cart.lines.reduce((s, l) => s + l.discount_cents, 0);
  };
  const applyDiscount = (key: string | null, cents: number) => {
    const base = discountBase(key);
    const apply = () => {
      if (key) setLine(key, { discount_cents: cents });
      else setCart((c) => ({ ...c, bill_discount_cents: cents }));
      focusSearch();
    };
    setDiscountFor(null);
    if (withinLimit(cents, base)) apply();
    else setApproval({ reason: `A discount of ${rs(cents)} is above ${staff.name}'s limit of ${staff.max_discount_pct}%.`, then: apply });
  };

  const modalOpen = !!(weighFor || paying || showHeld || browse || approval || discountFor);

  async function hold() {
    if (!cart.lines.length) return;
    const label = cart.customer_id ? customers.find((c) => c.id === cart.customer_id)?.name ?? 'Customer' : `${cart.lines.length} items, ${rs(totals.total)}`;
    await db.held_bills.put({ id: uuid(), label, held_at: nowIso(), cart });
    setCart(emptyCart());
    setToast('Bill put on hold');
    focusSearch();
  }

  const recall = async (id: string) => {
    const h = await db.held_bills.get(id);
    if (!h) return;
    if (cart.lines.length) await hold();
    setCart(h.cart as Cart);
    await db.held_bills.delete(id);
    setShowHeld(false);
    focusSearch();
  };

  if (!shift) {
    return (
      <div className="page narrow">
        <h1>Open a shift to start selling</h1>
        <p className="muted">Count the cash in the drawer and enter it as the opening float.</p>
        <OpenShiftForm />
      </div>
    );
  }

  return (
    <div className="sell">
      <section className="sell-main">
        <div className="search-wrap">
          <input
            ref={search}
            className="search"
            autoFocus
            placeholder="Scan a barcode or type a product name (F2)"
            value={q}
            onChange={(e) => { setQ(e.target.value); setHi(0); setError(''); }}
            onKeyDown={(e) => {
              if (e.key === 'Enter') { e.preventDefault(); onEnter(); }
              if (e.key === 'ArrowDown') { e.preventDefault(); setHi((h) => Math.min(h + 1, results.length - 1)); }
              if (e.key === 'ArrowUp') { e.preventDefault(); setHi((h) => Math.max(h - 1, 0)); }
              if (e.key === 'Escape') setQ('');
            }}
          />
          <button onClick={() => setBrowse(true)}>Browse</button>
          {results.length > 0 && (
            <ul className="results">
              {results.map((p, i) => (
                <li key={p.id} className={i === hi ? 'hi' : ''} onMouseDown={(e) => { e.preventDefault(); add(p); }}>
                  <span>
                    {p.name} <small className="muted">{p.name_si}</small>
                  </span>
                  <span>{rs(p.price_cents)}{p.sold_by_weight ? ' /kg' : ''}</span>
                </li>
              ))}
            </ul>
          )}
        </div>
        {error && <p className="error">{error}</p>}

        <div className="cart">
          {cart.lines.length === 0 ? (
            <div className="empty">
              <p>Scan an item to start a bill.</p>
              <p className="muted small">F2 search · F4 pay · F8 hold · Enter on an empty box pays</p>
            </div>
          ) : (
            <table>
              <thead>
                <tr><th>Item</th><th className="num">Qty</th><th className="num">Price</th><th className="num">Total</th><th /></tr>
              </thead>
              <tbody>
                {cart.lines.map((l) => (
                  <tr key={l.key}>
                    <td>
                      {l.name}
                      {l.name_local && <div className="muted small">{l.name_local}</div>}
                      {l.discount_cents > 0 && <div className="disc small">Discount −{money(l.discount_cents)}</div>}
                    </td>
                    <td className="num qty">
                      {l.sold_by_weight ? (
                        <button className="link" onClick={() => { const p = products.find((x) => x.id === l.product_id); if (p) { setCart((c) => ({ ...c, lines: c.lines.filter((x) => x.key !== l.key) })); setWeighFor(p); } }}>
                          {qtyFmt(l.qty, l.unit)}
                        </button>
                      ) : (
                        <span className="stepper">
                          <button onClick={() => setLine(l.key, { qty: Math.max(1, l.qty - 1) })} aria-label="One less">−</button>
                          <input
                            inputMode="numeric"
                            value={l.qty}
                            onChange={(e) => { const n = Number(e.target.value); if (n > 0) setLine(l.key, { qty: n }); }}
                          />
                          <button onClick={() => setLine(l.key, { qty: l.qty + 1 })} aria-label="One more">+</button>
                        </span>
                      )}
                    </td>
                    <td className="num">{money(l.unit_price_cents)}</td>
                    <td className="num strong">{money(lineTotal(l))}</td>
                    <td className="row-actions">
                      <button className="ghost small" onClick={() => askDiscount(l.key)} title="Discount">%</button>
                      <button className="ghost small danger" onClick={() => setCart((c) => ({ ...c, lines: c.lines.filter((x) => x.key !== l.key) }))} title="Remove">✕</button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          )}
        </div>
      </section>

      <aside className="sell-side">
        <label className="field">
          <span>Customer</span>
          <select value={cart.customer_id ?? ''} onChange={(e) => setCart((c) => ({ ...c, customer_id: e.target.value || null }))}>
            <option value="">Walk-in customer</option>
            {customers.map((c) => <option key={c.id} value={c.id}>{c.name} {c.phone && `· ${c.phone}`}</option>)}
          </select>
        </label>
        <dl className="totals">
          <dt>Items</dt><dd>{Math.round(totals.items * 1000) / 1000}</dd>
          <dt>Subtotal</dt><dd>{money(totals.subtotal)}</dd>
          <dt>
            Discount <button className="link small" onClick={() => askDiscount(null)} disabled={!cart.lines.length}>bill discount</button>
          </dt>
          <dd>{totals.discount ? `−${money(totals.discount)}` : '0.00'}</dd>
        </dl>
        <div className="grand"><span>Total</span><strong>{rs(totals.total)}</strong></div>
        <button className="primary big" disabled={!cart.lines.length} onClick={() => setPaying(true)}>Pay (F4)</button>
        <div className="btn-row">
          <button onClick={() => void hold()} disabled={!cart.lines.length}>Hold (F8)</button>
          <button onClick={() => setShowHeld(true)} disabled={!held.length}>Recall {held.length ? `(${held.length})` : ''}</button>
          <button className="danger" disabled={!cart.lines.length} onClick={() => { if (confirm('Clear this bill?')) { setCart(emptyCart()); focusSearch(); } }}>Clear</button>
        </div>
        {toast && <div className="toast" onAnimationEnd={() => setToast('')}>{toast}</div>}
      </aside>

      {weighFor && (
        <WeighModal
          product={weighFor}
          onClose={() => { setWeighFor(null); focusSearch(); }}
          onAdd={(qty) => { const p = weighFor; setWeighFor(null); add(p, qty); }}
        />
      )}
      {browse && <BrowseModal products={products} onPick={(p) => { setBrowse(false); add(p); }} onClose={() => { setBrowse(false); focusSearch(); }} />}
      {showHeld && (
        <Modal title="Bills on hold" onClose={() => setShowHeld(false)}>
          <ul className="list">
            {held.map((h) => (
              <li key={h.id}>
                <span>{h.label}<br /><small className="muted">{new Date(h.held_at).toLocaleTimeString()}</small></span>
                <span className="btn-row">
                  <button className="primary" onClick={() => void recall(h.id)}>Recall</button>
                  <button className="ghost danger" onClick={() => void db.held_bills.delete(h.id)}>Delete</button>
                </span>
              </li>
            ))}
          </ul>
        </Modal>
      )}
      {paying && (
        <PayModal
          cart={cart}
          total={totals.total}
          onClose={() => { setPaying(false); focusSearch(); }}
          onPaid={async (payments) => {
            const sale = await completeSale(cart, payments, staff.id, shift.id);
            const change = payments.reduce((s, p) => s + p.amount_cents, 0) - totals.total;
            setCart(emptyCart());
            setPaying(false);
            setToast(change > 0 ? `Bill ${sale.bill_no} done. Change ${rs(change)}` : `Bill ${sale.bill_no} done`);
            focusSearch();
            void printReceipt(sale.id);
          }}
        />
      )}
      {discountFor && (
        <DiscountModal
          label={discountFor.key ? cart.lines.find((l) => l.key === discountFor.key)?.name ?? '' : 'Whole bill'}
          base={discountBase(discountFor.key)}
          onClose={() => { setDiscountFor(null); focusSearch(); }}
          onApply={(c) => applyDiscount(discountFor.key, c)}
        />
      )}
      {approval && (
        <ManagerApproval
          reason={approval.reason}
          onClose={() => setApproval(null)}
          onApproved={() => { const then = approval.then; setApproval(null); then(); }}
        />
      )}
      <Link to="/bills" className="sr-only">Bills</Link>
    </div>
  );
}

function WeighModal({ product, onAdd, onClose }: { product: Product; onAdd: (qty: number) => void; onClose: () => void }) {
  const [mode, setMode] = useState<'weight' | 'amount'>('weight');
  const [v, setV] = useState('');
  const per = product.unit === 'g' ? 1000 : 1;
  const qty = mode === 'weight' ? Number(v) / per : product.price_cents > 0 ? toCents(v) / product.price_cents : 0;
  const ok = qty > 0 && Number.isFinite(qty);
  return (
    <Modal title={product.name} onClose={onClose}>
      <p className="muted">{rs(product.price_cents)} per {product.unit === 'g' ? 'kg' : product.unit}</p>
      <div className="seg">
        <button className={mode === 'weight' ? 'on' : ''} onClick={() => setMode('weight')}>By weight</button>
        <button className={mode === 'amount' ? 'on' : ''} onClick={() => setMode('amount')}>By rupee amount</button>
      </div>
      <form onSubmit={(e) => { e.preventDefault(); if (ok) onAdd(Math.round(qty * 1000) / 1000); }}>
        <label className="field">
          <span>{mode === 'weight' ? `Weight in ${product.unit === 'g' ? 'grams' : product.unit}` : 'Amount in Rs'}</span>
          <input autoFocus inputMode="decimal" value={v} onChange={(e) => setV(e.target.value)} placeholder={mode === 'weight' ? 'e.g. 0.750' : 'e.g. 100'} />
        </label>
        {mode === 'weight' && (
          <div className="chips">
            {[0.25, 0.5, 1, 2, 5].map((w) => <button type="button" key={w} onClick={() => setV(String(w * per))}>{w} kg</button>)}
          </div>
        )}
        <p className="big-line">{ok ? `${qtyFmt(Math.round(qty * 1000) / 1000, 'kg')} = ${rs(Math.round(product.price_cents * qty))}` : ' '}</p>
        <button className="primary big" disabled={!ok}>Add to bill</button>
      </form>
    </Modal>
  );
}

function BrowseModal({ products, onPick, onClose }: { products: Product[]; onPick: (p: Product) => void; onClose: () => void }) {
  const cats = useLiveQuery(() => db.categories.filter((c) => !c.deleted_at).toArray(), [], []);
  const [cat, setCat] = useState<string>('');
  const shown = products.filter((p) => !cat || p.category_id === cat).sort((a, b) => a.name.localeCompare(b.name));
  return (
    <Modal title="Browse products" onClose={onClose} wide>
      <div className="chips">
        <button className={!cat ? 'on' : ''} onClick={() => setCat('')}>All</button>
        {cats.map((c) => <button key={c.id} className={cat === c.id ? 'on' : ''} onClick={() => setCat(c.id)}>{c.name}</button>)}
      </div>
      <div className="tiles">
        {shown.map((p) => (
          <button key={p.id} className="tile" onClick={() => onPick(p)}>
            <span className="t-name">{p.name}</span>
            <span className="muted small">{p.name_si}</span>
            <span className="t-price">{rs(p.price_cents)}{p.sold_by_weight ? '/kg' : ''}</span>
          </button>
        ))}
      </div>
    </Modal>
  );
}

const METHODS: { id: PaymentMethod; label: string }[] = [
  { id: 'cash', label: 'Cash' },
  { id: 'card', label: 'Card' },
  { id: 'credit', label: 'Credit (pay later)' },
  { id: 'bank', label: 'Bank transfer' },
  { id: 'qr', label: 'QR' },
];

function PayModal({ cart, total, onPaid, onClose }: { cart: Cart; total: number; onPaid: (p: PaymentInput[]) => Promise<void>; onClose: () => void }) {
  const [payments, setPayments] = useState<PaymentInput[]>([]);
  const [method, setMethod] = useState<PaymentMethod>('cash');
  const [amount, setAmount] = useState('');
  const [ref, setRef] = useState('');
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);
  const paid = payments.reduce((s, p) => s + p.amount_cents, 0);
  const remaining = Math.max(0, total - paid);
  const typed = amount ? toCents(amount) : remaining;
  const customer = useLiveQuery(() => (cart.customer_id ? db.customers.get(cart.customer_id) : undefined), [cart.customer_id]);
  const balance = useLiveQuery(() => (cart.customer_id ? customerBalance(cart.customer_id) : Promise.resolve(0)), [cart.customer_id], 0);
  const levels = useLiveQuery(() => stockLevels(), [], new Map<string, number>());
  const short = cart.lines.filter((l) => (levels.get(l.product_id) ?? 0) < l.qty);

  const addPayment = (cents = typed) => {
    setError('');
    if (!(cents > 0)) return setError('Enter an amount');
    if (method !== 'cash' && cents > remaining) return setError('Only cash can be more than the amount due');
    if (method === 'credit') {
      if (!customer) return setError('Choose a customer on the bill before selling on credit');
      if (customer.credit_limit_cents > 0 && balance + cents > customer.credit_limit_cents)
        return setError(`${customer.name} would owe ${rs(balance + cents)}, above their limit of ${rs(customer.credit_limit_cents)}`);
    }
    if ((method === 'card' || method === 'bank' || method === 'qr') && !ref.trim()) return setError('Enter the reference number from the card machine or slip');
    const next = [...payments, { method, amount_cents: cents, tendered_cents: cents, reference: ref.trim() }];
    setPayments(next);
    setAmount('');
    setRef('');
    if (next.reduce((s, p) => s + p.amount_cents, 0) >= total) void finish(next);
  };

  const finish = async (p: PaymentInput[]) => {
    setBusy(true);
    try {
      await onPaid(p);
    } catch (e) {
      setError(e instanceof Error ? e.message : String(e));
      setBusy(false);
    }
  };

  const quick = [remaining, ...[50000, 100000, 500000].filter((n) => n > remaining)].slice(0, 4);

  return (
    <Modal title={`Pay ${rs(total)}`} onClose={onClose}>
      {short.length > 0 && <p className="note">Stock shows less than sold for: {short.map((l) => l.name).join(', ')}. The sale is allowed; the owner will see it on the low-stock list.</p>}
      <div className="seg wrap">
        {METHODS.map((m) => <button key={m.id} className={method === m.id ? 'on' : ''} onClick={() => setMethod(m.id)}>{m.label}</button>)}
      </div>
      {payments.length > 0 && (
        <ul className="list compact">
          {payments.map((p, i) => (
            <li key={i}><span>{METHODS.find((m) => m.id === p.method)?.label} {p.reference && <small className="muted">#{p.reference}</small>}</span><span>{money(p.amount_cents)}</span></li>
          ))}
          <li className="strong"><span>Still to pay</span><span>{money(remaining)}</span></li>
        </ul>
      )}
      <form onSubmit={(e) => { e.preventDefault(); addPayment(); }}>
        <label className="field">
          <span>{method === 'cash' ? 'Cash received (Rs)' : 'Amount (Rs)'}</span>
          <input autoFocus inputMode="decimal" value={amount} placeholder={money(remaining)} onChange={(e) => setAmount(e.target.value)} />
        </label>
        {method === 'cash' && (
          <div className="chips">
            {quick.map((c, i) => <button type="button" key={i} onClick={() => addPayment(c)}>{i === 0 ? 'Exact' : money(c)}</button>)}
          </div>
        )}
        {method !== 'cash' && method !== 'credit' && (
          <label className="field">
            <span>Reference number</span>
            <input value={ref} onChange={(e) => setRef(e.target.value)} placeholder="Approval code on the slip" />
          </label>
        )}
        {method === 'credit' && customer && <p className="muted">{customer.name} owes {rs(balance)} now{customer.credit_limit_cents ? `, limit ${rs(customer.credit_limit_cents)}` : ''}.</p>}
        {method === 'cash' && typed > remaining && <p className="big-line">Change: {rs(typed - remaining)}</p>}
        {error && <p className="error">{error}</p>}
        <button className="primary big" disabled={busy}>{typed >= remaining ? 'Complete sale (Enter)' : 'Add part payment'}</button>
      </form>
    </Modal>
  );
}

function DiscountModal({ label, base, onApply, onClose }: { label: string; base: number; onApply: (cents: number) => void; onClose: () => void }) {
  const [v, setV] = useState('');
  const [pct, setPct] = useState(false);
  const cents = pct ? Math.round((base * Number(v)) / 100) : toCents(v);
  const ok = v !== '' && cents >= 0 && cents <= base;
  return (
    <Modal title={`Discount: ${label}`} onClose={onClose}>
      <p className="muted">Value before discount: {rs(base)}</p>
      <div className="seg">
        <button className={!pct ? 'on' : ''} onClick={() => setPct(false)}>Rupees</button>
        <button className={pct ? 'on' : ''} onClick={() => setPct(true)}>Percent</button>
      </div>
      <form onSubmit={(e) => { e.preventDefault(); if (ok) onApply(cents); }}>
        <label className="field">
          <span>{pct ? 'Discount %' : 'Discount Rs'}</span>
          <input autoFocus inputMode="decimal" value={v} onChange={(e) => setV(e.target.value)} />
        </label>
        <p className="big-line">{ok ? `−${rs(cents)} → ${rs(base - cents)}` : ' '}</p>
        <div className="btn-row">
          <button type="button" onClick={() => onApply(0)}>Remove discount</button>
          <button className="primary" disabled={!ok}>Apply</button>
        </div>
      </form>
    </Modal>
  );
}
