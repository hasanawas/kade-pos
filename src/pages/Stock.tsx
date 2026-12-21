import { useLiveQuery } from 'dexie-react-hooks';
import { useState } from 'react';
import { db } from '../lib/db';
import { save, uuid } from '../lib/ids';
import { fromCents, money, rs, toCents } from '../lib/money';
import { useSession } from '../lib/session';
import { stockLevels } from '../lib/stock';
import type { Product, StockReason, Supplier } from '../lib/types';

type Tab = 'levels' | 'receive' | 'adjust' | 'history';

export default function Stock() {
  const [tab, setTab] = useState<Tab>('levels');
  return (
    <div className="page">
      <div className="page-head">
        <h1>Stock</h1>
        <div className="seg">
          {(['levels', 'receive', 'adjust', 'history'] as Tab[]).map((t) => (
            <button key={t} className={tab === t ? 'on' : ''} onClick={() => setTab(t)}>
              {{ levels: 'Stock levels', receive: 'Receive goods', adjust: 'Adjust / wastage', history: 'History' }[t]}
            </button>
          ))}
        </div>
      </div>
      {tab === 'levels' && <Levels />}
      {tab === 'receive' && <Receive onDone={() => setTab('levels')} />}
      {tab === 'adjust' && <Adjust />}
      {tab === 'history' && <History />}
    </div>
  );
}

function Levels() {
  const products = useLiveQuery(() => db.products.filter((p) => !p.deleted_at).sortBy('name'), [], []);
  const levels = useLiveQuery(() => stockLevels(), [], new Map<string, number>());
  const [filter, setFilter] = useState<'all' | 'low' | 'negative'>('low');
  const rows = products.map((p) => ({ p, qty: levels.get(p.id) ?? 0 }));
  const shown = rows.filter(({ p, qty }) => filter === 'all' || (filter === 'low' ? qty <= p.reorder_level : qty < 0));
  const costValue = rows.reduce((s, r) => s + Math.max(0, r.qty) * r.p.cost_cents, 0);
  const saleValue = rows.reduce((s, r) => s + Math.max(0, r.qty) * r.p.price_cents, 0);
  const low = rows.filter(({ p, qty }) => qty <= p.reorder_level).length;
  const neg = rows.filter(({ qty }) => qty < 0).length;
  return (
    <>
      <div className="kpis">
        <div className="kpi"><span>Stock value at cost</span><strong>{rs(Math.round(costValue))}</strong></div>
        <div className="kpi"><span>Stock value at selling price</span><strong>{rs(Math.round(saleValue))}</strong></div>
        <div className="kpi"><span>Low stock</span><strong>{low}</strong></div>
        <div className={`kpi ${neg ? 'warn' : ''}`}><span>Needs attention (below zero)</span><strong>{neg}</strong></div>
      </div>
      <div className="seg">
        <button className={filter === 'low' ? 'on' : ''} onClick={() => setFilter('low')}>Low stock</button>
        <button className={filter === 'negative' ? 'on' : ''} onClick={() => setFilter('negative')}>Below zero</button>
        <button className={filter === 'all' ? 'on' : ''} onClick={() => setFilter('all')}>All</button>
      </div>
      <table className="data">
        <thead><tr><th>Product</th><th className="num">In stock</th><th className="num">Reorder at</th><th className="num">Value at cost</th></tr></thead>
        <tbody>
          {shown.map(({ p, qty }) => (
            <tr key={p.id}>
              <td>{p.name}</td>
              <td className={`num ${qty <= p.reorder_level ? 'bad' : ''}`}>{qty} {p.unit !== 'each' ? p.unit : ''}</td>
              <td className="num">{p.reorder_level}</td>
              <td className="num">{money(Math.round(Math.max(0, qty) * p.cost_cents))}</td>
            </tr>
          ))}
          {shown.length === 0 && <tr><td colSpan={4} className="muted">Nothing here.</td></tr>}
        </tbody>
      </table>
    </>
  );
}

