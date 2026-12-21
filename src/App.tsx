import { useLiveQuery } from 'dexie-react-hooks';
import { useEffect, useState } from 'react';
import { HashRouter, NavLink, Navigate, Route, Routes } from 'react-router-dom';
import { SyncBadge } from './components/SyncBadge';
import { atLeast } from './lib/auth';
import { db, getMeta } from './lib/db';
import { getContext, type ShopContext } from './lib/ids';
import { SessionCtx } from './lib/session';
import { startSync } from './lib/sync';
import type { Staff } from './lib/types';
import Bills from './pages/Bills';
import Customers from './pages/Customers';
import Login from './pages/Login';
import Products from './pages/Products';
import Reports from './pages/Reports';
import Sell from './pages/Sell';
import Settings from './pages/Settings';
import Setup from './pages/Setup';
import ShiftPage from './pages/Shift';
import Stock from './pages/Stock';

const STAFF_KEY = 'pos.staff';

export default function App() {
  const [ctx, setCtx] = useState<ShopContext | null | undefined>(undefined);
  const [staffId, setStaffId] = useState<string | null>(() => sessionStorage.getItem(STAFF_KEY));

  const load = async () => {
    const c = await getMeta<ShopContext | null>('context', null);
    if (c) await getContext();
    setCtx(c);
  };

  useEffect(() => {
    void load();
  }, []);

  useEffect(() => {
    if (!ctx) return;
    void startSync();
    // Ask the browser not to clear this shop's data when the disk is low.
    void navigator.storage?.persist?.();
  }, [ctx]);

  const store = useLiveQuery(() => (ctx ? db.stores.get(ctx.store_id) : undefined), [ctx?.store_id]);
  const staff = useLiveQuery(() => (staffId ? db.staff.get(staffId) : undefined), [staffId]);
  // Query Dexie directly here: live queries only notice changes to tables they read without other awaits first.
  const shift = useLiveQuery(
    () => (ctx ? db.shifts.where('device_id').equals(ctx.device_id).filter((s) => !s.closed_at).first() : undefined),
    [ctx?.device_id],
  );

  if (ctx === undefined) return <div className="center-screen muted">Loading…</div>;
  if (ctx === null) return <Setup onDone={() => void load()} />;
  if (!store) return <div className="center-screen muted">Loading shop…</div>;

  const login = (s: Staff) => {
    sessionStorage.setItem(STAFF_KEY, s.id);
    setStaffId(s.id);
  };
  const logout = () => {
    sessionStorage.removeItem(STAFF_KEY);
    setStaffId(null);
  };

  if (!staffId || (staff !== undefined && (!staff || !staff.active))) return <Login store={store} onLogin={login} />;
  if (!staff) return <div className="center-screen muted">Loading…</div>;

  const mgr = atLeast(staff, 'manager');
  return (
    <SessionCtx.Provider value={{ staff, store, shift, logout }}>
      <HashRouter>
        <div className="app">
          <header className="topbar">
            <div className="brand">{store.name}</div>
            <nav>
              <NavLink to="/sell">Sell</NavLink>
              <NavLink to="/bills">Bills</NavLink>
              <NavLink to="/customers">Customers</NavLink>
              {mgr && <NavLink to="/products">Products</NavLink>}
              {mgr && <NavLink to="/stock">Stock</NavLink>}
              {mgr && <NavLink to="/reports">Reports</NavLink>}
              <NavLink to="/shift">Shift</NavLink>
              <NavLink to="/settings">Settings</NavLink>
            </nav>
            <div className="who">
              <SyncBadge />
              <span className="user">{staff.name}</span>
              <button className="ghost light" onClick={logout} title="Lock the till">Lock</button>
            </div>
          </header>
          <main>
            <Routes>
              <Route path="/sell" element={<Sell />} />
              <Route path="/bills" element={<Bills />} />
              <Route path="/customers" element={<Customers />} />
              {mgr && <Route path="/products" element={<Products />} />}
              {mgr && <Route path="/stock" element={<Stock />} />}
              {mgr && <Route path="/reports" element={<Reports />} />}
              <Route path="/shift" element={<ShiftPage />} />
              <Route path="/settings" element={<Settings />} />
              <Route path="*" element={<Navigate to="/sell" replace />} />
            </Routes>
          </main>
        </div>
      </HashRouter>
    </SessionCtx.Provider>
  );
}
