# Kadé POS

An offline-first point of sale for small grocery shops in Sri Lanka. It runs in the browser
(Chrome or Edge on a laptop, or an Android tablet), installs like an app, and keeps selling when
the internet is down. Sales are saved on the device first and copied to a Supabase database when
the connection is up.

"Kadé POS" is a working name. Change it in `index.html`, `vite.config.ts` and `src/pages/Setup.tsx`.

## Try it

```bash
npm install
npm run dev        # http://localhost:5173
```

Choose **Open the demo shop**. It loads about 60 Sri Lankan grocery products (English, Sinhala and
Tamil names), customers, suppliers and two weeks of sales. Demo PINs:

| Who | PIN | Can do |
| --- | --- | --- |
| Owner | 1234 | Everything |
| Shanthi (manager) | 1111 | Products, stock, reports, voids and returns |
| Kamal (cashier) | 0000 | Sell, take payments, own shift |

To reset the demo: Settings › This till › Start over on this device.

## What version 1 does

- **Sale screen**: scan barcodes (any USB or Bluetooth scanner that acts as a keyboard), search by
  English, Sinhala or Tamil name, loose goods by weight or by rupee amount ("Rs 100 of onions"),
  line and bill discounts with a manager PIN above each person's limit, hold and recall bills.
  Keys: F2 search, F4 pay, F8 hold, Enter on an empty search box pays.
- **Payments**: cash with change, card (records the slip reference, the card machine stays separate),
  bank transfer, QR, customer credit ("pay later" book) and split payments.
- **Receipts**: 58 mm or 80 mm thermal receipts through the browser, with Sinhala or Tamil item
  names, reprint marked as COPY.
- **Bills**: find past bills, reprint, void (manager PIN), return some items (manager PIN). Bills are
  never edited after they are finished; voids and returns create new records.
- **Products**: add, edit, extra barcodes, categories, cost and selling price, MRP, tax rate,
  reorder level, CSV import and export (Excel can save CSV).
- **Stock**: levels and value, low-stock and below-zero lists, goods received from suppliers,
  stock counts and wastage, history. Stock is a log of movements, never a single overwritten number.
- **Customers**: credit balances, limits, repayments, statement.
- **Shifts**: open with a float, close with a cash count, over or short.
- **Reports**: net sales, bills, average bill, gross profit, sales by day, best sellers, payment
  methods, sales by cashier.
- **Staff**: owner, manager, cashier with PINs (stored hashed) and discount limits. Audit log of
  sensitive actions.
- **Offline**: everything above works with no internet. The badge at the top shows Offline,
  Local only, Syncing or Synced, and how many changes are waiting to upload.

Version 1 is built for one shop with one branch. Every record still carries a hidden `tenant_id`
(shop) and `store_id` (branch), so more shops and branches can be switched on later without
moving data.

## Put it online (free)

### GitHub Pages (current hosting)

Every push to `main` runs `.github/workflows/deploy-pages.yml`, which tests, builds and publishes the
app at `https://<your-username>.github.io/<repo-name>/`. One-time setup: repository
**Settings › Pages › Source: GitHub Actions**. To turn on cloud sync, add repository variables
`VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` (Settings › Secrets and variables › Actions ›
Variables) and run the workflow again. Cloudflare Pages below is an alternative.

### 1. Supabase (database, logins, backups of sales)

1. Create a free project at [supabase.com](https://supabase.com). Pick the Singapore region (closest to Sri Lanka).
2. In **SQL Editor**, paste and run `supabase/migrations/20261221000000_init.sql`.
3. In **Authentication › Users**, add a user for the shop owner (email and password).
4. In **SQL Editor**, run: `select public.create_shop('Lanka Mini Mart', 'owner@example.com');`
5. In **Project Settings › API**, copy the Project URL and the `anon` public key.

To suspend a shop that stops paying: `select public.set_shop_status('<shop id>', 'suspended');`
(`'active'` to turn it back on). `select * from public.admin_shops;` lists every shop and when its tills last synced.

### 2. Cloudflare Pages (alternative hosting)

1. Push this repository to GitHub.
2. In Cloudflare, **Workers & Pages › Create › Pages › Connect to Git**, and choose the repository.
3. Build command `npm run build`, output folder `dist`.
4. Under **Environment variables**, add `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` from step 1.5.
5. Deploy. Every push to `main` deploys again; every branch gets its own preview link.

### 3. Link a till to the cloud

Open the app, sign in as owner, go to **Settings › Cloud backup and sync**, and sign in with the
owner's email and password.

- First till: choose **Upload this shop to the cloud**. The demo or real data on the device is copied up.
- Another till: it sees the shop already has data, asks for a bill letter (B, C…) and downloads the shop.

### 4. Backups and keep-awake (GitHub Actions)

The free Supabase plan has no backups and pauses after a week with no activity.

- `.github/workflows/backup.yml` takes an encrypted `pg_dump` every night at 02:00 Sri Lanka time and
  uploads it to Cloudflare R2. Add the secrets listed at the top of that file, then add a repository
  variable `BACKUPS_ENABLED` = `true`. Restore the newest backup into a spare project once a month to check it works.
- `.github/workflows/keep-awake.yml` pings the project every three days. Add repository variables
  `SUPABASE_URL` and `SUPABASE_ANON_KEY`.

## Hardware

- **Scanner**: any USB or Bluetooth barcode scanner in keyboard mode, with Enter after each scan.
- **Receipt printer**: any 58 mm or 80 mm thermal printer with a Windows driver. Make it the default
  printer, set paper width in Settings › Receipt printer, and in the driver set the paper to 80 mm
  (or 58 mm) roll. To print without the print dialog, start Chrome with `--kiosk-printing`
  (add it to the shortcut's Target, after `chrome.exe`).
- **Cash drawer**: plug it into the printer and turn on "open drawer when printing" in the printer driver.
- **Card machine**: stays separate. The cashier types the approval code from the slip.

## Development

```bash
npm test           # unit tests for sales, voids, returns, shifts, CSV
npm run build      # type check and production build
npm run lint
```

| Path | What it is |
| --- | --- |
| `src/lib/db.ts` | Local database (IndexedDB through Dexie) and the list of synced tables |
| `src/lib/ids.ts` | Hidden shop and branch IDs, `save()` that stamps rows and queues them for upload |
| `src/lib/sales.ts` | Cart maths, completing a sale, voids and returns |
| `src/lib/sync.ts` | Outbox push, changed-since pull, linking a till to a cloud shop |
| `src/lib/print.ts` | Receipt layout and printing |
| `src/lib/setup.ts` | New shop setup and demo data |
| `src/pages/` | Screens |
| `supabase/migrations/` | Postgres tables, row-level security, `sync_push`, admin functions |

### How sync works

1. Every change is written to the local database and, in the same transaction, an entry is added to
   the outbox.
2. Every 15 seconds when online (and as soon as the connection returns), the app sends the outbox to
   `sync_push` in batches. Rows that never change (bill lines, payments, stock movements) are
   "insert if new", so a batch sent twice does no harm. Editable rows (products, customers) are
   "last write wins". The shop ID is taken from the login on the server, never from the device.
3. The app then asks each table for rows changed since its last pull.

Row-level security in Postgres keeps each shop's rows apart even if the app had a bug.

## Not in version 1 yet

Label-scale barcodes, promotions, SMS or WhatsApp receipts, purchase orders and supplier credit,
expiry dates, several branches (planned as the paid tier), loyalty points, card terminal
integration, accounting export, and a separate admin console page (for now the admin functions run
in the Supabase SQL editor).
