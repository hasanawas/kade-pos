import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../data/industries.dart';
import '../data/models.dart';
import '../state/app_state.dart';

/// Everything printed on an invoice, quotation, receipt or other document.
class InvoiceDoc {
  final InvoiceKind kind;
  final String number;
  final String? titleOverride;
  final DateTime date;
  final DateTime? dueDate;
  final String customerName, customerPhone, customerEmail, customerAddress;
  final List<InvoiceLine> lines;
  final int subtotalCents, discountCents, taxCents, totalCents, paidCents;
  final double taxPct;
  final String notes, status, taxLabel;
  final List<({String label, int cents, DateTime at})> payments;

  /// What this kind of business writes on a bill, such as the vehicle number.
  final Map<String, String> details;

  /// Bill to bill: what is still to pay for older bills when this one is given.
  final int oldBillsCents;

  /// Product photos by product id, shown next to the items.
  final Map<String, Uint8List> photos;
  InvoiceDoc({
    required this.kind, required this.number, this.titleOverride, required this.date, this.dueDate, required this.customerName,
    this.customerPhone = '', this.customerEmail = '', this.customerAddress = '', required this.lines,
    required this.subtotalCents, this.discountCents = 0, this.taxCents = 0, this.taxPct = 0, required this.totalCents,
    this.paidCents = 0, this.notes = '', this.status = '', this.payments = const [], this.taxLabel = '', this.photos = const {}, this.details = const {}, this.oldBillsCents = 0,
  });
  String get title => titleOverride ?? kind.label;
  int get balanceCents => totalCents - paidCents;
}

pw.ThemeData? _fonts;

/// Roboto, bundled with the app, so names with accents print correctly.
Future<pw.ThemeData> pdfTheme() async {
  if (_fonts != null) return _fonts!;
  try {
    final r = pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Regular.ttf'));
    final b = pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Bold.ttf'));
    _fonts = pw.ThemeData.withFont(base: r, bold: b);
  } catch (_) {
    _fonts = pw.ThemeData.base();
  }
  return _fonts!;
}

/// Sinhala and Tamil need text shaping that PDF fonts here do not do; leave those letters out.
String _clean(String s) => s.replaceAll(RegExp(r'[\u0B80-\u0BFF\u0D80-\u0DFF\u200C\u200D]'), '').trim();

PdfPageFormat _paper(String p) => switch (p) {
      'a5' => PdfPageFormat.a5,
      'letter' => PdfPageFormat.letter,
      _ => PdfPageFormat.a4,
    };

/// The item's text, with its photo in front when there is one.
Object _describe(InvoiceDoc d, int i, bool photos, double size, double fs) {
  final l = d.lines[i];
  final img = photos ? d.photos[l.productId] : null;
  if (img == null || img.isEmpty) return _clean(l.description);
  return pw.Row(children: [
    pw.ClipRRect(horizontalRadius: 3, verticalRadius: 3, child: pw.Image(pw.MemoryImage(img), width: size, height: size, fit: pw.BoxFit.cover)),
    pw.SizedBox(width: 6),
    pw.Expanded(child: pw.Text(_clean(l.description), style: pw.TextStyle(fontSize: fs))),
  ]);
}

/// The owner's terms. A bill to bill invoice has no days to pay, so the ready-made sentence about them changes.
String _termsFor(ShopConfig cfg, InvoiceDoc d) =>
    d.details[howToPay] == 'Bill to bill' ? cfg.invoiceTerms.replaceAll(RegExp(r'Payment due within \d+ days\.?'), 'Please pay this bill when the next one is delivered.') : cfg.invoiceTerms;

