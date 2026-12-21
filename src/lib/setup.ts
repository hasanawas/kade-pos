import { db, setMeta } from './db';
import { hashPin } from './auth';
import { clearContextCache, nowIso, save, setContext, uuid } from './ids';
import { completeSale, emptyCart, lineFromProduct, type Cart } from './sales';
import { stockLevels } from './stock';
import type { Category, Product, Staff, Store, Unit } from './types';

export interface SetupInput {
  shopName: string;
  address: string;
  phone: string;
  ownerName: string;
  ownerPin: string;
  withDemoData: boolean;
}

/** Create a brand-new shop on this device. The shop and branch IDs are hidden from the user. */
export async function setupShop(input: SetupInput) {
  const tenant_id = uuid();
  const store_id = uuid();
  const device_id = uuid();
  await setContext({ tenant_id, store_id, device_id, bill_prefix: 'A' });
  await setMeta('bill_counter', 0);
  await setMeta('settings', { paper: '80', currency: 'LKR' });

  // Hash outside the transaction: IndexedDB transactions close if they wait on other async work.
  const ownerId = uuid();
  const ownerHash = await hashPin(input.ownerPin, ownerId);
  await db.transaction('rw', [db.stores, db.staff, db.outbox], async () => {
    await save<Store>('stores', {
      id: store_id,
      name: input.shopName,
      address: input.address,
      phone: input.phone,
      receipt_header: '',
      receipt_footer: 'Thank you, come again! / ස්තූතියි / நன்றி',
    } as Store);
    await save<Staff>('staff', {
      id: ownerId,
      name: input.ownerName,
      role: 'owner',
      pin_hash: ownerHash,
      active: true,
      max_discount_pct: 100,
    } as Staff);
  });

  if (input.withDemoData) await loadDemoData();
}

export async function wipeDevice() {
  await db.delete();
  await db.open();
  clearContextCache();
}

// ---------- Demo data: a typical small Sri Lankan grocery (prices are rough examples) ----------

/** EAN-13 with the Sri Lanka GS1 prefix 479 and a valid check digit. */
function ean(n: number) {
  const base = `479${String(1000000 + n).padStart(9, '0')}`.slice(0, 12);
  const sum = base.split('').reduce((s, d, i) => s + Number(d) * (i % 2 ? 3 : 1), 0);
  return base + ((10 - (sum % 10)) % 10);
}

type Seed = [name: string, si: string, ta: string, cat: string, unit: Unit, weight: boolean, cost: number, price: number, stock: number];

const CATS = ['Rice & grains', 'Dhal & pulses', 'Spices', 'Dairy & eggs', 'Tea & coffee', 'Biscuits & snacks', 'Beverages', 'Oils & sauces', 'Bakery', 'Vegetables', 'Household', 'Personal care'];

