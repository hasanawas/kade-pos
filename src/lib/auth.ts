import { db } from './db';
import type { Role, Staff } from './types';

/** PINs are never stored in plain text: each is hashed with its own staff ID as salt. */
export async function hashPin(pin: string, staffId: string) {
  const data = new TextEncoder().encode(`pos-pin:${staffId}:${pin}`);
  const buf = await crypto.subtle.digest('SHA-256', data);
  return Array.from(new Uint8Array(buf)).map((b) => b.toString(16).padStart(2, '0')).join('');
}

export async function staffByPin(pin: string): Promise<Staff | undefined> {
  const all = await db.staff.toArray();
  for (const s of all) {
    if (s.active && !s.deleted_at && s.pin_hash === (await hashPin(pin, s.id))) return s;
  }
  return undefined;
}

export async function pinInUse(pin: string, exceptId?: string) {
  const s = await staffByPin(pin);
  return !!s && s.id !== exceptId;
}

const rank: Record<Role, number> = { cashier: 1, manager: 2, owner: 3 };
export const atLeast = (s: Staff | null | undefined, role: Role) => !!s && rank[s.role] >= rank[role];
