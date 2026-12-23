# Mudalali — Android app

A point of sale and invoicing app for Sri Lankan businesses: grocery
shops, hotels and restaurants, retail shops, salons, repair shops and home
businesses. Everything is stored on the phone in SQLite. No server, no
account, no login, no internet needed. Several businesses can live on one phone.

## Get the app on a phone

1. Open the repository's **Actions** tab, pick the latest green **Android app** run.
2. Under **Artifacts**, download `kade-pos-apk` and unzip it.
3. Copy `app-release.apk` to the phone and open it (allow "install unknown apps").

## Features

- First page: business name, owner, phone, email, address, VAT/BR number, currency and
  business type (Grocery, Restaurant / hotel, Other shop, Salon / repairs / services),
  with optional demo data. No PIN needed; a PIN lock can be turned on in Settings.
- Several businesses on one phone, each with its own data. Switch from More.
- Documents: invoice, quotation, cash receipt, proforma invoice, delivery note,
  credit note, purchase order. Each type can be switched on or off, has its own number
  series and default notes. Quotations become invoices; invoices take part payments.
- Invoice design: Modern, Classic or Simple template, colour, A4/A5/Letter, logo,
  and switches for VAT number, line numbers, discount column, bank details, terms,
  signature line and a payment QR code. Live preview.
- Send any document as a PDF on WhatsApp, Gmail or any app, open a WhatsApp chat
  with the customer, print, or preview. Any till bill can also be sent as an A4 invoice.
- Expenses, suppliers, and profit after expenses in reports.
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
- Backup: save a file to Google Drive (Gmail account), iCloud Drive, email or WhatsApp,
  with a reminder after a week; restore from that file.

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

- The app's ID on Google Play is `io.github.hasanawas.pos`. It can never change after the first upload.
- Keep the key file and its passwords in a safe place. Every update must be signed with the same key.
- The privacy policy is `web/privacy.html`, live at https://hasanawas.github.io/kade-pos/privacy.html.
  Update it, and the Data safety form in the Play Console, when the app starts to use data in a new way.
