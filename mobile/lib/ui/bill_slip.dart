import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../data/models.dart';
import '../state/app_state.dart' show amount, qtyText;
import 'common.dart' show brandText;
import 'detail_fields.dart' show detailLines;
import 'receipt.dart';

/// The looks a bill can have: id, name and what it is good for.
const billDesigns = [
  ('modern', 'Modern', 'Your colour and logo on top'),
  ('table', 'Table', 'Lines and boxes, like a bill book'),
  ('elegant', 'Elegant', 'Logo in the middle, thin lines'),
  ('big', 'Big letters', 'Large words, easy to read'),
  ('plain', 'Plain', 'Fastest on small printers'),
];

/// A bill as the customer sees it, in the design the owner picked. Always the same width, so the screen,
/// the picture that is sent and the printed slip look the same. The words stay in English.
class BillSlip extends StatelessWidget {
  static const double width = 340;
  final ReceiptData r;
  final String design;
  final Color color;
  final Uint8List? logo;
  final bool copy;
  const BillSlip(this.r, {super.key, required this.design, required this.color, this.logo, this.copy = false});

  @override
  Widget build(BuildContext context) => MediaQuery.withNoTextScaling(
        child: DefaultTextStyle(
          style: Theme.of(context).textTheme.bodyMedium!.copyWith(color: brandText, fontSize: 14, height: 1.35),
          child: Container(
            width: width,
            color: Colors.white,
            child: switch (design) {
              'modern' => _modern(),
              'table' => _table(),
              'elegant' => _elegant(),
              'big' => _big(),
              _ => _plain(),
            },
          ),
        ),
      );

  // ---------------- What every design shows ----------------

  Sale get s => r.sale;
  String get _status => switch (s.status) { 'return' => 'RETURN', 'voided' => 'CANCELLED', _ => copy ? 'COPY' : '' };
  String get _date => DateFormat('d MMM yyyy, h:mm a').format(s.createdAt);
  String get _total => '${r.cfg.currency} ${amount(s.totalCents)}';
  List<String> get _contact => [r.cfg.address, if (r.cfg.phone.isNotEmpty) 'Tel ${r.cfg.phone}', r.cfg.receiptHeader].where((x) => x.isNotEmpty).toList();
  List<String> get _who => [
        if (s.tableName.isNotEmpty) s.tableName,
        if (r.customerName != null) 'Customer: ${r.customerName}',
        if (r.originalBillNo != null) 'For bill ${r.originalBillNo}',
        ...detailLines(s.details),
        if (r.staffName.isNotEmpty) 'Served by ${r.staffName}',
      ];
  String _name(SaleItem i) => r.cfg.features.localNames && i.nameLocal.isNotEmpty ? '${i.name}  ${i.nameLocal}' : i.name;
  List<String> _extra(SaleItem i) => [if (i.discountCents != 0) 'Discount -${amount(i.discountCents)}', if (i.note.isNotEmpty) i.note];

  /// Subtotal and what changed it. Left out when the total says it all.
  List<(String, String)> get _sums => [
        if (s.discountCents != 0 || s.serviceCents != 0) ('Subtotal', amount(s.subtotalCents)),
        if (s.discountCents != 0) ('Discount', '-${amount(s.discountCents)}'),
        if (s.serviceCents != 0) ('Service charge', amount(s.serviceCents)),
      ];
  List<(String, String)> get _paid => [
        for (final p in r.payments) ...[
          (paymentLabels[p.method] ?? p.method, amount(p.method == 'cash' && p.tenderedCents > 0 ? p.tenderedCents : p.amountCents)),
          if (p.reference.isNotEmpty) (p.reference, ''),
          if (p.changeCents > 0) ('Change', amount(p.changeCents)),
        ],
      ];

