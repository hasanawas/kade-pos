import { db, getMeta, setMeta, SYNCED_TABLES, type SyncedTable } from './db';
import { clearContextCache, getContext, nowIso, setContext, uuid } from './ids';
import { supabase } from './supabase';

export interface SyncState {
  connected: boolean;
  online: boolean;
  syncing: boolean;
  lastSyncAt: string | null;
  error: string | null;
}

let state: SyncState = {
  connected: false,
  online: typeof navigator === 'undefined' ? true : navigator.onLine,
  syncing: false,
  lastSyncAt: null,
  error: null,
};
const listeners = new Set<() => void>();
const set = (patch: Partial<SyncState>) => {
  state = { ...state, ...patch };
  listeners.forEach((l) => l());
};
export const getSyncState = () => state;
export const subscribeSync = (l: () => void) => {
  listeners.add(l);
  return () => listeners.delete(l);
};

const PUSH_BATCH = 200;
const PAGE = 1000;

/** Send queued changes to the cloud. Entries leave the outbox only after the server confirms. */
async function push() {
  if (!supabase) return;
  const ctx = await getContext();
  for (;;) {
    const entries = await db.outbox.orderBy('seq').limit(PUSH_BATCH).toArray();
    if (entries.length === 0) return;
    const changes: { table: string; row: unknown }[] = [];
    const seen = new Set<string>();
    // Walk in queue order, but only send each row once, in its latest state.
    for (const e of entries) {
      const k = `${e.table}:${e.row_id}`;
      if (seen.has(k)) continue;
      seen.add(k);
      const row = await db.table(e.table).get(e.row_id);
      if (row) changes.push({ table: e.table, row });
    }
    changes.sort((a, b) => SYNCED_TABLES.indexOf(a.table as SyncedTable) - SYNCED_TABLES.indexOf(b.table as SyncedTable));
    const { error } = await supabase.rpc('sync_push', {
      changes,
      device: { id: ctx.device_id, store_id: ctx.store_id, bill_prefix: ctx.bill_prefix, name: navigator.userAgent.slice(0, 80) },
    });
    if (error) throw new Error(error.message);
    await db.outbox.bulkDelete(entries.map((e) => e.seq!));
  }
}

/** Fetch rows changed in the cloud since the last pull (other tills, the back office). */
async function pull() {
  if (!supabase) return;
  const pendingIds = new Set((await db.outbox.toArray()).map((e) => e.row_id));
  for (const table of SYNCED_TABLES) {
    let cursor = await getMeta<string>(`pull:${table}`, '1970-01-01T00:00:00Z');
    for (;;) {
      const { data, error } = await supabase.from(table).select('*').gt('updated_at', cursor).order('updated_at').limit(PAGE);
      if (error) throw new Error(`${table}: ${error.message}`);
      if (!data || data.length === 0) break;
      const rows = data.filter((r) => !pendingIds.has(r.id)).map(normalise);
      await db.table(table).bulkPut(rows);
      cursor = data[data.length - 1].updated_at;
      await setMeta(`pull:${table}`, cursor);
      if (data.length < PAGE) break;
    }
  }
}

/** Postgres numeric columns come back as numbers already; make sure arrays and nulls match local shapes. */
function normalise(r: Record<string, unknown>) {
  if ('extra_barcodes' in r && !Array.isArray(r.extra_barcodes)) r.extra_barcodes = [];
  return r;
}

let running: Promise<void> | null = null;

export async function syncNow() {
  if (!supabase || !state.connected || !navigator.onLine) return;
  if (running) return running;
  running = (async () => {
    set({ syncing: true });
    try {
      await push();
      await pull();
      const at = nowIso();
      await setMeta('last_sync_at', at);
      set({ lastSyncAt: at, error: null });
    } catch (e) {
      set({ error: e instanceof Error ? e.message : String(e) });
    } finally {
      set({ syncing: false });
      running = null;
    }
  })();
  return running;
}

let timer: ReturnType<typeof setInterval> | null = null;

export async function startSync() {
  window.addEventListener('online', () => {
    set({ online: true });
    void syncNow();
  });
  window.addEventListener('offline', () => set({ online: false }));
  set({ lastSyncAt: await getMeta<string | null>('last_sync_at', null) });
  if (!supabase) return;
  const { data } = await supabase.auth.getSession();
  set({ connected: !!data.session && (await getMeta<boolean>('cloud_linked', false)) });
  if (timer) clearInterval(timer);
  timer = setInterval(() => void syncNow(), 15000);
  void syncNow();
}

// ---------------- Linking this device to a cloud shop ----------------

export interface CloudShop {
  tenant_id: string;
  store_id: string;
  shop_name: string;
  status: string;
  has_data: boolean;
}

export async function cloudSignIn(email: string, password: string): Promise<CloudShop> {
  if (!supabase) throw new Error('Cloud is not configured for this build');
  const { error } = await supabase.auth.signInWithPassword({ email, password });
  if (error) throw new Error(error.message);
  const { data, error: e2 } = await supabase.rpc('my_shop');
  if (e2) throw new Error(e2.message);
  const shop = (Array.isArray(data) ? data[0] : data) as CloudShop | undefined;
  if (!shop) throw new Error('This login is not linked to a shop yet. Run create_shop for it first (see README).');
  return shop;
}

/**
 * Upload this device's shop into an empty cloud shop: every local row is re-stamped
 * with the cloud's hidden shop and branch IDs, then queued for upload.
 */
export async function adoptLocalIntoCloud(shop: CloudShop) {
  const ctx = await getContext();
  await db.transaction('rw', [...SYNCED_TABLES.map((t) => db.table(t)), db.outbox], async () => {
    await db.outbox.clear();
    for (const t of SYNCED_TABLES) {
      const rows = await db.table(t).toArray();
      for (const r of rows) {
        r.tenant_id = shop.tenant_id;
        r.store_id = shop.store_id;
      }
      if (t === 'stores') {
        await db.stores.clear();
        rows.forEach((r) => (r.id = shop.store_id));
      }
      await db.table(t).bulkPut(rows);
      await db.outbox.bulkAdd(rows.map((r) => ({ table: t, row_id: r.id, queued_at: nowIso() })));
    }
  });
  await setContext({ ...ctx, tenant_id: shop.tenant_id, store_id: shop.store_id });
  await linked();
}

/** Replace this device's data with the cloud shop (a second till, or a reinstall). */
export async function replaceLocalWithCloud(shop: CloudShop, billPrefix: string) {
  await db.transaction('rw', [...SYNCED_TABLES.map((t) => db.table(t)), db.outbox, db.meta, db.held_bills], async () => {
    for (const t of SYNCED_TABLES) await db.table(t).clear();
    await db.outbox.clear();
    await db.held_bills.clear();
    await db.meta.clear();
  });
  clearContextCache();
  await setContext({ tenant_id: shop.tenant_id, store_id: shop.store_id, device_id: uuid(), bill_prefix: billPrefix });
  await setMeta('bill_counter', 0);
  await setMeta('settings', { paper: '80', currency: 'LKR' });
  await linked();
}

async function linked() {
  await setMeta('cloud_linked', true);
  set({ connected: true, error: null });
  await syncNow();
}

export async function cloudSignOut() {
  const pending = await db.outbox.count();
  if (pending > 0) throw new Error(`${pending} changes are not uploaded yet. Connect to the internet and sync first.`);
  await supabase?.auth.signOut();
  await setMeta('cloud_linked', false);
  set({ connected: false });
}
