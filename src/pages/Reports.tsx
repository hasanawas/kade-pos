import { useLiveQuery } from 'dexie-react-hooks';
import { useState } from 'react';
import { db } from '../lib/db';
import { money, rs } from '../lib/money';
import { startOfDay } from '../lib/sales';

const iso = (d: Date) => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;

export default function Reports() {
  const today = new Date();
  const weekAgo = new Date();
  weekAgo.setDate(today.getDate() - 6);
  const [from, setFrom] = useState(iso(weekAgo));
  const [to, setTo] = useState(iso(today));

  const data = useLiveQuery(async () => {
    const start = startOfDay(new Date(`${from}T00:00:00`));
    const end = startOfDay(new Date(`${to}T00:00:00`));
    end.setDate(end.getDate() + 1);
    const sales = (await db.sales.where('created_at').between(start.toISOString(), end.toISOString()).toArray()).filter((s) => s.status !== 'voided');
    const ids = new Set(sales.map((s) => s.id));
    const items = await db.sale_items.where('sale_id').anyOf([...ids]).toArray();
    const pays = await db.payments.where('sale_id').anyOf([...ids]).toArray();
    const staff = await db.staff.toArray();

    const byDay = new Map<string, { bills: number; total: number }>();
    for (let d = new Date(start); d < end; d.setDate(d.getDate() + 1)) byDay.set(iso(d), { bills: 0, total: 0 });
    const byStaff = new Map<string, { bills: number; total: number }>();
    for (const s of sales) {
      const k = iso(new Date(s.created_at));
      const day = byDay.get(k) ?? { bills: 0, total: 0 };
      if (s.status === 'completed') day.bills++;
      day.total += s.total_cents;
      byDay.set(k, day);
      const name = staff.find((x) => x.id === s.staff_id)?.name ?? 'Unknown';
      const st = byStaff.get(name) ?? { bills: 0, total: 0 };
      if (s.status === 'completed') st.bills++;
      st.total += s.total_cents;
      byStaff.set(name, st);
    }
    const byProduct = new Map<string, { name: string; qty: number; unit: string; total: number; profit: number }>();
    for (const it of items) {
      const p = byProduct.get(it.product_id) ?? { name: it.name, qty: 0, unit: it.unit, total: 0, profit: 0 };
      p.qty += it.qty;
      p.total += it.line_total_cents;
      p.profit += it.line_total_cents - Math.round(it.cost_cents * it.qty);
      byProduct.set(it.product_id, p);
    }
    const byMethod = new Map<string, number>();
    for (const p of pays) byMethod.set(p.method, (byMethod.get(p.method) ?? 0) + p.amount_cents);

    const total = sales.reduce((s, x) => s + x.total_cents, 0);
    const bills = sales.filter((s) => s.status === 'completed').length;
    const profit = [...byProduct.values()].reduce((s, p) => s + p.profit, 0);
    const discounts = sales.reduce((s, x) => s + x.discount_cents, 0);
    const returns = sales.filter((s) => s.status === 'return').reduce((s, x) => s - x.total_cents, 0);
    // Bill discounts are not in line totals, so take them off gross profit.
    const billDisc = sales.reduce((s, x) => s + x.discount_cents, 0) - items.reduce((s, it) => s + it.discount_cents, 0);
    return {
      total, bills, avg: bills ? Math.round(total / bills) : 0, profit: profit - billDisc, discounts, returns,
      byDay: [...byDay.entries()],
      byStaff: [...byStaff.entries()].sort((a, b) => b[1].total - a[1].total),
      top: [...byProduct.values()].sort((a, b) => b.total - a.total).slice(0, 15),
      byMethod: [...byMethod.entries()].sort((a, b) => b[1] - a[1]),
    };
  }, [from, to]);

  const max = Math.max(1, ...(data?.byDay.map(([, d]) => d.total) ?? [1]));

  const preset = (days: number) => {
    const f = new Date();
    f.setDate(f.getDate() - (days - 1));
    setFrom(iso(f));
    setTo(iso(new Date()));
  };

  return (
    <div className="page">
      <div className="page-head">
        <h1>Reports</h1>
        <div className="filters">
          <button onClick={() => preset(1)}>Today</button>
          <button onClick={() => preset(7)}>7 days</button>
          <button onClick={() => preset(30)}>30 days</button>
          <input type="date" value={from} onChange={(e) => setFrom(e.target.value)} />
          <span>to</span>
          <input type="date" value={to} onChange={(e) => setTo(e.target.value)} />
        </div>
      </div>
      {data && (
        <>
          <div className="kpis">
            <div className="kpi"><span>Net sales</span><strong>{rs(data.total)}</strong></div>
            <div className="kpi"><span>Bills</span><strong>{data.bills}</strong></div>
            <div className="kpi"><span>Average bill</span><strong>{rs(data.avg)}</strong></div>
            <div className="kpi"><span>Gross profit</span><strong>{rs(data.profit)}</strong></div>
            <div className="kpi"><span>Discounts given</span><strong>{rs(data.discounts)}</strong></div>
            <div className="kpi"><span>Returns refunded</span><strong>{rs(data.returns)}</strong></div>
          </div>

          <div className="card">
            <h2>Sales by day</h2>
            <div className="bars" role="img" aria-label="Sales by day">
              {data.byDay.map(([d, v]) => (
                <div key={d} className="bar-col" title={`${d}: ${rs(v.total)}, ${v.bills} bills`}>
                  <span className="bar-val">{v.total ? Math.round(v.total / 100).toLocaleString() : ''}</span>
                  <div className="bar" style={{ height: `${(v.total / max) * 100}%` }} />
                  <span className="bar-label">{new Date(`${d}T00:00:00`).toLocaleDateString('en-GB', { day: 'numeric', month: 'short' })}</span>
                </div>
              ))}
            </div>
          </div>

          <div className="grid2">
            <div className="card">
              <h2>Best sellers</h2>
              <table className="data">
                <thead><tr><th>Product</th><th className="num">Qty</th><th className="num">Sales</th><th className="num">Profit</th></tr></thead>
                <tbody>
                  {data.top.map((p) => (
                    <tr key={p.name}><td>{p.name}</td><td className="num">{Math.round(p.qty * 1000) / 1000}{p.unit !== 'each' ? ` ${p.unit}` : ''}</td><td className="num">{money(p.total)}</td><td className="num">{money(p.profit)}</td></tr>
                  ))}
                </tbody>
              </table>
            </div>
            <div>
              <div className="card">
                <h2>Payment methods</h2>
                <table className="data">
                  <tbody>{data.byMethod.map(([m, v]) => <tr key={m}><td className="cap">{m === 'credit' ? 'Credit (pay later)' : m}</td><td className="num">{money(v)}</td></tr>)}</tbody>
                </table>
              </div>
              <div className="card">
                <h2>Sales by cashier</h2>
                <table className="data">
                  <thead><tr><th>Cashier</th><th className="num">Bills</th><th className="num">Sales</th></tr></thead>
                  <tbody>{data.byStaff.map(([n, v]) => <tr key={n}><td>{n}</td><td className="num">{v.bills}</td><td className="num">{money(v.total)}</td></tr>)}</tbody>
                </table>
              </div>
            </div>
          </div>
        </>
      )}
    </div>
  );
}
