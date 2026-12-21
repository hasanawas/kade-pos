/** All money is stored as whole cents (integers) to avoid rounding drift. */
export const toCents = (rupees: number | string) => Math.round(Number(rupees || 0) * 100);
export const fromCents = (cents: number) => cents / 100;

const fmt = new Intl.NumberFormat('en-LK', { minimumFractionDigits: 2, maximumFractionDigits: 2 });
export const money = (cents: number) => fmt.format(cents / 100);
export const rs = (cents: number) => `Rs ${money(cents)}`;

export const qtyFmt = (q: number, unit: string) =>
  unit === 'each' || unit === 'pack' ? String(Math.round(q * 1000) / 1000) : `${(Math.round(q * 1000) / 1000).toFixed(3)} ${unit}`;

/** Tax already included in a tax-inclusive amount. */
export const inclusiveTax = (totalCents: number, ratePct: number) =>
  ratePct > 0 ? Math.round((totalCents * ratePct) / (100 + ratePct)) : 0;
