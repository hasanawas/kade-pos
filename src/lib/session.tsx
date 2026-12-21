import { createContext, useContext } from 'react';
import type { Shift, Staff, Store } from './types';

export interface Session {
  staff: Staff;
  store: Store;
  shift: Shift | undefined;
  logout: () => void;
}

export const SessionCtx = createContext<Session | null>(null);

export function useSession() {
  const s = useContext(SessionCtx);
  if (!s) throw new Error('No session');
  return s;
}
