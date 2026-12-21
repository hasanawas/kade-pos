import { useState } from 'react';
import { PinPad } from '../components/PinPad';
import { staffByPin } from '../lib/auth';
import type { Staff, Store } from '../lib/types';

export default function Login({ store, onLogin }: { store: Store; onLogin: (s: Staff) => void }) {
  const [error, setError] = useState('');
  return (
    <div className="center-screen">
      <div className="card login">
        <h1>{store.name}</h1>
        <p className="muted">Enter your PIN</p>
        <PinPad
          error={error}
          onSubmit={async (pin) => {
            const s = await staffByPin(pin);
            if (s) onLogin(s);
            else setError('Wrong PIN, try again');
          }}
        />
      </div>
    </div>
  );
}
