import { useLiveQuery } from 'dexie-react-hooks';
import { useState, useSyncExternalStore } from 'react';
import { Modal } from '../components/Modal';
import { atLeast, hashPin, pinInUse } from '../lib/auth';
import { db, getMeta, setMeta } from '../lib/db';
import { getContext, save, uuid } from '../lib/ids';
import { getPrintSettings, printReceipt, type PrintSettings } from '../lib/print';
import { useSession } from '../lib/session';
import { wipeDevice } from '../lib/setup';
import { cloudConfigured } from '../lib/supabase';
import { adoptLocalIntoCloud, cloudSignIn, cloudSignOut, getSyncState, replaceLocalWithCloud, subscribeSync, syncNow, type CloudShop } from '../lib/sync';
import type { Role, Staff, Store } from '../lib/types';

export default function Settings() {
  const { staff } = useSession();
  const owner = atLeast(staff, 'owner');
  return (
    <div className="page">
      <h1>Settings</h1>
      <div className="grid2">
        <ShopDetails />
        <PrinterSettings />
      </div>
      {owner && <StaffList />}
      <div className="grid2">
        {owner && <CloudSettings />}
        {owner && <DeviceSettings />}
      </div>
      {owner && <AuditLog />}
    </div>
  );
}

function ShopDetails() {
  const { store, staff } = useSession();
  const [s, setS] = useState<Store>(store);
  const [saved, setSaved] = useState(false);
  const canEdit = atLeast(staff, 'owner');
  const f = (k: keyof Store, label: string, area = false) => (
    <label className="field">
      <span>{label}</span>
      {area ? (
        <textarea rows={2} value={String(s[k] ?? '')} disabled={!canEdit} onChange={(e) => { setS({ ...s, [k]: e.target.value }); setSaved(false); }} />
      ) : (
        <input value={String(s[k] ?? '')} disabled={!canEdit} onChange={(e) => { setS({ ...s, [k]: e.target.value }); setSaved(false); }} />
      )}
    </label>
  );
  return (
    <form className="card" onSubmit={async (e) => {
      e.preventDefault();
      await db.transaction('rw', [db.stores, db.outbox], async () => save('stores', s));
      setSaved(true);
    }}>
      <h2>Shop and receipt</h2>
      {f('name', 'Shop name')}
      {f('address', 'Address')}
      {f('phone', 'Phone')}
      {f('receipt_header', 'Extra line at the top of receipts')}
      {f('receipt_footer', 'Message at the bottom of receipts', true)}
      {canEdit && <button className="primary">{saved ? 'Saved' : 'Save'}</button>}
    </form>
  );
}

function PrinterSettings() {
  const ps = useLiveQuery(() => getPrintSettings(), []);
  const update = async (patch: Partial<PrintSettings>) => {
    const cur = await getMeta<Record<string, unknown>>('settings', {});
    await setMeta('settings', { ...cur, ...patch });
  };
  const testPrint = async () => {
    const last = await db.sales.orderBy('created_at').last();
    if (last) await printReceipt(last.id, true);
    else alert('Make one sale first, then test print.');
  };
  if (!ps) return null;
  return (
    <div className="card">
      <h2>Receipt printer</h2>
      <p className="muted small">Receipts print through the browser. Set the thermal printer as the default printer. For printing with no pop-up, start Chrome with the --kiosk-printing option (see README).</p>
      <div className="seg">
        <button className={ps.paper === '80' ? 'on' : ''} onClick={() => void update({ paper: '80' })}>80 mm paper</button>
        <button className={ps.paper === '58' ? 'on' : ''} onClick={() => void update({ paper: '58' })}>58 mm paper</button>
      </div>
      <label className="check"><input type="checkbox" checked={ps.showLocalNames} onChange={(e) => void update({ showLocalNames: e.target.checked })} /> Print Sinhala or Tamil names under each item</label>
      <button onClick={() => void testPrint()}>Print last bill as a test</button>
    </div>
  );
}