  Widget _row(String l, String v, {TextStyle? style}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 1.5),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: Text(l, style: style)), const SizedBox(width: 10), Text(v, style: style)]),
      );
  Widget _logo(double size) => ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.memory(logo!, width: size, height: size, fit: BoxFit.contain));
  Widget _tag(Color c) => Container(
        margin: const EdgeInsets.only(top: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        decoration: BoxDecoration(border: Border.all(color: c, width: 1.5), borderRadius: BorderRadius.circular(4)),
        child: Text(_status, style: TextStyle(color: c, fontWeight: FontWeight.w800, letterSpacing: 2, fontSize: 12)),
      );

  static const _soft = TextStyle(color: Color(0xFF55677B), fontSize: 12.5);

  // ---------------- The five designs ----------------

  Widget _modern() {
    final on = color.computeLuminance() > 0.35 ? brandText : Colors.white;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        color: color,
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
        child: Row(children: [
          if (logo != null) ...[Container(padding: const EdgeInsets.all(3), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)), child: _logo(50)), const SizedBox(width: 14)],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r.cfg.shopName, style: TextStyle(color: on, fontSize: 20, fontWeight: FontWeight.w800, height: 1.2)),
              for (final c in _contact) Text(c, style: TextStyle(color: on.withValues(alpha: 0.85), fontSize: 12.5)),
            ]),
          ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _row('Bill ${s.billNo}', '', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          Text([_date, ..._who].join('\n'), style: _soft),
          if (_status.isNotEmpty) Align(alignment: Alignment.centerLeft, child: _tag(const Color(0xFFB42318))),
          const SizedBox(height: 12),
          for (final i in r.items)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 7),
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFFE3E9F0)))),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(_name(i), style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text(['${qtyText(i.qty, i.unit)} × ${amount(i.unitPriceCents)}', ..._extra(i)].join(' · '), style: _soft),
                  ]),
                ),
                const SizedBox(width: 10),
                Text(amount(i.lineTotalCents), style: const TextStyle(fontWeight: FontWeight.w600)),
              ]),
            ),
          const Divider(color: Color(0xFFE3E9F0), height: 9),
          for (final (l, v) in _sums) _row(l, v),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
            child: _row('Total', _total, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.2)),
          ),
          const SizedBox(height: 8),
          for (final (l, v) in _paid) _row(l, v, style: _soft),
          if (r.cfg.receiptFooter.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 14), child: Text(r.cfg.receiptFooter, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700))),
        ]),
      ),
    ]);
  }

  Widget _table() {
    const line = BorderSide(color: Color(0xFF172033), width: 1);
    Widget cell(String t, {bool right = false, bool head = false}) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
          child: Text(t, textAlign: right ? TextAlign.right : TextAlign.left, style: TextStyle(fontSize: 13, height: 1.25, fontWeight: head ? FontWeight.w800 : FontWeight.w500)),
        );
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (logo != null) ...[_logo(48), const SizedBox(width: 10)],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r.cfg.shopName, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.2, color: color)),
              for (final c in _contact) Text(c, style: const TextStyle(fontSize: 12.5)),
            ]),
          ),
          if (_status.isNotEmpty) _tag(brandText),
        ]),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: const BoxDecoration(border: Border(top: line, left: line, right: line)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _row('Bill no. ${s.billNo}', DateFormat('d MMM yyyy').format(s.createdAt), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            for (final w in _who) Text(w, style: const TextStyle(fontSize: 12.5)),
          ]),
        ),
        Table(
          border: TableBorder.all(color: line.color),
          columnWidths: const {0: FlexColumnWidth(), 1: FixedColumnWidth(54), 2: FixedColumnWidth(66), 3: FixedColumnWidth(74)},
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          children: [
            TableRow(decoration: BoxDecoration(color: color.withValues(alpha: 0.12)), children: [cell('Item', head: true), cell('Qty', head: true, right: true), cell('Price', head: true, right: true), cell('Amount', head: true, right: true)]),
            for (final i in r.items)
              TableRow(children: [
                cell([_name(i), ..._extra(i)].join('\n')),
                cell(qtyText(i.qty, i.unit), right: true),
                cell(amount(i.unitPriceCents), right: true),
                cell(amount(i.lineTotalCents), right: true),
              ]),
          ],
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: const BoxDecoration(border: Border(bottom: line, left: line, right: line)),
          child: Column(children: [
            for (final (l, v) in _sums) _row(l, v),
            _row('TOTAL', _total, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, height: 1.3)),
            for (final (l, v) in _paid) _row(l, v, style: const TextStyle(fontSize: 13)),
          ]),
        ),
        if (r.cfg.receiptFooter.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(r.cfg.receiptFooter, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13))),
      ]),
    );
  }

  Widget _elegant() {
    const thin = Divider(color: Color(0xFF9AA8B7), height: 25, thickness: 0.7);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (logo != null) Center(child: Padding(padding: const EdgeInsets.only(bottom: 10), child: _logo(60))),
        Text(r.cfg.shopName.toUpperCase(), textAlign: TextAlign.center, style: TextStyle(color: color, fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: 3, height: 1.3)),
        const SizedBox(height: 4),
        for (final c in _contact) Text(c, textAlign: TextAlign.center, style: _soft),
        thin,
        Text(['Bill ${s.billNo}', _date, ..._who].join('\n'), textAlign: TextAlign.center, style: _soft),
        if (_status.isNotEmpty) Center(child: _tag(color)),
        thin,
        for (final i in r.items)
          Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _row(_name(i), amount(i.lineTotalCents)),
              if (i.qty != 1 || _extra(i).isNotEmpty) Text(['${qtyText(i.qty, i.unit)} at ${amount(i.unitPriceCents)}', ..._extra(i)].join(' · '), style: _soft),
            ]),
          ),
        const Divider(color: Color(0xFF9AA8B7), height: 14, thickness: 0.7),
        for (final (l, v) in _sums) _row(l, v),
        const SizedBox(height: 10),
        const Text('TOTAL', textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, letterSpacing: 3, color: Color(0xFF55677B))),
        Text(_total, textAlign: TextAlign.center, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w300, color: color, height: 1.25)),
        const SizedBox(height: 8),
        for (final (l, v) in _paid) Text(v.isEmpty ? l : '$l  $v', textAlign: TextAlign.center, style: _soft),
        if (r.cfg.receiptFooter.isNotEmpty) ...[thin, Text(r.cfg.receiptFooter, textAlign: TextAlign.center, style: const TextStyle(fontStyle: FontStyle.italic))],
      ]),
    );
  }

  Widget _big() {
    const bold = TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.25);
    const thick = Divider(color: Colors.black, thickness: 3, height: 22);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (logo != null) Center(child: Padding(padding: const EdgeInsets.only(bottom: 8), child: _logo(64))),
        Text(r.cfg.shopName, textAlign: TextAlign.center, style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w900, height: 1.15)),
        for (final c in _contact) Text(c, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16)),
        thick,
        Text(['Bill ${s.billNo}', _date, ..._who].join('\n'), style: const TextStyle(fontSize: 16)),
        if (_status.isNotEmpty) Text(_status, style: bold),
        thick,
        for (final i in r.items)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(_name(i), style: bold),
              _row('${qtyText(i.qty, i.unit)} × ${amount(i.unitPriceCents)}', amount(i.lineTotalCents), style: const TextStyle(fontSize: 18, height: 1.25)),
              for (final e in _extra(i)) Text(e, style: const TextStyle(fontSize: 15)),
            ]),
          ),
        thick,
        for (final (l, v) in _sums) _row(l, v, style: const TextStyle(fontSize: 17)),
        const Text('TOTAL', style: bold),
        FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: Text(_total, style: const TextStyle(fontSize: 38, fontWeight: FontWeight.w900, height: 1.15))),
        const SizedBox(height: 6),
        for (final (l, v) in _paid) _row(l, v, style: const TextStyle(fontSize: 17)),
        if (r.cfg.receiptFooter.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text(r.cfg.receiptFooter, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
      ]),
    );
  }

  Widget _plain() => Padding(
        padding: const EdgeInsets.all(18),
        child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.topLeft, child: Text(receiptText(r, copy: copy), style: const TextStyle(fontFamily: 'monospace', fontSize: 15, height: 1.3))),
      );
}

