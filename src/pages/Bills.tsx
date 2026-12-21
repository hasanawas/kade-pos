import { useLiveQuery } from 'dexie-react-hooks';
import { Fragment, useState } from 'react';
import { ManagerApproval } from '../components/ManagerApproval';
import { Modal } from '../components/Modal';
import { db } from '../lib/db';
import { money, qtyFmt, rs } from '../lib/money';
import { printReceipt } from '../lib/print';
import { returnedQtyByItem, returnItems, startOfDay, voidSale } from '../lib/sales';
import { useSession } from '../lib/session';
import type { Sale, Staff } from '../lib/types';

const dayInput = (d: Date) => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;

export default function Bills() {
  const [day, setDay] = useState(dayInput(new Date()));
  const [q, setQ] = useState('');
  const [open, setOpen] = useState<Sale | null>(null);
  const bills = useLiveQuery(async () => {
    if (q.trim()) {
      const all = await db.sales.filter((s) => s.bill_no.toLowerCase().includes(q.trim().toLowerCase())).toArray();
      return all.sort((a, b) => b.created_at.localeCompare(a.created_at)).slice(0, 100);
    }
    const from = startOfDay(new Date(`${day}T00:00:00`));
    const to = new Date(from);
    to.setDate(to.getDate() + 1);
    return db.sales.where('created_at').between(from.toISOString(), to.toISOString()).reverse().toArray();
  }, [day, q], []);
  const staff = useLiveQuery(() => db.staff.toArray(), [], []);
  const customers = useLiveQuery(() => db.customers.toArray(), [], []);
  const total = bills.filter((b) => b.status !== 'voided').reduce((s, b) => s + b.total_cents, 0);

  return (
    <div className="page">
      <div className="page-head">
        <h1>Bills</h1>
        <div className="filters">
          <input type="date" value={day} onChange={(e) => setDay(e.target.value)} disabled={!!q} />
          <input placeholder="Find bill number" value={q} onChange={(e) => setQ(e.target.value)} />
        </div>
      </div>
      <p className="muted">{bills.length} bills · net {rs(total)}</p>
      <table className="data clickable">
        <thead><tr><th>Bill</th><th>Time</th><th>Cashier</th><th>Customer</th><th>Status</th><th className="num">Total</th></tr></thead>
        <tbody>
          {bills.map((b) => (
            <tr key={b.id} onClick={() => setOpen(b)}>
              <td className="mono">{b.bill_no}</td>
              <td>{new Date(b.created_at).toLocaleString('en-GB', { dateStyle: q ? 'short' : undefined, timeStyle: 'short' })}</td>
              <td>{staff.find((s) => s.id === b.staff_id)?.name}</td>
              <td>{customers.find((c) => c.id === b.customer_id)?.name ?? ''}</td>
              <td><span className={`pill ${b.status}`}>{b.status}</span></td>
              <td className="num">{money(b.total_cents)}</td>
            </tr>
          ))}
          {bills.length === 0 && <tr><td colSpan={6} className="muted">No bills.</td></tr>}
        </tbody>
      </table>
      {open && <BillDetail sale={open} onClose={() => setOpen(null)} />}
    </div>
  );
}

