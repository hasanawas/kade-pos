import { useState } from 'react';
import { atLeast, staffByPin } from '../lib/auth';
import type { Staff } from '../lib/types';
import { Modal } from './Modal';
import { PinPad } from './PinPad';

/** Asks for a manager or owner PIN before a sensitive action (void, return, big discount). */
export function ManagerApproval({ reason, onApproved, onClose }: { reason: string; onApproved: (m: Staff) => void; onClose: () => void }) {
  const [error, setError] = useState('');
  return (
    <Modal title="Manager approval" onClose={onClose}>
      <p className="muted">{reason}</p>
      <PinPad
        error={error}
        onSubmit={async (pin) => {
          const s = await staffByPin(pin);
          if (!s) return setError('Wrong PIN');
          if (!atLeast(s, 'manager')) return setError(`${s.name} is not a manager`);
          onApproved(s);
        }}
      />
    </Modal>
  );
}