/// A made-up bill, to show how a design looks with this shop's own name.
ReceiptData sampleBill(ShopConfig cfg) {
  SaleItem item(String name, double qty, String unit, int price) => SaleItem({
        'id': name, 'sale_id': '', 'line_no': 1, 'product_id': '', 'name': name, 'name_local': '', 'qty': qty, 'unit': unit,
        'unit_price_cents': price, 'cost_cents': 0, 'discount_cents': 0, 'line_total_cents': (qty * price).round(), 'note': '', 'returned_qty': 0.0,
      });
  final items = [item('Bread loaf', 2, 'each', 15000), item('White sugar', 1.5, 'kg', 27000), item('Milk powder 400g', 1, 'each', 115000)];
  final sub = items.fold(0, (s, i) => s + i.lineTotalCents);
  return ReceiptData(
    cfg,
    Sale({
      'id': '', 'bill_no': '${cfg.billPrefix}-000125', 'created_at': DateTime(2026, 1, 15, 10, 30).toUtc().toIso8601String(), 'staff_id': '', 'shift_id': null, 'customer_id': null, 'table_name': '',
      'order_type': '', 'subtotal_cents': sub, 'discount_cents': 5500, 'service_cents': 0, 'total_cents': sub - 5500, 'status': 'completed', 'original_sale_id': null,
      'void_reason': null, 'approved_by': null, 'note': '',
    }),
    items,
    [Payment({'id': '', 'sale_id': '', 'method': 'cash', 'amount_cents': sub - 5500, 'tendered_cents': 200000, 'change_cents': 200000 - sub + 5500, 'reference': '', 'created_at': ''})],
    '', null, null,
  );
}

/// Draws [slip] out of sight and returns it as a PNG, sharp enough to print.
Future<Uint8List> slipPicture(BuildContext context, BillSlip slip) async {
  final overlay = Overlay.of(context, rootOverlay: true);
  if (slip.logo != null) await precacheImage(MemoryImage(slip.logo!), context);
  final key = GlobalKey();
  final entry = OverlayEntry(
    builder: (_) => Positioned(left: -2 * BillSlip.width, top: 0, width: BillSlip.width, child: RepaintBoundary(key: key, child: Material(color: Colors.white, child: slip))),
  );
  overlay.insert(entry);
  try {
    await WidgetsBinding.instance.endOfFrame;
    final box = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await box.toImage(pixelRatio: 3);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    img.dispose();
    return data!.buffer.asUint8List();
  } finally {
    entry.remove();
  }
}

/// The picture of a bill as a slip for the phone's print service.
Future<Uint8List> slipPdf(Uint8List png, {double widthMm = 58}) async {
  final doc = pw.Document();
  final img = pw.MemoryImage(png);
  final w = widthMm * PdfPageFormat.mm;
  doc.addPage(pw.Page(
    pageFormat: PdfPageFormat(w, w * img.height! / img.width!),
    build: (_) => pw.FullPage(ignoreMargins: true, child: pw.Image(img, fit: pw.BoxFit.fill)),
  ));
  return doc.save();
}