function BillDetail({ sale: initial, onClose }: { sale: Sale; onClose: () => void }) {
  const { staff, shift } = useSession();
  const sale = useLiveQuery(() => db.sales.get(initial.id), [initial.id], initial) ?? initial;
  const items = useLiveQuery(() => db.sale_items.where('sale_id').equals(sale.id).sortBy('line_no'), [sale.id], []);
  const payments = useLiveQuery(() => db.payments.where('sale_id').equals(sale.id).toArray(), [sale.id], []);
  const returned = useLiveQuery(() => returnedQtyByItem(sale.id), [sale.id], new Map<string, number>());
  const [mode, setMode] = useState<'view' | 'void' | 'return'>('view');
  const [reason, setReason] = useState('');
  const [retQty, setRetQty] = useState<Record<string, string>>({});
  const [approve, setApprove] = useState<null | ((m: Staff) => Promise<void>)>(null);
  const [error, setError] = useState('');

  const run = (fn: (m: Staff) => Promise<void>) => setApprove(() => async (m: Staff) => {
    setApprove(null);
    try {
      await fn(m);
      setMode('view');
    } catch (e) {
      setError(e instanceof Error ? e.message : String(e));
    }
  });

  return (
    <Modal title={`Bill ${sale.bill_no}`} onClose={onClose} wide>
      <p className="muted">
        {new Date(sale.created_at).toLocaleString()} · <span className={`pill ${sale.status}`}>{sale.status}</span>
        {sale.void_reason && ` · ${sale.void_reason}`}
      </p>
      <table className="data">
        <thead><tr><th>Item</th><th className="num">Qty</th><th className="num">Price</th><th className="num">Total</th>{mode === 'return' && <th className="num">Return qty</th>}</tr></thead>
        <tbody>
          {items.map((it) => {
            const left = Math.round((it.qty - (returned.get(it.product_id) ?? 0)) * 1000) / 1000;
            return (
              <tr key={it.id}>
                <td>{it.name}{it.discount_cents > 0 && <div className="disc small">Discount −{money(it.discount_cents)}</div>}</td>
                <td className="num">{qtyFmt(it.qty, it.unit)}</td>
                <td className="num">{money(it.unit_price_cents)}</td>
                <td className="num">{money(it.line_total_cents)}</td>
                {mode === 'return' && (
                  <td className="num">
                    <input className="qty-in" inputMode="decimal" placeholder={`max ${left}`} value={retQty[it.id] ?? ''} onChange={(e) => setRetQty({ ...retQty, [it.id]: e.target.value })} disabled={left <= 0} />
                  </td>
                )}
              </tr>
            );
          })}
        </tbody>
      </table>
      <dl className="totals">
        <dt>Subtotal</dt><dd>{money(sale.subtotal_cents)}</dd>
        {sale.discount_cents !== 0 && (<><dt>Discount</dt><dd>−{money(sale.discount_cents)}</dd></>)}
        <dt className="strong">Total</dt><dd className="strong">{rs(sale.total_cents)}</dd>
        {payments.map((p) => (<Fragment key={p.id}><dt className="cap">{p.method}{p.reference ? ` #${p.reference}` : ''}</dt><dd>{money(p.amount_cents)}{p.change_cents ? ` (change ${money(p.change_cents)})` : ''}</dd></Fragment>))}
      </dl>
      {error && <p className="error">{error}</p>}

      {mode === 'view' && (
        <div className="btn-row">
          <button onClick={() => void printReceipt(sale.id, true)}>Reprint</button>
          {sale.status === 'completed' && <button onClick={() => setMode('return')}>Return items</button>}
          {sale.status === 'completed' && <button className="danger" onClick={() => setMode('void')}>Void bill</button>}
        </div>
      )}
      {mode !== 'view' && (
        <form
          onSubmit={(e) => {
            e.preventDefault();
            setError('');
            if (!reason.trim()) return setError('Give a reason');
            if (mode === 'void') {
              run((m) => voidSale(sale.id, staff.id, m.id, reason.trim()));
            } else {
              const lines = items.map((item) => ({ item, qty: Number(retQty[item.id] || 0) })).filter((l) => l.qty > 0);
              for (const l of lines) {
                const left = l.item.qty - (returned.get(l.item.product_id) ?? 0);
                if (l.qty > left + 1e-9) return setError(`Only ${left} of ${l.item.name} can be returned`);
              }
              if (!lines.length) return setError('Enter a quantity to return');
              run(async (m) => {
                const r = await returnItems(sale, lines, staff.id, m.id, shift?.id ?? null, reason.trim());
                void printReceipt(r.id);
              });
            }
          }}
        >
          <label className="field">
            <span>{mode === 'void' ? 'Why is this bill being voided?' : 'Why are the items returned?'}</span>
            <input autoFocus value={reason} onChange={(e) => setReason(e.target.value)} placeholder={mode === 'void' ? 'e.g. wrong items rung up' : 'e.g. damaged packet'} />
          </label>
          <div className="btn-row">
            <button type="button" onClick={() => setMode('view')}>Cancel</button>
            <button className="primary">{mode === 'void' ? 'Void bill' : 'Refund return'}</button>
          </div>
        </form>
      )}
      {approve && <ManagerApproval reason={mode === 'void' ? 'Voiding a bill needs a manager.' : 'Returns need a manager.'} onClose={() => setApprove(null)} onApproved={(m) => void approve(m)} />}
    </Modal>
  );
}