function StaffList() {
  const staffList = useLiveQuery(() => db.staff.filter((s) => !s.deleted_at).toArray(), [], []);
  const [edit, setEdit] = useState<Partial<Staff> | null>(null);
  return (
    <div className="card">
      <div className="page-head">
        <h2>Staff</h2>
        <button className="primary" onClick={() => setEdit({ role: 'cashier', active: true, max_discount_pct: 5 })}>Add staff</button>
      </div>
      <table className="data clickable">
        <thead><tr><th>Name</th><th>Role</th><th className="num">Max discount</th><th>Status</th></tr></thead>
        <tbody>
          {staffList.map((s) => (
            <tr key={s.id} onClick={() => setEdit(s)}>
              <td>{s.name}</td><td className="cap">{s.role}</td><td className="num">{s.max_discount_pct}%</td><td>{s.active ? 'Active' : 'Disabled'}</td>
            </tr>
          ))}
        </tbody>
      </table>
      {edit && <StaffForm s={edit} onClose={() => setEdit(null)} />}
    </div>
  );
}

function StaffForm({ s, onClose }: { s: Partial<Staff>; onClose: () => void }) {
  const [name, setName] = useState(s.name ?? '');
  const [role, setRole] = useState<Role>(s.role ?? 'cashier');
  const [pin, setPin] = useState('');
  const [max, setMax] = useState(String(s.max_discount_pct ?? 5));
  const [active, setActive] = useState(s.active ?? true);
  const [error, setError] = useState('');
  return (
    <Modal title={s.id ? `Edit ${s.name}` : 'Add staff'} onClose={onClose}>
      <form onSubmit={async (e) => {
        e.preventDefault();
        setError('');
        if (!name.trim()) return setError('Name is required');
        if (!s.id && !/^\d{4,6}$/.test(pin)) return setError('PIN must be 4 to 6 digits');
        if (pin && !/^\d{4,6}$/.test(pin)) return setError('PIN must be 4 to 6 digits');
        if (pin && (await pinInUse(pin, s.id))) return setError('Another person already uses that PIN');
        if (s.role === 'owner' && role !== 'owner') {
          const owners = (await db.staff.toArray()).filter((x) => x.role === 'owner' && x.active && !x.deleted_at);
          if (owners.length <= 1) return setError('The shop needs at least one owner');
        }
        const id = s.id ?? uuid();
        const pin_hash = pin ? await hashPin(pin, id) : s.pin_hash!;
        await db.transaction('rw', [db.staff, db.outbox], async () =>
          save<Staff>('staff', { ...s, id, name: name.trim(), role, pin_hash, active, max_discount_pct: Number(max) || 0 } as Staff));
        onClose();
      }}>
        <label className="field"><span>Name</span><input autoFocus value={name} onChange={(e) => setName(e.target.value)} /></label>
        <label className="field">
          <span>Role</span>
          <select value={role} onChange={(e) => setRole(e.target.value as Role)}>
            <option value="cashier">Cashier: sell, take payments, own shift</option>
            <option value="manager">Manager: also products, stock, voids, returns, reports</option>
            <option value="owner">Owner: everything, including staff and settings</option>
          </select>
        </label>
        <label className="field"><span>{s.id ? 'New PIN (leave empty to keep)' : 'PIN (4 to 6 digits)'}</span><input inputMode="numeric" value={pin} onChange={(e) => setPin(e.target.value.replace(/\D/g, ''))} /></label>
        <label className="field"><span>Largest discount without a manager (%)</span><input inputMode="decimal" value={max} onChange={(e) => setMax(e.target.value)} /></label>
        <label className="check"><input type="checkbox" checked={active} onChange={(e) => setActive(e.target.checked)} /> Can log in</label>
        {error && <p className="error">{error}</p>}
        <button className="primary big">Save</button>
      </form>
    </Modal>
  );
}

