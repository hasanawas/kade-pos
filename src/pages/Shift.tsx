import { useLiveQuery } from 'dexie-react-hooks';
import { Fragment, useState } from 'react';
import { db } from '../lib/db';
import { money, rs, toCents } from '../lib/money';
import { useSession } from '../lib/session';
import { closeShift, expectedCash, openShift } from '../lib/shifts';

export function OpenShiftForm() {
  const { staff } = useSession();
  const [float, setFloat] = useState('');
  const [error, setError] = useState('');
  return (
    <form
      className="card"
      onSubmit={async (e) => {
        e.preventDefault();
        try {
          await openShift(staff.id, toCents(float));
        } catch (err) {
          setError(err instanceof Error ? err.message : String(err));
        }
      }}
    >
      <label className="field">
        <span>Opening cash in drawer (Rs)</span>
        <input autoFocus inputMode="decimal" value={float} onChange={(e) => setFloat(e.target.value)} placeholder="e.g. 5000" />
      </label>
      {error && <p className="error">{error}</p>}
      <button className="primary big">Open shift</button>
    </form>
  );
}

export default function ShiftPage() {
  const { shift } = useSession();
  const expected = useLiveQuery(() => (shift ? expectedCash(shift) : Promise.resolve(0)), [shift?.id], 0);
  const summary = useLiveQuery(async () => {
    if (!shift) return null;
    const sales = (await db.sales.where('shift_id').equals(shift.id).toArray()).filter((s) => s.status !== 'voided');
    const byMethod = new Map<string, number>();
    for (const s of sales) {
      for (const p of await db.payments.where('sale_id').equals(s.id).toArray()) byMethod.set(p.method, (byMethod.get(p.method) ?? 0) + p.amount_cents);
    }
    return { bills: sales.filter((s) => s.status === 'completed').length, total: sales.reduce((a, s) => a + s.total_cents, 0), byMethod };
  }, [shift?.id]);
  const recent = useLiveQuery(() => db.shifts.orderBy('opened_at').reverse().filter((s) => !!s.closed_at).limit(10).toArray(), [], []);
  const staffList = useLiveQuery(() => db.staff.toArray(), [], []);
  const [counted, setCounted] = useState('');
  const [closed, setClosed] = useState<{ diff: number } | null>(null);

  return (
    <div className="page">
      <h1>Shift and cash</h1>
      {!shift ? (
        <div className="narrow">
          {closed && <p className={`note ${closed.diff === 0 ? 'ok' : ''}`}>Shift closed. {closed.diff === 0 ? 'Cash matched exactly.' : closed.diff > 0 ? `Cash over by ${rs(closed.diff)}.` : `Cash short by ${rs(-closed.diff)}.`}</p>}
          <OpenShiftForm />
        </div>
      ) : (
        <div className="grid2">
          <div className="card">
            <h2>Current shift</h2>
            <p className="muted">Opened {new Date(shift.opened_at).toLocaleString()} by {staffList.find((s) => s.id === shift.staff_id)?.name}</p>
            <dl className="totals">
              <dt>Bills</dt><dd>{summary?.bills ?? 0}</dd>
              <dt>Sales</dt><dd>{money(summary?.total ?? 0)}</dd>
              {[...(summary?.byMethod ?? new Map<string, number>()).entries()].map(([m, v]) => (<Fragment key={m}><dt className="cap">{m}</dt><dd>{money(v)}</dd></Fragment>))}
              <dt>Opening float</dt><dd>{money(shift.opening_float_cents)}</dd>
            </dl>
            <div className="grand"><span>Cash expected in drawer</span><strong>{rs(expected)}</strong></div>
          </div>
          <form
            className="card"
            onSubmit={async (e) => {
              e.preventDefault();
              if (!confirm(`Close the shift with ${rs(toCents(counted))} counted?`)) return;
              const s = await closeShift(shift, toCents(counted));
              setClosed({ diff: s.difference_cents ?? 0 });
              setCounted('');
            }}
          >
            <h2>Close shift</h2>
            <p className="muted">Count all the cash in the drawer, including the float.</p>
            <label className="field">
              <span>Cash counted (Rs)</span>
              <input inputMode="decimal" value={counted} onChange={(e) => setCounted(e.target.value)} />
            </label>
            {counted && (
              <p className="big-line">
                {toCents(counted) - expected === 0 ? 'Exact' : toCents(counted) - expected > 0 ? `Over by ${rs(toCents(counted) - expected)}` : `Short by ${rs(expected - toCents(counted))}`}
              </p>
            )}
            <button className="primary big" disabled={!counted}>Close shift</button>
          </form>
        </div>
      )}
      <h2>Recent shifts</h2>
      <table className="data">
        <thead><tr><th>Opened</th><th>Closed</th><th>By</th><th className="num">Expected</th><th className="num">Counted</th><th className="num">Over / short</th></tr></thead>
        <tbody>
          {recent.map((s) => (
            <tr key={s.id}>
              <td>{new Date(s.opened_at).toLocaleString()}</td>
              <td>{s.closed_at && new Date(s.closed_at).toLocaleString()}</td>
              <td>{staffList.find((x) => x.id === s.staff_id)?.name}</td>
              <td className="num">{money(s.expected_cash_cents ?? 0)}</td>
              <td className="num">{money(s.counted_cash_cents ?? 0)}</td>
              <td className={`num ${(s.difference_cents ?? 0) < 0 ? 'bad' : ''}`}>{money(s.difference_cents ?? 0)}</td>
            </tr>
          ))}
          {recent.length === 0 && <tr><td colSpan={6} className="muted">No closed shifts yet.</td></tr>}
        </tbody>
      </table>
    </div>
  );
}
