import { useLiveQuery } from 'dexie-react-hooks';
import { useState } from 'react';
import { Modal } from '../components/Modal';
import { atLeast } from '../lib/auth';
import { download, parseCsv, toCsv } from '../lib/csv';
import { db } from '../lib/db';
import { save } from '../lib/ids';
import { fromCents, money, toCents } from '../lib/money';
import { useSession } from '../lib/session';
import { stockLevels } from '../lib/stock';
import type { Category, Product, Unit } from '../lib/types';

const UNITS: Unit[] = ['each', 'pack', 'kg', 'g', 'l', 'ml'];
const HEADERS = ['name', 'name_si', 'name_ta', 'barcode', 'category', 'unit', 'sold_by_weight', 'cost', 'price', 'mrp', 'tax_rate', 'reorder_level', 'stock'];

export default function Products() {
  const { staff } = useSession();
  const canEdit = atLeast(staff, 'manager');
  const products = useLiveQuery(() => db.products.filter((p) => !p.deleted_at).sortBy('name'), [], []);
  const cats = useLiveQuery(() => db.categories.filter((c) => !c.deleted_at).sortBy('name'), [], []);
  const levels = useLiveQuery(() => stockLevels(), [], new Map<string, number>());
  const [q, setQ] = useState('');
  const [cat, setCat] = useState('');
  const [edit, setEdit] = useState<Partial<Product> | null>(null);
  const [importing, setImporting] = useState(false);

  const shown = products.filter((p) => {
    const s = q.trim().toLowerCase();
    return (!cat || p.category_id === cat) && (!s || p.name.toLowerCase().includes(s) || p.barcode.includes(s) || p.name_si.includes(q) || p.name_ta.includes(q));
  });

  const exportCsv = () => {
    const rows = products.map((p) => [p.name, p.name_si, p.name_ta, p.barcode, cats.find((c) => c.id === p.category_id)?.name ?? '', p.unit, p.sold_by_weight ? 'yes' : 'no', fromCents(p.cost_cents), fromCents(p.price_cents), fromCents(p.mrp_cents), p.tax_rate, p.reorder_level, levels.get(p.id) ?? 0]);
    download('products.csv', toCsv([HEADERS, ...rows]));
  };

  return (
    <div className="page">
      <div className="page-head">
        <h1>Products</h1>
        <div className="btn-row">
          <button onClick={exportCsv}>Export CSV</button>
          {canEdit && <button onClick={() => setImporting(true)}>Import CSV</button>}
          {canEdit && <button className="primary" onClick={() => setEdit({ unit: 'each', active: true, extra_barcodes: [], tax_rate: 0 })}>Add product</button>}
        </div>
      </div>
      <div className="filters">
        <input placeholder="Search name or barcode" value={q} onChange={(e) => setQ(e.target.value)} />
        <select value={cat} onChange={(e) => setCat(e.target.value)}>
          <option value="">All categories</option>
          {cats.map((c) => <option key={c.id} value={c.id}>{c.name}</option>)}
        </select>
        <span className="muted">{shown.length} products</span>
      </div>
      <table className="data clickable">
        <thead><tr><th>Name</th><th>Barcode</th><th>Category</th><th className="num">Cost</th><th className="num">Price</th><th className="num">Stock</th></tr></thead>
        <tbody>
          {shown.map((p) => {
            const st = levels.get(p.id) ?? 0;
            return (
              <tr key={p.id} onClick={() => canEdit && setEdit(p)} className={p.active ? '' : 'inactive'}>
                <td>{p.name} <span className="muted small">{p.name_si}</span>{!p.active && <span className="pill">hidden</span>}</td>
                <td className="mono">{p.barcode}</td>
                <td>{cats.find((c) => c.id === p.category_id)?.name}</td>
                <td className="num">{money(p.cost_cents)}</td>
                <td className="num">{money(p.price_cents)}{p.sold_by_weight && <span className="muted small"> /kg</span>}</td>
                <td className={`num ${st <= p.reorder_level ? 'bad' : ''}`}>{Math.round(st * 1000) / 1000} {p.unit !== 'each' ? p.unit : ''}</td>
              </tr>
            );
          })}
        </tbody>
      </table>
      {edit && <ProductForm product={edit} cats={cats} onClose={() => setEdit(null)} />}
      {importing && <ImportModal cats={cats} onClose={() => setImporting(false)} />}
    </div>
  );
}