function CloudSettings() {
  const sync = useSyncExternalStore(subscribeSync, getSyncState);
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [shop, setShop] = useState<CloudShop | null>(null);
  const [prefix, setPrefix] = useState('B');
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);
  const act = async (fn: () => Promise<unknown>) => {
    setBusy(true);
    setError('');
    try { await fn(); } catch (e) { setError(e instanceof Error ? e.message : String(e)); }
    setBusy(false);
  };

  return (
    <div className="card">
      <h2>Cloud backup and sync</h2>
      {!cloudConfigured ? (
        <p className="muted">This copy of the app was built without a Supabase project, so everything stays on this device. Add the Supabase settings (see README) to turn on cloud sync.</p>
      ) : sync.connected ? (
        <>
          <p>Connected. {sync.lastSyncAt ? `Last sync ${new Date(sync.lastSyncAt).toLocaleString()}.` : ''}</p>
          {sync.error && <p className="error">{sync.error}</p>}
          <div className="btn-row">
            <button onClick={() => void act(() => syncNow())} disabled={busy}>Sync now</button>
            <button onClick={() => void act(() => cloudSignOut())} disabled={busy}>Disconnect</button>
          </div>
        </>
      ) : !shop ? (
        <form onSubmit={(e) => { e.preventDefault(); void act(async () => setShop(await cloudSignIn(email, password))); }}>
          <p className="muted small">Sign in with the shop owner's cloud account.</p>
          <label className="field"><span>Email</span><input type="email" value={email} onChange={(e) => setEmail(e.target.value)} /></label>
          <label className="field"><span>Password</span><input type="password" value={password} onChange={(e) => setPassword(e.target.value)} /></label>
          <button className="primary" disabled={busy}>Sign in</button>
        </form>
      ) : (
        <div>
          <p>Signed in to <strong>{shop.shop_name}</strong> ({shop.status}).</p>
          {shop.status === 'suspended' && <p className="error">This shop is suspended, so new sales will not upload.</p>}
          {!shop.has_data ? (
            <>
              <p className="muted">The cloud shop is empty. Upload this device's products, staff and sales to it.</p>
              <button className="primary" disabled={busy} onClick={() => void act(() => adoptLocalIntoCloud(shop))}>Upload this shop to the cloud</button>
            </>
          ) : (
            <>
              <p className="muted">The cloud shop already has data. This device will be set up as another till: its local data is replaced by the cloud copy.</p>
              <label className="field"><span>Bill number letter for this till</span><input maxLength={2} value={prefix} onChange={(e) => setPrefix(e.target.value.toUpperCase())} /></label>
              <button className="primary" disabled={busy || !prefix} onClick={() => void act(async () => { await replaceLocalWithCloud(shop, prefix); location.reload(); })}>Use the cloud shop on this till</button>
            </>
          )}
        </div>
      )}
      {error && <p className="error">{error}</p>}
    </div>
  );
}

function DeviceSettings() {
  const ctx = useLiveQuery(() => getContext(), []);
  const pending = useLiveQuery(() => db.outbox.count(), [], 0);
  const persisted = useLiveQuery(() => (navigator.storage?.persisted ? navigator.storage.persisted() : Promise.resolve(false)), [], false);
  return (
    <div className="card">
      <h2>This till</h2>
      <dl className="totals">
        <dt>Bill numbers</dt><dd className="mono">{ctx?.bill_prefix}-000001…</dd>
        <dt>Changes waiting to upload</dt><dd>{pending}</dd>
        <dt>Protected from browser clean-up</dt><dd>{persisted ? 'Yes' : 'No'}</dd>
      </dl>
      <p className="muted small">Starting over deletes everything on this device. Use it to reset the demo.</p>
      <div className="btn-row">
        <button className="danger" onClick={async () => {
          if (pending > 0 && getSyncState().connected) return alert(`${pending} changes have not uploaded yet. Sync first.`);
          if (!confirm('Delete all data on this device and start again?')) return;
          await wipeDevice();
          sessionStorage.clear();
          location.reload();
        }}>Start over on this device</button>
      </div>
    </div>
  );
}

function AuditLog() {
  const rows = useLiveQuery(() => db.audit_log.orderBy('created_at').reverse().limit(50).toArray(), [], []);
  const staff = useLiveQuery(() => db.staff.toArray(), [], []);
  const name = (id: string | null) => staff.find((s) => s.id === id)?.name ?? '';
  return (
    <div className="card">
      <h2>Audit log</h2>
      <p className="muted small">Voids, returns, stock changes and credit repayments, with who did them and who approved.</p>
      <table className="data">
        <thead><tr><th>When</th><th>Action</th><th>By</th><th>Approved by</th><th>Detail</th></tr></thead>
        <tbody>
          {rows.map((r) => (
            <tr key={r.id}><td>{new Date(r.created_at).toLocaleString()}</td><td className="cap">{r.action.replace('_', ' ')}</td><td>{name(r.staff_id)}</td><td>{name(r.approved_by)}</td><td>{r.detail}</td></tr>
          ))}
          {rows.length === 0 && <tr><td colSpan={5} className="muted">Nothing yet.</td></tr>}
        </tbody>
      </table>
    </div>
  );
}
