import { StrictMode } from 'react';
import { createRoot } from 'react-dom/client';
import { registerSW } from 'virtual:pwa-register';
import App from './App';
import './index.css';

// New versions install in the background; the till reloads only when no bill is open.
const updateSW = registerSW({
  onNeedRefresh() {
    const tryUpdate = () => {
      const cart = sessionStorage.getItem('pos.cart');
      const open = cart && (JSON.parse(cart) as { lines: unknown[] }).lines.length > 0;
      if (!open) void updateSW(true);
      else setTimeout(tryUpdate, 30000);
    };
    tryUpdate();
  },
});

createRoot(document.getElementById('root')!).render(
  <StrictMode>
    <App />
  </StrictMode>,
);