function ProductForm({ product, cats, onClose }: { product: Partial<Product>; cats: Category[]; onClose: () => void }) {
  const [p, setP] = useState<Partial<Product>>(product);
  const [cost, setCost] = useState(product.cost_cents != null ? String(fromCents(product.cost_cents)) : '');
  const [price, setPrice] = useState(product.price_cents != null ? String(fromCents(product.price_cents)) : '');
  const [mrp, setMrp] = useState(product.mrp_cents ? String(fromCents(product.mrp_cents)) : '');
  const [openingStock, setOpeningStock] = useState('');
  const [newCat, setNewCat] = useState('');
  const [error, setError] = useState('');
  const set = (patch: Partial<Product>) => setP((x) => ({ ...x, ...patch }));

  const submit = async () => {
    setError('');
    if (!p.name?.trim()) return setError('Name is required');
    if (!(toCents(price) > 0)) return setError('Selling price is required');
    if (p.barcode) {
      const clash = await db.products.where('barcode').equals(p.barcode).filter((x) => x.id !== p.id && !x.deleted_at).first();
      if (clash) return setError(`Barcode already used by ${clash.name}`);
    }
    await db.transaction('rw', [db.products, db.categories, db.stock_movements, db.outbox], async () => {
      let category_id = p.category_id ?? null;
      if (newCat.trim()) category_id = (await save<Category>('categories', { name: newCat.trim(), parent_id: null } as Category)).id;
      const saved = await save<Product>('products', {
        ...p,
        name: p.name!.trim(),
        name_si: p.name_si ?? '',
        name_ta: p.name_ta ?? '',
        barcode: (p.barcode ?? '').trim(),
        extra_barcodes: p.extra_barcodes ?? [],
        category_id,
        unit: p.unit ?? 'each',
        sold_by_weight: !!p.sold_by_weight,
        cost_cents: toCents(cost),
        price_cents: toCents(price),
        mrp_cents: toCents(mrp || price),
        tax_rate: Number(p.tax_rate ?? 0),
        reorder_level: Number(p.reorder_level ?? 0),
        active: p.active ?? true,
      } as Product);
      if (!product.id && Number(openingStock) > 0) {
        await save('stock_movements', { product_id: saved.id, qty: Number(openingStock), reason: 'opening', source_id: null, note: 'Opening stock' });
      }
    });
    onClose();
  };

  return (
    <Modal title={product.id ? 'Edit product' : 'Add product'} onClose={onClose} wide>
      <form className="form-grid" onSubmit={(e) => { e.preventDefault(); void submit(); }}>
        <label className="field span2"><span>Name (English)</span><input autoFocus value={p.name ?? ''} onChange={(e) => set({ name: e.target.value })} /></label>
        <label className="field"><span>Name in Sinhala</span><input value={p.name_si ?? ''} onChange={(e) => set({ name_si: e.target.value })} /></label>
        <label className="field"><span>Name in Tamil</span><input value={p.name_ta ?? ''} onChange={(e) => set({ name_ta: e.target.value })} /></label>
        <label className="field"><span>Barcode (scan it here)</span><input value={p.barcode ?? ''} onChange={(e) => set({ barcode: e.target.value })} onKeyDown={(e) => e.key === 'Enter' && e.preventDefault()} /></label>
        <label className="field"><span>Other barcodes (comma separated)</span><input value={(p.extra_barcodes ?? []).join(', ')} onChange={(e) => set({ extra_barcodes: e.target.value.split(',').map((x) => x.trim()).filter(Boolean) })} /></label>
        <label className="field">
          <span>Category</span>
          <select value={p.category_id ?? ''} onChange={(e) => set({ category_id: e.target.value || null })}>
            <option value="">None</option>
            {cats.map((c) => <option key={c.id} value={c.id}>{c.name}</option>)}
          </select>
        </label>
        <label className="field"><span>…or new category</span><input value={newCat} onChange={(e) => setNewCat(e.target.value)} /></label>
        <label className="field">
          <span>Unit</span>
          <select value={p.unit ?? 'each'} onChange={(e) => set({ unit: e.target.value as Unit })}>
            {UNITS.map((u) => <option key={u}>{u}</option>)}
          </select>
        </label>
        <label className="check"><input type="checkbox" checked={!!p.sold_by_weight} onChange={(e) => set({ sold_by_weight: e.target.checked, unit: e.target.checked ? 'kg' : p.unit })} /> Sold loose by weight (price is per kg)</label>
        <label className="field"><span>Cost price (Rs)</span><input inputMode="decimal" value={cost} onChange={(e) => setCost(e.target.value)} /></label>
        <label className="field"><span>Selling price (Rs)</span><input inputMode="decimal" value={price} onChange={(e) => setPrice(e.target.value)} /></label>
        <label className="field"><span>MRP printed on pack (Rs)</span><input inputMode="decimal" value={mrp} onChange={(e) => setMrp(e.target.value)} /></label>
        <label className="field"><span>Tax rate % (included in price)</span><input inputMode="decimal" value={p.tax_rate ?? 0} onChange={(e) => set({ tax_rate: Number(e.target.value) })} /></label>
        <label className="field"><span>Reorder when stock falls to</span><input inputMode="decimal" value={p.reorder_level ?? 0} onChange={(e) => set({ reorder_level: Number(e.target.value) })} /></label>
        {!product.id && <label className="field"><span>Opening stock</span><input inputMode="decimal" value={openingStock} onChange={(e) => setOpeningStock(e.target.value)} /></label>}
        <label className="check"><input type="checkbox" checked={p.active ?? true} onChange={(e) => set({ active: e.target.checked })} /> Show at the till</label>
        {toCents(price) > 0 && toCents(cost) > 0 && <p className="muted span2">Margin: {Math.round(((toCents(price) - toCents(cost)) / toCents(price)) * 1000) / 10}%</p>}
        {error && <p className="error span2">{error}</p>}
        <div className="btn-row span2">
          {product.id && (
            <button type="button" className="danger" onClick={async () => {
              if (!confirm(`Delete ${product.name}? Past bills keep their copy.`)) return;
              await db.transaction('rw', [db.products, db.outbox], async () => save('products', { ...(product as Product), deleted_at: new Date().toISOString() }));
              onClose();
            }}>Delete</button>
          )}
          <span className="spacer" />
          <button type="button" onClick={onClose}>Cancel</button>
          <button className="primary">Save</button>
        </div>
      </form>
    </Modal>
  );
}

