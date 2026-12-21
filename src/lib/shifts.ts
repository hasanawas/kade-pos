import { db } from './db';
import { getContext, nowIso, save } from './ids';
import type { Shift } from './types';

export async function openShiftForDevice(): Promise<Shift | undefined> {
  const ctx = await getContext();
  const shifts = await db.shifts.where('device_id').equals(ctx.device_id).toArray();
  return shifts.find((s) => !s.closed_at);
}

export async function openShift(staffId: string, floatCents: number) {
  if (await openShiftForDevice()) throw new Error('A shift is already open on this till');
  const ctx = await getContext();
  return db.transaction('rw', [db.shifts, db.outbox], async () =>
    save<Shift>('shifts', {
      device_id: ctx.device_id,
      staff_id: staffId,
      opened_at: nowIso(),
      closed_at: null,
      opening_float_cents: floatCents,
      expected_cash_cents: null,
      counted_cash_cents: null,
      difference_cents: null,
    } as Shift),
  );
}

/** Cash that should be in the drawer: float + cash taken − change given − cash refunds. */
export async function expectedCash(shift: Shift) {
  const sales = await db.sales.where('shift_id').equals(shift.id).toArray();
  let cash = shift.opening_float_cents;
  for (const s of sales) {
    if (s.status === 'voided') continue;
    const pays = await db.payments.where('sale_id').equals(s.id).toArray();
    for (const p of pays) if (p.method === 'cash') cash += p.amount_cents;
  }
  return cash;
}

export async function closeShift(shift: Shift, countedCents: number) {
  const expected = await expectedCash(shift);
  return db.transaction('rw', [db.shifts, db.outbox], async () =>
    save<Shift>('shifts', {
      ...shift,
      closed_at: nowIso(),
      expected_cash_cents: expected,
      counted_cash_cents: countedCents,
      difference_cents: countedCents - expected,
    }),
  );
}