function ProductPicker({ products, onPick }: { products: Product[]; onPick: (p: Product) => void }) {
  const [q, setQ] = useState('');
  const s = q.trim().toLowerCase();
  const res = s.length >= 2 ? products.filter((p) => p.barcode === q.trim() || p.name.toLowerCase().includes(s)).slice(0, 6) : [];
  return (
    <div className="search-wrap">
      <input
        className="search"
        placeholder="Scan or type a product to add"
        value={q}
        onChange={(e) => setQ(e.target.value)}
        onKeyDown={(e) => {
          if (e.key === 'Enter') {
            e.preventDefault();
            const exact = products.find((p) => p.barcode === q.trim());
            const pick = exact ?? res[0];
            if (pick) { onPick(pick); setQ(''); }
          }
        }}
      />
      {res.length > 0 && (
        <ul className="results">
          {res.map((p) => <li key={p.id} onMouseDown={(e) => { e.preventDefault(); onPick(p); setQ(''); }}><span>{p.name}</span><span className="muted">cost {money(p.cost_cents)}</span></li>)}
        </ul>
      )}
    </div>
  );
}

interface GrnLine { key: string; product: Product; qty: string; cost: string }

function Receive({ onDone }: { onDone: () => void }) {
  const { staff } = useSession();
  const products = useLiveQuery(() => db.products.filter((p) => !p.deleted_at).toArray(), [], []);
  const suppliers = useLiveQuery(() => db.suppliers.filter((s) => !s.deleted_at).sortBy('name'), [], []);
  const [supplier, setSupplier] = useState('');
  const [invoice, setInvoice] = useState('');
  const [lines, setLines] = useState<GrnLine[]>([]);
  const [updateCost, setUpdateCost] = useState(true);
  const [error, setError] = useState('');
  const total = lines.reduce((s, l) => s + Math.round(Number(l.qty) * toCents(l.cost)), 0);

  const submit = async () => {
    setError('');
    const good = lines.filter((l) => Number(l.qty) > 0);
    if (!good.length) return setError('Add at least one item with a quantity');
    await db.transaction('rw', [db.purchases, db.purchase_items, db.stock_movements, db.products, db.suppliers, db.outbox], async () => {
      let supplier_id: string | null = supplier || null;
      if (supplier.startsWith('new:')) supplier_id = (await save<Supplier>('suppliers', { name: supplier.slice(4), phone: '' } as Supplier)).id;
      const purchase = await save('purchases', { supplier_id, invoice_no: invoice, total_cents: total, staff_id: staff.id });
      for (const l of good) {
        const cost = toCents(l.cost);
        await save('purchase_items', { purchase_id: purchase.id, product_id: l.product.id, qty: Number(l.qty), cost_cents: cost });
        await save('stock_movements', { product_id: l.product.id, qty: Number(l.qty), reason: 'purchase', source_id: purchase.id, note: invoice });
        if (updateCost && cost > 0 && cost !== l.product.cost_cents) await save('products', { ...l.product, cost_cents: cost });
      }
    });
    onDone();
  };

  return (
    <div className="card">
      <h2>Goods received note</h2>
      <div className="form-grid">
        <label className="field">
          <span>Supplier</span>
          <select value={supplier} onChange={(e) => {
            if (e.target.value === '__new') {
              const n = prompt('New supplier name');
              if (n?.trim()) setSupplier(`new:${n.trim()}`);
            } else setSupplier(e.target.value);
          }}>
            <option value="">Not recorded</option>
            {suppliers.map((s) => <option key={s.id} value={s.id}>{s.name}</option>)}
            {supplier.startsWith('new:') && <option value={supplier}>{supplier.slice(4)} (new)</option>}
            <option value="__new">+ Add a supplier…</option>
          </select>
        </label>
        <label className="field"><span>Supplier invoice number</span><input value={invoice} onChange={(e) => setInvoice(e.target.value)} /></label>
      </div>
      <ProductPicker products={products} onPick={(p) => setLines((ls) => [...ls, { key: uuid(), product: p, qty: '', cost: String(fromCents(p.cost_cents)) }])} />
      <table className="data">
        <thead><tr><th>Product</th><th className="num">Quantity</th><th className="num">Cost each (Rs)</th><th className="num">Line</th><th /></tr></thead>
        <tbody>
          {lines.map((l) => (
            <tr key={l.key}>
              <td>{l.product.name}</td>
              <td className="num"><input className="qty-in" autoFocus inputMode="decimal" value={l.qty} onChange={(e) => setLines((ls) => ls.map((x) => (x.key === l.key ? { ...x, qty: e.target.value } : x)))} /></td>
              <td className="num"><input className="qty-in" inputMode="decimal" value={l.cost} onChange={(e) => setLines((ls) => ls.map((x) => (x.key === l.key ? { ...x, cost: e.target.value } : x)))} /></td>
              <td className="num">{money(Math.round(Number(l.qty) * toCents(l.cost)))}</td>
              <td><button className="ghost small danger" onClick={() => setLines((ls) => ls.filter((x) => x.key !== l.key))}>✕</button></td>
            </tr>
          ))}
          {lines.length === 0 && <tr><td colSpan={5} className="muted">Scan or search the items on the supplier's invoice.</td></tr>}
        </tbody>
      </table>
      <label className="check"><input type="checkbox" checked={updateCost} onChange={(e) => setUpdateCost(e.target.checked)} /> Update product cost prices to these costs</label>
      <div className="grand"><span>Invoice total</span><strong>{rs(total)}</strong></div>
      {error && <p className="error">{error}</p>}
      <button className="primary big" onClick={() => void submit()}>Save and add to stock</button>
    </div>
  );
}

function Adjust() {
  const { staff } = useSession();
  const products = useLiveQuery(() => db.products.filter((p) => !p.deleted_at).toArray(), [], []);
  const levels = useLiveQuery(() => stockLevels(), [], new Map<string, number>());
  const [product, setProduct] = useState<Product | null>(null);
  const [mode, setMode] = useState<'count' | 'wastage'>('count');
  const [value, setValue] = useState('');
  const [note, setNote] = useState('');
  const [done, setDone] = useState('');
  const current = product ? levels.get(product.id) ?? 0 : 0;
  const delta = mode === 'count' ? Number(value) - current : -Number(value);

  const submit = async () => {
    if (!product || value === '' || !Number.isFinite(delta) || delta === 0) return;
    const reason: StockReason = mode === 'count' ? 'adjustment' : 'wastage';
    await db.transaction('rw', [db.stock_movements, db.audit_log, db.outbox], async () => {
      await save('stock_movements', { product_id: product.id, qty: Math.round(delta * 1000) / 1000, reason, source_id: null, note });
      await save('audit_log', { staff_id: staff.id, approved_by: null, action: reason, detail: `${product.name}: ${delta > 0 ? '+' : ''}${Math.round(delta * 1000) / 1000} ${note}` });
    });
    setDone(`${product.name}: stock is now ${Math.round((current + delta) * 1000) / 1000}`);
    setProduct(null);
    setValue('');
    setNote('');
  };

  return (
    <div className="card narrow">
      <div className="seg">
        <button className={mode === 'count' ? 'on' : ''} onClick={() => setMode('count')}>Stock count</button>
        <button className={mode === 'wastage' ? 'on' : ''} onClick={() => setMode('wastage')}>Wastage / damage</button>
      </div>
      {done && <p className="note ok">{done}</p>}
      {!product ? (
        <ProductPicker products={products} onPick={(p) => { setProduct(p); setDone(''); }} />
      ) : (
        <form onSubmit={(e) => { e.preventDefault(); void submit(); }}>
          <h3>{product.name}</h3>
          <p className="muted">System stock: {current} {product.unit}</p>
          <label className="field">
            <span>{mode === 'count' ? 'Counted quantity on the shelf' : 'Quantity thrown away or damaged'}</span>
            <input autoFocus inputMode="decimal" value={value} onChange={(e) => setValue(e.target.value)} />
          </label>
          <label className="field"><span>Note</span><input value={note} onChange={(e) => setNote(e.target.value)} placeholder={mode === 'wastage' ? 'e.g. expired, rats, broken' : 'e.g. monthly count'} /></label>
          {value !== '' && <p className="big-line">Change: {delta > 0 ? '+' : ''}{Math.round(delta * 1000) / 1000}</p>}
          <div className="btn-row">
            <button type="button" onClick={() => setProduct(null)}>Cancel</button>
            <button className="primary">Save</button>
          </div>
        </form>
      )}
    </div>
  );
}

function History() {
  const moves = useLiveQuery(() => db.stock_movements.orderBy('created_at').reverse().filter((m) => m.reason !== 'sale').limit(200).toArray(), [], []);
  const products = useLiveQuery(() => db.products.toArray(), [], []);
  return (
    <table className="data">
      <thead><tr><th>When</th><th>Product</th><th>Reason</th><th className="num">Change</th><th>Note</th></tr></thead>
      <tbody>
        {moves.map((m) => (
          <tr key={m.id}>
            <td>{new Date(m.created_at).toLocaleString()}</td>
            <td>{products.find((p) => p.id === m.product_id)?.name}</td>
            <td className="cap">{m.reason}</td>
            <td className={`num ${m.qty < 0 ? 'bad' : ''}`}>{m.qty > 0 ? '+' : ''}{m.qty}</td>
            <td>{m.note}</td>
          </tr>
        ))}
      </tbody>
    </table>
  );
}