function ImportModal({ cats, onClose }: { cats: Category[]; onClose: () => void }) {
  const [msg, setMsg] = useState('');
  const run = async (file: File) => {
    const rows = parseCsv(await file.text());
    const head = rows.shift()?.map((h) => h.trim().toLowerCase().replace(/^\ufeff/, '')) ?? [];
    const col = (r: string[], k: string) => (head.indexOf(k) >= 0 ? (r[head.indexOf(k)] ?? '').trim() : '');
    if (!head.includes('name') || !head.includes('price')) return setMsg('The file needs at least "name" and "price" columns.');
    let added = 0;
    let updated = 0;
    const catByName = new Map(cats.map((c) => [c.name.toLowerCase(), c.id]));
    await db.transaction('rw', [db.products, db.categories, db.stock_movements, db.outbox], async () => {
      for (const r of rows) {
        const name = col(r, 'name');
        if (!name) continue;
        const barcode = col(r, 'barcode');
        const existing = barcode ? await db.products.where('barcode').equals(barcode).filter((p) => !p.deleted_at).first() : await db.products.where('name').equals(name).first();
        let category_id: string | null = existing?.category_id ?? null;
        const cname = col(r, 'category');
        if (cname) {
          category_id = catByName.get(cname.toLowerCase()) ?? null;
          if (!category_id) {
            category_id = (await save<Category>('categories', { name: cname, parent_id: null } as Category)).id;
            catByName.set(cname.toLowerCase(), category_id);
          }
        }
        const weight = /^(y|yes|true|1)$/i.test(col(r, 'sold_by_weight'));
        const unit = (col(r, 'unit') || (weight ? 'kg' : 'each')) as Unit;
        const saved = await save<Product>('products', {
          ...(existing ?? {}),
          name, name_si: col(r, 'name_si'), name_ta: col(r, 'name_ta'), barcode,
          extra_barcodes: existing?.extra_barcodes ?? [], category_id, unit, sold_by_weight: weight,
          cost_cents: toCents(col(r, 'cost')), price_cents: toCents(col(r, 'price')), mrp_cents: toCents(col(r, 'mrp') || col(r, 'price')),
          tax_rate: Number(col(r, 'tax_rate') || 0), reorder_level: Number(col(r, 'reorder_level') || 0), active: true,
        } as Product);
        const stock = Number(col(r, 'stock'));
        if (!existing && stock > 0) await save('stock_movements', { product_id: saved.id, qty: stock, reason: 'opening', source_id: null, note: 'Imported opening stock' });
        if (existing) updated++;
        else added++;
      }
    });
    setMsg(`Done: ${added} added, ${updated} updated.`);
  };
  return (
    <Modal title="Import products from CSV" onClose={onClose}>
      <p className="muted">Save your Excel sheet as CSV (UTF-8) with these columns. Only name and price are required. Rows with a barcode that already exists update that product.</p>
      <p className="mono small">{HEADERS.join(', ')}</p>
      <div className="btn-row">
        <button onClick={() => download('products-template.csv', toCsv([HEADERS, ['Samba rice', 'සම්බා සහල්', 'சம்பா அரிசி', '', 'Rice & grains', 'kg', 'yes', 230, 260, 260, 0, 10, 50]]))}>Download template</button>
        <label className="button primary">Choose CSV file<input type="file" accept=".csv,text/csv" hidden onChange={(e) => e.target.files?.[0] && void run(e.target.files[0])} /></label>
      </div>
      {msg && <p className="note">{msg}</p>}
    </Modal>
  );
}