const PRODUCTS: Seed[] = [
  ['Samba rice', 'සම්බා සහල්', 'சம்பா அரிசி', 'Rice & grains', 'kg', true, 230, 260, 120],
  ['Nadu rice', 'නාඩු සහල්', 'நாடு அரிசி', 'Rice & grains', 'kg', true, 205, 230, 150],
  ['Keeri samba rice', 'කීරි සම්බා', 'கீரி சம்பா', 'Rice & grains', 'kg', true, 290, 330, 60],
  ['Red raw rice', 'රතු කැකුළු', 'சிவப்பு பச்சை அரிசி', 'Rice & grains', 'kg', true, 200, 225, 80],
  ['Wheat flour', 'තිරිඟු පිටි', 'கோதுமை மா', 'Rice & grains', 'kg', true, 175, 200, 70],
  ['White sugar', 'සුදු සීනි', 'வெள்ளை சீனி', 'Rice & grains', 'kg', true, 245, 270, 90],
  ['Red dhal', 'රතු පරිප්පු', 'சிவப்பு பருப்பு', 'Dhal & pulses', 'kg', true, 290, 330, 60],
  ['Green gram', 'මුං ඇට', 'பச்சைப் பயறு', 'Dhal & pulses', 'kg', true, 720, 820, 20],
  ['Chickpeas', 'කඩල', 'கடலை', 'Dhal & pulses', 'kg', true, 480, 560, 25],
  ['Chilli powder 100g', 'මිරිස් කුඩු', 'மிளகாய்த் தூள்', 'Spices', 'each', false, 135, 160, 50],
  ['Curry powder 100g', 'තුනපහ කුඩු', 'கறித் தூள்', 'Spices', 'each', false, 150, 180, 50],
  ['Turmeric powder 50g', 'කහ කුඩු', 'மஞ்சள் தூள்', 'Spices', 'each', false, 110, 130, 40],
  ['Black pepper 50g', 'ගම්මිරිස්', 'மிளகு', 'Spices', 'each', false, 190, 220, 30],
  ['Salt 400g', 'ලුණු', 'உப்பு', 'Spices', 'each', false, 60, 75, 80],
  ['Full cream milk powder 400g', 'කිරි පිටි 400g', 'பால் மா 400g', 'Dairy & eggs', 'each', false, 1080, 1200, 40],
  ['Fresh milk 1L', 'දියර කිරි 1L', 'பால் 1L', 'Dairy & eggs', 'each', false, 480, 540, 24],
  ['Set yoghurt 80g', 'යෝගට්', 'தயிர்', 'Dairy & eggs', 'each', false, 70, 85, 60],
  ['Curd pot 900ml', 'මී කිරි', 'தயிர் சட்டி', 'Dairy & eggs', 'each', false, 520, 600, 10],
  ['Eggs (each)', 'බිත්තර', 'முட்டை', 'Dairy & eggs', 'each', false, 38, 45, 300],
  ['Butter 200g', 'බටර්', 'வெண்ணெய்', 'Dairy & eggs', 'each', false, 780, 880, 12],
  ['Tea leaves 200g', 'තේ කොළ 200g', 'தேயிலை 200g', 'Tea & coffee', 'each', false, 390, 450, 40],
  ['Tea bags 50', 'තේ කොළ පැකට් 50', 'தேநீர் பை 50', 'Tea & coffee', 'each', false, 460, 520, 30],
  ['Instant coffee 50g', 'කෝපි', 'காபி', 'Tea & coffee', 'each', false, 620, 700, 15],
  ['Cream crackers 190g', 'ක්‍රීම් ක්‍රැකර්', 'கிரீம் கிராக்கர்', 'Biscuits & snacks', 'each', false, 210, 240, 60],
  ['Marie biscuits 80g', 'මාරි බිස්කට්', 'மாரி பிஸ்கட்', 'Biscuits & snacks', 'each', false, 85, 100, 80],
  ['Chocolate biscuits 100g', 'චොකලට් බිස්කට්', 'சாக்லேட் பிஸ்கட்', 'Biscuits & snacks', 'each', false, 170, 200, 40],
  ['Potato chips 50g', 'අර්තාපල් චිප්ස්', 'உருளைக்கிழங்கு சிப்ஸ்', 'Biscuits & snacks', 'each', false, 130, 150, 50],
  ['Murukku 100g', 'මුරුක්කු', 'முறுக்கு', 'Biscuits & snacks', 'each', false, 120, 150, 30],
  ['Kokis pack', 'කොකිස්', 'கொக்கிஸ்', 'Biscuits & snacks', 'each', false, 200, 250, 20],
  ['Cola 1L', 'කෝලා 1L', 'கோலா 1L', 'Beverages', 'each', false, 280, 330, 36],
  ['Ginger beer 400ml', 'ජින්ජර් බියර්', 'இஞ்சி பீர்', 'Beverages', 'each', false, 150, 180, 48],
  ['Mineral water 1.5L', 'බෝතල් වතුර', 'குடிநீர்', 'Beverages', 'each', false, 110, 140, 60],
  ['King coconut', 'තැඹිලි', 'செவ்விளநீர்', 'Beverages', 'each', false, 90, 120, 20],
  ['Coconut oil 1L', 'පොල් තෙල් 1L', 'தேங்காய் எண்ணெய் 1L', 'Oils & sauces', 'each', false, 780, 880, 30],
  ['Vegetable oil 1L', 'එළවළු තෙල්', 'தாவர எண்ணெய்', 'Oils & sauces', 'each', false, 720, 820, 25],
  ['Tomato sauce 400g', 'තක්කාලි සෝස්', 'தக்காளி சாஸ்', 'Oils & sauces', 'each', false, 340, 390, 20],
  ['Soya sauce 350ml', 'සෝයා සෝස්', 'சோயா சாஸ்', 'Oils & sauces', 'each', false, 210, 250, 18],
  ['Coconut milk powder 300g', 'පොල්කිරි පිටි', 'தேங்காய்ப் பால் மா', 'Oils & sauces', 'each', false, 520, 600, 25],
  ['Coconut (each)', 'පොල් ගෙඩිය', 'தேங்காய்', 'Vegetables', 'each', false, 110, 140, 80],
  ['Bread loaf', 'පාන්', 'பாண்', 'Bakery', 'each', false, 130, 150, 25],
  ['Fish bun', 'මාළු පාන්', 'மீன் பன்', 'Bakery', 'each', false, 70, 90, 20],
  ['Big onions', 'ලොකු ළූණු', 'பெரிய வெங்காயம்', 'Vegetables', 'kg', true, 250, 300, 40],
  ['Red onions', 'රතු ළූණු', 'சின்ன வெங்காயம்', 'Vegetables', 'kg', true, 380, 450, 25],
  ['Potatoes', 'අර්තාපල්', 'உருளைக்கிழங்கு', 'Vegetables', 'kg', true, 280, 330, 40],
  ['Carrots', 'කැරට්', 'கரட்', 'Vegetables', 'kg', true, 300, 360, 20],
  ['Tomatoes', 'තක්කාලි', 'தக்காளி', 'Vegetables', 'kg', true, 260, 320, 15],
  ['Green chillies', 'අමු මිරිස්', 'பச்சை மிளகாய்', 'Vegetables', 'kg', true, 600, 720, 5],
  ['Garlic', 'සුදු ළූණු', 'வெள்ளைப்பூண்டு', 'Vegetables', 'kg', true, 650, 760, 8],
  ['Laundry soap bar', 'රෙදි සෝදන සබන්', 'சலவை சோப்பு', 'Household', 'each', false, 85, 100, 60],
  ['Washing powder 1kg', 'රෙදි සෝදන කුඩු', 'சலவைத் தூள்', 'Household', 'each', false, 580, 650, 20],
  ['Dishwash liquid 500ml', 'පිඟන් සෝදන දියර', 'பாத்திரம் கழுவும் திரவம்', 'Household', 'each', false, 330, 380, 20],
  ['Matches box', 'ගිනි පෙට්ටි', 'தீப்பெட்டி', 'Household', 'each', false, 8, 10, 200],
  ['Mosquito coils', 'මදුරු දඟර', 'கொசுச் சுருள்', 'Household', 'each', false, 150, 180, 30],
  ['Toilet soap 100g', 'නාන සබන්', 'குளியல் சோப்பு', 'Personal care', 'each', false, 135, 160, 50],
  ['Toothpaste 120g', 'දත් බෙහෙත්', 'பற்பசை', 'Personal care', 'each', false, 260, 300, 30],
  ['Shampoo sachet', 'ෂැම්පු පැකට්', 'ஷாம்பு பாக்கெட்', 'Personal care', 'each', false, 18, 25, 100],
  ['Sanitary pads 10s', 'සනීපාරක්ෂක තුවා', 'சானிட்டரி நாப்கின்', 'Personal care', 'each', false, 300, 350, 20],
];