Future<Uint8List> invoicePdf(ShopConfig cfg, InvoiceDoc d, {Uint8List? logo}) async {
  final st = cfg.style;
  final theme = await pdfTheme();
  final doc = pw.Document(title: _clean('${cfg.shopName} - ${d.title} ${d.number}'), author: _clean(cfg.shopName), theme: theme);
  final simple = st.template == 'simple';
  final modern = st.template == 'modern';
  final brand = simple ? PdfColors.black : PdfColor.fromInt(st.color);
  final side = st.template == 'side';
  final elegant = st.template == 'elegant';
  final onBrand = brand.luminance > 0.35 ? PdfColors.black : PdfColors.white;
  PdfColor tint(double a) => PdfColor(1 - (1 - brand.red) * a, 1 - (1 - brand.green) * a, 1 - (1 - brand.blue) * a);
  final teal = simple ? PdfColors.grey700 : PdfColor.fromInt(0xFF14B8A6);
  final grey = PdfColors.grey700;
  final small = st.paper == 'a5';
  final fs = small ? 8.0 : 9.0;
  final df = DateFormat('d MMM yyyy');
  final prices = d.kind.showsPrices;
  String m(int c) => amount(c);

  pw.Widget kv(String k, String v, {bool bold = false, PdfColor? color, double? size}) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 2),
        child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          pw.Text(k, style: pw.TextStyle(fontSize: size ?? fs + 1, color: color ?? grey, fontWeight: bold ? pw.FontWeight.bold : null)),
          pw.Text(v, style: pw.TextStyle(fontSize: size ?? fs + 1, color: color, fontWeight: bold ? pw.FontWeight.bold : null)),
        ]),
      );
  pw.Widget label(String t, {PdfColor? color}) =>
      pw.Text(t.toUpperCase(), style: pw.TextStyle(fontSize: fs - 1, color: color ?? grey, fontWeight: pw.FontWeight.bold, letterSpacing: 0.6));

  final contact = [cfg.address, cfg.phone, cfg.email].map(_clean).where((s) => s.isNotEmpty);
  final logoBox = (st.showLogo && logo != null)
      ? pw.Container(width: small ? 48 : 64, height: small ? 48 : 64, margin: const pw.EdgeInsets.only(right: 12), child: pw.Image(pw.MemoryImage(logo), fit: pw.BoxFit.contain))
      : null;

  pw.Widget business(PdfColor nameColor, PdfColor infoColor) => pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        ?logoBox,
        pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Text(_clean(cfg.shopName), style: pw.TextStyle(fontSize: small ? 15 : 18, fontWeight: pw.FontWeight.bold, color: nameColor)),
          for (final line in contact) pw.Text(line, style: pw.TextStyle(fontSize: fs, color: infoColor)),
          if (st.showTaxNo && cfg.taxNo.isNotEmpty) pw.Text('VAT / BR No: ${_clean(cfg.taxNo)}', style: pw.TextStyle(fontSize: fs, color: infoColor)),
        ]),
      ]);

  pw.Widget titleBlock(PdfColor color, PdfColor sub) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
        pw.Text(d.title.toUpperCase(), style: pw.TextStyle(fontSize: small ? 16 : 21, fontWeight: pw.FontWeight.bold, color: color, letterSpacing: 1)),
        pw.SizedBox(height: 4),
        pw.Text(d.number, style: pw.TextStyle(fontSize: fs + 2, color: sub)),
        if (d.status.isNotEmpty)
          pw.Container(
            margin: const pw.EdgeInsets.only(top: 4),
            padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: pw.BoxDecoration(border: pw.Border.all(color: color), borderRadius: pw.BorderRadius.circular(3)),
            child: pw.Text(d.status.toUpperCase(), style: pw.TextStyle(fontSize: fs - 1, color: color, fontWeight: pw.FontWeight.bold)),
          ),
      ]);

  final header = modern
      ? pw.Container(
          padding: const pw.EdgeInsets.all(18),
          decoration: pw.BoxDecoration(color: brand, borderRadius: pw.BorderRadius.circular(6)),
          child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Expanded(child: business(PdfColors.white, PdfColors.grey200)),
            titleBlock(PdfColors.white, PdfColors.grey200),
          ]),
        )
      : elegant
      ? pw.Column(children: [
          if (st.showLogo && logo != null) pw.Container(width: small ? 48 : 64, height: small ? 48 : 64, margin: const pw.EdgeInsets.only(bottom: 8), child: pw.Image(pw.MemoryImage(logo), fit: pw.BoxFit.contain)),
          pw.Text(_clean(cfg.shopName).toUpperCase(), textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: small ? 15 : 19, color: brand, letterSpacing: 4)),
          pw.SizedBox(height: 5),
          pw.Text([...contact, if (st.showTaxNo && cfg.taxNo.isNotEmpty) 'VAT / BR No: ${_clean(cfg.taxNo)}'].join('   ·   '), textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: fs, color: grey)),
          pw.SizedBox(height: 14),
          pw.Container(height: 0.6, color: brand),
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 8),
            child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
              pw.Text(d.title.toUpperCase(), style: pw.TextStyle(fontSize: small ? 11 : 13, color: brand, letterSpacing: 3)),
              pw.Text([d.number, if (d.status.isNotEmpty) d.status].join('   ·   '), style: pw.TextStyle(fontSize: fs + 2)),
            ]),
          ),
          pw.Container(height: 0.6, color: brand),
        ])
      : side
      ? pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Expanded(child: business(brand, grey)),
          titleBlock(brand, PdfColors.black),
        ])
      : pw.Column(children: [
          pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Expanded(child: business(brand, grey)),
            titleBlock(brand, PdfColors.black),
          ]),
          pw.SizedBox(height: 14),
          pw.Container(height: simple ? 0.8 : 3, color: simple ? PdfColors.black : teal),
        ]);

  final cols = <String>[
    if (st.showItemNo) '#',
    'Description',
    'Qty',
    if (prices) 'Unit price',
    if (prices && st.showDiscount) 'Discount',
    if (prices) 'Amount',
  ];
  final rows = [
    for (var i = 0; i < d.lines.length; i++)
      [
        if (st.showItemNo) '${i + 1}',
        _describe(d, i, st.showPhotos, small ? 18.0 : 24.0, fs),
        qtyText(d.lines[i].qty, d.lines[i].unit),
        if (prices) m(d.lines[i].unitPriceCents),
        if (prices && st.showDiscount) d.lines[i].discountCents == 0 ? '' : m(d.lines[i].discountCents),
        if (prices) m(d.lines[i].totalCents),
      ],
  ];
  final widths = <int, pw.TableColumnWidth>{};
  final aligns = <int, pw.Alignment>{};
  for (var i = 0; i < cols.length; i++) {
    final c = cols[i];
    widths[i] = switch (c) {
      '#' => const pw.FixedColumnWidth(20),
      'Description' => const pw.FlexColumnWidth(4),
      'Qty' => const pw.FixedColumnWidth(52),
      'Discount' => const pw.FixedColumnWidth(56),
      _ => const pw.FixedColumnWidth(70),
    };
    aligns[i] = (c == 'Description' || c == '#') ? pw.Alignment.centerLeft : pw.Alignment.centerRight;
  }

  final showBalance = d.kind == InvoiceKind.invoice || d.paidCents != 0;
  final dueLabel = d.kind.dueLabel;

  // A rubber-stamp look: PAID in green when settled, CANCELLED in red.
  final cancelled = d.status == 'Cancelled';
  final paid = !cancelled && d.kind.showsPrices && d.totalCents > 0 && (d.kind == InvoiceKind.receipt || (d.kind == InvoiceKind.invoice && d.balanceCents <= 0));
  pw.Widget? stamp;
  if (paid || cancelled) {
    final col = cancelled ? PdfColors.red700 : PdfColor.fromInt(0xFF0F9D58);
    stamp = pw.Opacity(
      opacity: 0.85,
      child: pw.Transform.rotate(
        angle: 0.32,
        child: pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          decoration: pw.BoxDecoration(border: pw.Border.all(color: col, width: 4), borderRadius: pw.BorderRadius.circular(8)),
          child: pw.Column(mainAxisSize: pw.MainAxisSize.min, children: [
            pw.Text(cancelled ? 'CANCELLED' : 'PAID', style: pw.TextStyle(color: col, fontSize: small ? 30 : 40, fontWeight: pw.FontWeight.bold, letterSpacing: 4)),
            if (paid && d.payments.isNotEmpty)
              pw.Text(df.format(d.payments.last.at).toUpperCase(), style: pw.TextStyle(color: col, fontSize: small ? 9 : 11, fontWeight: pw.FontWeight.bold, letterSpacing: 2)),
            if (paid) pw.Text(_clean(cfg.shopName).toUpperCase(), style: pw.TextStyle(color: col, fontSize: small ? 7 : 8, letterSpacing: 1.5)),
          ]),
        ),
      ),
    );
  }

  doc.addPage(pw.MultiPage(
    pageTheme: pw.PageTheme(
      pageFormat: _paper(st.paper),
      margin: pw.EdgeInsets.all(small ? 24 : 36).copyWith(left: side ? (small ? 38 : 54) : null),
      theme: theme,
      buildBackground: side ? (_) => pw.FullPage(ignoreMargins: true, child: pw.Align(alignment: pw.Alignment.centerLeft, child: pw.Container(width: small ? 14 : 20, color: brand))) : null,
      buildForeground: stamp == null ? null : (c) => c.pageNumber == 1 ? pw.Align(alignment: const pw.Alignment(0.55, -0.05), child: stamp) : pw.SizedBox(),
    ),
    footer: (c) => pw.Column(children: [
      if (st.footer.isNotEmpty && c.pageNumber == c.pagesCount)
        pw.Padding(padding: const pw.EdgeInsets.only(bottom: 6), child: pw.Text(_clean(st.footer), style: pw.TextStyle(fontSize: fs, color: brand))),
      pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
        pw.Text('${_clean(cfg.shopName)}  ·  ${d.title} ${d.number}', style: pw.TextStyle(fontSize: fs - 1.5, color: grey)),
        pw.Text('Page ${c.pageNumber} of ${c.pagesCount}', style: pw.TextStyle(fontSize: fs - 1.5, color: grey)),
      ]),
    ]),
    build: (c) => [
      header,
      pw.SizedBox(height: 16),
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Expanded(
          child: pw.Container(
            padding: side ? const pw.EdgeInsets.all(10) : null,
            margin: side ? const pw.EdgeInsets.only(right: 20) : null,
            decoration: side ? pw.BoxDecoration(color: tint(0.07), borderRadius: pw.BorderRadius.circular(4)) : null,
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            label(d.kind.partyLabel, color: modern ? teal : (side || elegant ? brand : null)),
            pw.SizedBox(height: 3),
            pw.Text(_clean(d.customerName), style: pw.TextStyle(fontSize: fs + 3, fontWeight: pw.FontWeight.bold)),
            for (final s in [d.customerAddress, d.customerPhone, d.customerEmail].map(_clean).where((s) => s.isNotEmpty)) pw.Text(s, style: pw.TextStyle(fontSize: fs)),
          ])),
        ),
        pw.SizedBox(
          width: small ? 160 : 200,
          child: pw.Column(children: [
            kv('Date', df.format(d.date)),
            if (d.dueDate != null && dueLabel != null) kv(dueLabel, df.format(d.dueDate!)),
            for (final e in d.details.entries) kv(e.key, _clean(detailText(e.key, e.value))),
            if (prices) kv(showBalance && d.balanceCents != d.totalCents ? 'Balance due' : 'Amount', '${cfg.currency} ${m(showBalance ? d.balanceCents : d.totalCents)}', bold: true, color: PdfColors.black),
          ]),
        ),
      ]),
      pw.SizedBox(height: 16),
      pw.TableHelper.fromTextArray(
        headers: cols,
        data: rows,
        headerStyle: pw.TextStyle(fontSize: fs, fontWeight: pw.FontWeight.bold, color: simple ? PdfColors.black : (side || elegant ? brand : PdfColors.white)),
        headerDecoration: side
            ? pw.BoxDecoration(color: tint(0.14))
            : elegant
            ? pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(width: 0.6, color: brand)))
            : simple
            ? const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(width: 1)))
            : pw.BoxDecoration(color: modern ? teal : brand),
        headerAlignments: aligns,
        cellStyle: pw.TextStyle(fontSize: fs),
        cellHeight: small ? 20 : 26,
        columnWidths: widths,
        cellAlignments: aligns,
        oddRowDecoration: simple || side || elegant ? null : const pw.BoxDecoration(color: PdfColors.grey100),
        border: simple || side || elegant ? const pw.TableBorder(horizontalInside: pw.BorderSide(color: PdfColors.grey300, width: 0.5)) : null,
      ),
      pw.SizedBox(height: 12),
      if (prices)
        pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Expanded(
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              if (d.payments.isNotEmpty) ...[
                label('Payments received'),
                pw.SizedBox(height: 3),
                for (final p in d.payments) pw.Text('${df.format(p.at)}   ${p.label}   ${m(p.cents)}', style: pw.TextStyle(fontSize: fs)),
              ],
            ]),
          ),
          pw.SizedBox(
            width: small ? 180 : 220,
            child: pw.Column(children: [
              kv('Subtotal', m(d.subtotalCents)),
              if (d.discountCents != 0) kv('Discount', '-${m(d.discountCents)}'),
              if (d.taxCents != 0) kv(d.taxLabel.isNotEmpty ? d.taxLabel : 'VAT ${d.taxPct % 1 == 0 ? d.taxPct.toInt() : d.taxPct}%', m(d.taxCents)),
              pw.Divider(color: PdfColors.grey400, height: 8),
              kv('Total', '${cfg.currency} ${m(d.totalCents)}', bold: true, color: PdfColors.black, size: fs + 3),
              if (d.paidCents != 0) kv('Paid', '-${m(d.paidCents)}'),
              if (showBalance)
                pw.Container(
                  margin: const pw.EdgeInsets.only(top: 4),
                  padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  color: side ? brand : simple || elegant ? null : (d.balanceCents > 0 ? PdfColors.amber50 : PdfColor.fromInt(0xFFE6F7F5)),
                  child: kv('Balance due', '${cfg.currency} ${m(d.balanceCents)}', bold: true, color: side ? onBrand : PdfColors.black, size: fs + 3),
                ),
              if (d.oldBillsCents > 0) pw.Padding(padding: const pw.EdgeInsets.only(top: 4), child: kv('Last bill, to pay now', '${cfg.currency} ${m(d.oldBillsCents)}', bold: true, color: PdfColors.black)),
            ]),
          ),
        ]),
      pw.SizedBox(height: 20),
      if (d.notes.isNotEmpty) ...[
        label('Notes'),
        pw.Text(_clean(d.notes), style: pw.TextStyle(fontSize: fs)),
        pw.SizedBox(height: 10),
      ],
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Expanded(
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            if (st.showBank && cfg.bankDetails.isNotEmpty && (d.kind == InvoiceKind.invoice || d.kind == InvoiceKind.proforma)) ...[
              label('Payment details'),
              pw.Text(_clean(cfg.bankDetails), style: pw.TextStyle(fontSize: fs)),
              pw.SizedBox(height: 10),
            ],
            if (st.showTerms && cfg.invoiceTerms.isNotEmpty && d.kind != InvoiceKind.receipt && d.kind != InvoiceKind.delivery) ...[
              label('Terms'),
              pw.Text(_clean(_termsFor(cfg, d)), style: pw.TextStyle(fontSize: fs)),
            ],
          ]),
        ),
        if (st.showQr && prices && d.balanceCents > 0)
          pw.Column(children: [
            pw.BarcodeWidget(
              barcode: pw.Barcode.qrCode(),
              data: '${cfg.shopName}\n${d.title} ${d.number}\n${cfg.currency} ${m(d.balanceCents)}\n${cfg.bankDetails}',
              width: 70,
              height: 70,
            ),
            pw.SizedBox(height: 2),
            pw.Text('Scan for payment details', style: pw.TextStyle(fontSize: fs - 2, color: grey)),
          ]),
      ]),
      if (st.showSignature) ...[
        pw.SizedBox(height: 40),
        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          if (d.kind == InvoiceKind.delivery)
            pw.Column(children: [
              pw.Container(width: 150, height: 0.6, color: PdfColors.grey600),
              pw.SizedBox(height: 3),
              pw.Text('Received by (name and signature)', style: pw.TextStyle(fontSize: fs - 1, color: grey)),
            ])
          else
            pw.SizedBox(),
          pw.Column(children: [
            pw.Container(width: 150, height: 0.6, color: PdfColors.grey600),
            pw.SizedBox(height: 3),
            pw.Text('Authorised signature', style: pw.TextStyle(fontSize: fs - 1, color: grey)),
          ]),
        ]),
      ],
    ],
  ));
  return doc.save();
}
