import { useLiveQuery } from 'dexie-react-hooks';
import { useState } from 'react';
import { Modal } from '../components/Modal';
import { db } from '../lib/db';
import { save } from '../lib/ids';
import { fromCents, money, rs, toCents } from '../lib/money';
import { useSession } from '../lib/session';
import { customerBalances } from '../lib/stock';
import type { Customer } from '../lib/types';

export default function Customers() {
  const customers = useLiveQuery(() => db.customers.filter((c) => !c.deleted_at).sortBy('name'), [], []);
  const balances = useLiveQuery(() => customerBalances(), [], new Map<string, number>());
  const [q, setQ] = useState('');
  const [edit, setEdit] = useState<Partial<Customer> | null>(null);
  const [open, setOpen] = useState<Customer | null>(null);
  const shown = customers.filter((c) => !q || c.name.toLowerCase().includes(q.toLowerCase()) || c.phone.includes(q));
  const owed = customers.reduce((s, c) => s + Math.max(0, balances.get(c.id) ?? 0), 0);

  return (
    <div className="page">
      <div className="page-head">
        <h1>Customers and credit book</h1>
        <button className="primary" onClick={() => setEdit({})}>Add customer</button>
      </div>
      <div className="kpis"><div className="kpi"><span>Total owed to the shop</span><strong>{rs(owed)}</strong></div></div>
      <div className="filters"><input placeholder="Search name or phone" value={q} onChange={(e) => setQ(e.target.value)} /></div>
      <table className="data clickable">
        <thead><tr><th>Name</th><th>Phone</th><th className="num">Credit limit</th><th className="num">Owes</th></tr></thead>
        <tbody>
          {shown.map((c) => {
            const b = balances.get(c.id) ?? 0;
            return (
              <tr key={c.id} onClick={() => setOpen(c)}>
                <td>{c.name}</td>
                <td>{c.phone}</td>
                <td className="num">{c.credit_limit_cents ? money(c.credit_limit_cents) : 'No limit'}</td>
                <td className={`num ${b > 0 ? 'bad' : ''}`}>{money(b)}</td>
              </tr>
            );
          })}
        </tbody>
      </table>
      {edit && <CustomerForm customer={edit} onClose={() => setEdit(null)} />}
      {open && <CustomerDetail customer={open} onEdit={() => { setEdit(open); setOpen(null); }} onClose={() => setOpen(null)} />}
    </div>
  );
}

function CustomerForm({ customer, onClose }: { customer: Partial<Customer>; onClose: () => void }) {
  const [name, setName] = useState(customer.name ?? '');
  const [phone, setPhone] = useState(customer.phone ?? '');
  const [limit, setLimit] = useState(customer.credit_limit_cents ? String(fromCents(customer.credit_limit_cents)) : '');
  return (
    <Modal title={customer.id ? 'Edit customer' : 'Add customer'} onClose={onClose}>
      <form onSubmit={async (e) => {
        e.preventDefault();
        if (!name.trim()) return;
        await db.transaction('rw', [db.customers, db.outbox], async () => save('customers', { ...customer, name: name.trim(), phone: phone.trim(), credit_limit_cents: toCents(limit) }));
        onClose();
      }}>
        <label className="field"><span>Name</span><input autoFocus value={name} onChange={(e) => setName(e.target.value)} /></label>
        <label className="field"><span>Phone</span><input inputMode="tel" value={phone} onChange={(e) => setPhone(e.target.value)} /></label>
        <label className="field"><span>Credit limit (Rs, empty for no limit)</span><input inputMode="decimal" value={limit} onChange={(e) => setLimit(e.target.value)} /></label>
        <button className="primary big">Save</button>
      </form>
    </Modal>
  );
}

function CustomerDetail({ customer, onEdit, onClose }: { customer: Customer; onEdit: () => void; onClose: () => void }) {
  const { staff } = useSession();
  const ledger = useLiveQuery(() => db.customer_ledger.where('customer_id').equals(customer.id).sortBy('created_at'), [customer.id], []);
  const [amount, setAmount] = useState('');
  const balance = ledger.reduce((s, e) => s + e.amount_cents, 0);
  let run = 0;
  const rows = ledger.map((e) => ({ e, bal: (run += e.amount_cents) })).reverse();

  return (
    <Modal title={customer.name} onClose={onClose} wide>
      <div className="grand"><span>Owes the shop</span><strong>{rs(balance)}</strong></div>
      <form className="inline-form" onSubmit={async (e) => {
        e.preventDefault();
        const cents = toCents(amount);
        if (!(cents > 0)) return;
        await db.transaction('rw', [db.customer_ledger, db.audit_log, db.outbox], async () => {
          await save('customer_ledger', { customer_id: customer.id, amount_cents: -cents, sale_id: null, note: 'Repayment (cash)' });
          await save('audit_log', { staff_id: staff.id, approved_by: null, action: 'credit_repayment', detail: `${customer.name} paid ${money(cents)}` });
        });
        setAmount('');
      }}>
        <input inputMode="decimal" placeholder="Repayment amount (Rs)" value={amount} onChange={(e) => setAmount(e.target.value)} />
        <button className="primary">Record repayment</button>
        <button type="button" onClick={onEdit}>Edit details</button>
      </form>
      <table className="data">
        <thead><tr><th>Date</th><th>What</th><th className="num">Amount</th><th className="num">Balance</th></tr></thead>
        <tbody>
          {rows.map(({ e, bal }) => (
            <tr key={e.id}>
              <td>{new Date(e.created_at).toLocaleDateString('en-GB')}</td>
              <td>{e.note}</td>
              <td className={`num ${e.amount_cents < 0 ? 'good' : ''}`}>{money(e.amount_cents)}</td>
              <td className="num">{money(bal)}</td>
            </tr>
          ))}
          {rows.length === 0 && <tr><td colSpan={4} className="muted">No credit history.</td></tr>}
        </tbody>
      </table>
    </Modal>
  );
}
