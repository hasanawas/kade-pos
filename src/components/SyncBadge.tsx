import { useLiveQuery } from 'dexie-react-hooks';
import { useSyncExternalStore } from 'react';
import { db } from '../lib/db';
import { getSyncState, subscribeSync, syncNow } from '../lib/sync';

export function SyncBadge() {
  const s = useSyncExternalStore(subscribeSync, getSyncState);
  const pending = useLiveQuery(() => db.outbox.count(), [], 0);
  let label: string;
  let cls: string;
  if (!s.online) {
    label = 'Offline';
    cls = 'warn';
  } else if (!s.connected) {
    label = 'Local only';
    cls = 'muted';
  } else if (s.error) {
    label = 'Sync problem';
    cls = 'bad';
  } else if (s.syncing) {
    label = 'Syncing…';
    cls = 'ok';
  } else {
    label = pending ? 'Online' : 'Synced';
    cls = 'ok';
  }
  const title = [
    s.error ?? '',
    s.connected ? `Last sync: ${s.lastSyncAt ? new Date(s.lastSyncAt).toLocaleString() : 'never'}` : 'Not connected to the cloud. Sales are saved on this device.',
  ].filter(Boolean).join('\n');
  return (
    <button className={`badge ${cls}`} title={title} onClick={() => void syncNow()}>
      <span className="dot" /> {label}
      {pending > 0 && s.connected && <span className="count">{pending} to send</span>}
    </button>
  );
}