async function loadDemoData() {
  const catIds = new Map<string, string>();
  const products: Product[] = [];
  const cashierId = uuid();
  const managerId = uuid();
  const cashierHash = await hashPin('0000', cashierId);
  const managerHash = await hashPin('1111', managerId);
  await db.transaction('rw', [db.categories, db.products, db.stock_movements, db.customers, db.suppliers, db.staff, db.outbox], async () => {
    for (const name of CATS) {
      const c = await save<Category>('categories', { name, parent_id: null } as Category);
      catIds.set(name, c.id);
    }
    let i = 1;
    for (const [name, si, ta, cat, unit, weight, cost, price, stock] of PRODUCTS) {
      const p = await save<Product>('products', {
        name, name_si: si, name_ta: ta,
        barcode: weight ? `2${String(100 + i).padStart(4, '0')}` : ean(i),
        extra_barcodes: [],
        category_id: catIds.get(cat) ?? null,
        unit, sold_by_weight: weight,
        cost_cents: cost * 100, price_cents: price * 100, mrp_cents: price * 100,
        tax_rate: 0,
        reorder_level: weight ? 10 : 10,
        active: true,
      });
      products.push(p);
      await save('stock_movements', { product_id: p.id, qty: stock, reason: 'opening', source_id: null, note: 'Opening stock' });
      i++;
    }
    for (const [name, phone, limit] of [['Mrs. Perera', '0771234567', 20000], ['Mr. Fernando', '0712345678', 10000], ['Nimal (three-wheel)', '0759876543', 5000], ['Fathima', '0764567890', 15000]] as const) {
      await save('customers', { name, phone, credit_limit_cents: limit * 100 });
    }
    for (const [name, phone] of [['Lanka Wholesale Traders', '0112345678'], ['Pettah Rice Stores', '0112987654'], ['Island Dairy Distributors', '0114567890']]) {
      await save('suppliers', { name, phone });
    }
    await save<Staff>('staff', { id: cashierId, name: 'Kamal (cashier)', role: 'cashier', pin_hash: cashierHash, active: true, max_discount_pct: 5 } as Staff);
    await save<Staff>('staff', { id: managerId, name: 'Shanthi (manager)', role: 'manager', pin_hash: managerHash, active: true, max_discount_pct: 20 } as Staff);
  });

  // Two weeks of sales history, so the reports have something to show.
  const owner = (await db.staff.toArray()).find((s) => s.role === 'owner')!;
  const cashier = (await db.staff.toArray()).find((s) => s.role === 'cashier')!;
  const customers = await db.customers.toArray();
  let seed = 7;
  const rand = () => ((seed = (seed * 16807) % 2147483647) / 2147483647);
  const pick = <T,>(a: T[]) => a[Math.floor(rand() * a.length)];
  const popular = products.filter((p) => !p.sold_by_weight);
  const weighed = products.filter((p) => p.sold_by_weight);

  for (let day = 14; day >= 1; day--) {
    const bills = 8 + Math.floor(rand() * 10);
    for (let b = 0; b < bills; b++) {
      const at = new Date();
      at.setDate(at.getDate() - day);
      at.setHours(7 + Math.floor(rand() * 13), Math.floor(rand() * 60), 0, 0);
      const cart: Cart = emptyCart();
      const n = 1 + Math.floor(rand() * 5);
      for (let k = 0; k < n; k++) {
        if (rand() < 0.35) {
          const p = pick(weighed);
          cart.lines.push(lineFromProduct(p, Math.round((0.25 + rand() * 2.5) * 4) / 4));
        } else {
          const p = pick(popular);
          cart.lines.push(lineFromProduct(p, 1 + Math.floor(rand() * 3)));
        }
      }
      const total = cart.lines.reduce((s, l) => s + Math.round(l.unit_price_cents * l.qty), 0);
      const r = rand();
      let payments;
      if (r < 0.1) {
        cart.customer_id = pick(customers).id;
        payments = [{ method: 'credit' as const, amount_cents: total }];
      } else if (r < 0.25) {
        payments = [{ method: 'card' as const, amount_cents: total, reference: String(100000 + Math.floor(rand() * 899999)) }];
      } else {
        const tendered = Math.ceil(total / 50000) * 50000;
        payments = [{ method: 'cash' as const, amount_cents: tendered, tendered_cents: tendered }];
      }
      const sale = await completeSale(cart, payments, rand() < 0.7 ? cashier.id : owner.id, null);
      await backdate(sale.id, at.toISOString());
    }
  }
  // Top the opening stock up so today's levels match the seed list (a few items are low on purpose).
  const levels = await stockLevels();
  const target = new Map(PRODUCTS.map((r) => [r[0], r[8]]));
  for (const p of products) {
    const gap = (target.get(p.name) ?? 0) - (levels.get(p.id) ?? 0);
    if (gap === 0) continue;
    const opening = await db.stock_movements.filter((m) => m.product_id === p.id && m.reason === 'opening').first();
    if (opening) await db.stock_movements.update(opening.id, { qty: Math.round((opening.qty + gap) * 1000) / 1000 });
  }
  await setMeta('demo_loaded_at', nowIso());
}

async function backdate(saleId: string, at: string) {
  await db.sales.update(saleId, { created_at: at, updated_at: at });
  await db.sale_items.where('sale_id').equals(saleId).modify({ created_at: at, updated_at: at });
  await db.payments.where('sale_id').equals(saleId).modify({ created_at: at, updated_at: at });
  await db.stock_movements.filter((m) => m.source_id === saleId).modify({ created_at: at, updated_at: at });
  await db.customer_ledger.filter((m) => m.sale_id === saleId).modify({ created_at: at, updated_at: at });
}
