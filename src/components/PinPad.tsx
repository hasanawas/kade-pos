import { useEffect, useState } from 'react';

export function PinPad({ onSubmit, error, length = 4 }: { onSubmit: (pin: string) => void; error?: string; length?: number }) {
  const [pin, setPin] = useState('');
  const press = (d: string) => setPin((p) => (p.length < 6 ? p + d : p));

  useEffect(() => {
    const k = (e: KeyboardEvent) => {
      if (/^\d$/.test(e.key)) press(e.key);
      else if (e.key === 'Backspace') setPin((p) => p.slice(0, -1));
      else if (e.key === 'Enter') submit();
    };
    window.addEventListener('keydown', k);
    return () => window.removeEventListener('keydown', k);
  });

  const submit = () => {
    if (pin.length >= length) {
      onSubmit(pin);
      setPin('');
    }
  };

  return (
    <div className="pinpad">
      <div className="pin-dots" aria-label={`${pin.length} digits entered`}>
        {Array.from({ length: Math.max(length, pin.length) }).map((_, i) => (
          <span key={i} className={i < pin.length ? 'on' : ''} />
        ))}
      </div>
      {error && <p className="error">{error}</p>}
      <div className="keys">
        {['1', '2', '3', '4', '5', '6', '7', '8', '9'].map((d) => (
          <button key={d} onClick={() => press(d)}>{d}</button>
        ))}
        <button className="ghost" onClick={() => setPin('')}>Clear</button>
        <button onClick={() => press('0')}>0</button>
        <button className="primary" onClick={submit}>OK</button>
      </div>
    </div>
  );
}
