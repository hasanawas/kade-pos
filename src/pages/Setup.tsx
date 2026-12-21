import { useState } from 'react';
import { setupShop } from '../lib/setup';

export default function Setup({ onDone }: { onDone: () => void }) {
  const [shopName, setShopName] = useState('');
  const [address, setAddress] = useState('');
  const [phone, setPhone] = useState('');
  const [ownerName, setOwnerName] = useState('');
  const [pin, setPin] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');

  const go = async (demo: boolean) => {
    setError('');
    if (!demo) {
      if (!shopName.trim() || !ownerName.trim()) return setError('Enter the shop name and your name');
      if (!/^\d{4,6}$/.test(pin)) return setError('Choose a PIN of 4 to 6 digits');
    }
    setBusy(true);
    try {
      await setupShop(
        demo
          ? { shopName: 'Lanka Mini Mart', address: '123 Galle Road, Colombo 03', phone: '011 234 5678', ownerName: 'Owner', ownerPin: '1234', withDemoData: true }
          : { shopName: shopName.trim(), address, phone, ownerName: ownerName.trim(), ownerPin: pin, withDemoData: false },
      );
      onDone();
    } catch (e) {
      setError(e instanceof Error ? e.message : String(e));
      setBusy(false);
    }
  };

  return (
    <div className="center-screen">
      <div className="card setup">
        <h1>Welcome to Kadé POS</h1>
        <p className="muted">A simple till for grocery shops. It works without internet.</p>
        <div className="demo-box">
          <h2>Try it with a demo shop</h2>
          <p className="muted small">Loads about 60 Sri Lankan grocery products, customers, suppliers and two weeks of sales. PINs: owner 1234, manager 1111, cashier 0000.</p>
          <button className="primary big" disabled={busy} onClick={() => void go(true)}>{busy ? 'Setting up…' : 'Open the demo shop'}</button>
        </div>
        <h2>Or set up your own shop</h2>
        <form onSubmit={(e) => { e.preventDefault(); void go(false); }}>
          <label className="field"><span>Shop name</span><input value={shopName} onChange={(e) => setShopName(e.target.value)} /></label>
          <label className="field"><span>Address</span><input value={address} onChange={(e) => setAddress(e.target.value)} /></label>
          <label className="field"><span>Phone</span><input value={phone} onChange={(e) => setPhone(e.target.value)} /></label>
          <label className="field"><span>Your name (owner)</span><input value={ownerName} onChange={(e) => setOwnerName(e.target.value)} /></label>
          <label className="field"><span>Your PIN (4 to 6 digits)</span><input inputMode="numeric" type="password" value={pin} onChange={(e) => setPin(e.target.value.replace(/\D/g, ''))} /></label>
          {error && <p className="error">{error}</p>}
          <button disabled={busy}>Create my shop</button>
        </form>
      </div>
    </div>
  );
}
