# Kadé POS — Android app

A point of sale for small Sri Lankan businesses (grocery shops, hotels and
restaurants, retail shops). Everything is stored on the phone in SQLite.
No server, no account, no internet needed.

## Get the app on a phone

1. Open the repository's **Actions** tab, pick the latest green **Android app** run.
2. Under **Artifacts**, download `kade-pos-apk` and unzip it.
3. Copy `app-release.apk` to the phone and open it (allow "install unknown apps").

## Features

- First-run setup: choose Grocery, Restaurant / hotel or Retail, with optional demo data.
- Every feature can be switched on or off in Settings > Features: barcodes, weighed
  items, stock, customer credit, shifts, discounts, tables, kitchen tickets, menu grid,
  Sinhala/Tamil names, manager PIN approval.
- Selling: search, camera barcode scan, weighed items, discounts, hold bills,
  tables with running orders, kitchen tickets, service charge.
- Payments: cash with change, card, QR, bank transfer, customer credit, split payments.
- Receipts: print (any printer Android can print to) or share as PDF / text.
- Bills: reprint, return items, void (with manager approval).
- Stock: receive, count, wastage, history. Credit book with repayments.
- Shifts with cash counts. Reports for today, 7 and 30 days.
- Staff with PINs and roles (cashier, manager, owner). Audit log.
- Backup: export everything to a file (share to Drive, WhatsApp, email) and restore.

## Develop

```sh
flutter pub get
dart analyze lib test
flutter test                                   # logic + two full UI flows
SCREENSHOTS=1 flutter test --update-goldens    # save screen PNGs to test/screenshots/
flutter run                                    # on a connected phone or emulator
```

## Play Store signing

Release builds are signed with a debug key unless these repository secrets exist:
`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`,
`ANDROID_KEY_PASSWORD`. The workflow then also produces a signed `.aab` for the Play Console.
