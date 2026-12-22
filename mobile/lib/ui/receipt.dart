import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/models.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'send.dart';

class ReceiptData {
  final ShopConfig cfg;
  final Sale sale;
  final List<SaleItem> items;
  final List<Payment> payments;
  final String staffName;
  final String? customerName;
  final String? originalBillNo;
  final String customerPhone;
  ReceiptData(this.cfg, this.sale, this.items, this.payments, this.staffName, this.customerName, this.originalBillNo, {this.customerPhone = ''});
}

Future<ReceiptData> loadReceipt(AppState app, String saleId) async {
  final s = (await app.repo.sale(saleId))!;
  final staff = (await app.repo.staff()).where((x) => x.id == s.staffId).firstOrNull;
  final cust = s.customerId == null ? null : (await app.repo.customers()).where((x) => x.id == s.customerId).firstOrNull;
  final orig = s.originalSaleId == null ? null : await app.repo.sale(s.originalSaleId!);
  return ReceiptData(app.config!, s, await app.repo.saleItems(saleId), await app.repo.salePayments(saleId), staff?.name ?? '', cust?.name, orig?.billNo, customerPhone: cust?.phone ?? '');
}

/// A plain-text receipt, 32 characters wide (fits a 58 mm printer and reads well on WhatsApp).
String receiptText(ReceiptData r, {bool copy = false, int width = 32}) {
  final b = StringBuffer();
  String center(String s) => s.length >= width ? s : '${' ' * ((width - s.length) ~/ 2)}$s';
  String row(String l, String rt) {
    final space = width - l.length - rt.length;
    return space >= 1 ? '$l${' ' * space}$rt' : '$l\n${' ' * (width - rt.length)}$rt';
  }

  final line = '-' * width;
  b.writeln(center(r.cfg.shopName));
  if (r.cfg.address.isNotEmpty) b.writeln(center(r.cfg.address));
  if (r.cfg.phone.isNotEmpty) b.writeln(center('Tel: ${r.cfg.phone}'));
  if (r.cfg.receiptHeader.isNotEmpty) b.writeln(center(r.cfg.receiptHeader));
  b.writeln(line);
  if (r.sale.status == 'return') b.writeln(center('*** RETURN ***'));
  if (r.sale.status == 'voided') b.writeln(center('*** VOIDED ***'));
  if (copy) b.writeln(center('*** COPY ***'));
  b.writeln(row('Bill ${r.sale.billNo}', DateFormat('dd/MM/yy HH:mm').format(r.sale.createdAt)));
  if (r.sale.tableName.isNotEmpty) b.writeln(r.sale.tableName);
  b.writeln('Cashier: ${r.staffName}');
  if (r.customerName != null) b.writeln('Customer: ${r.customerName}');
  if (r.originalBillNo != null) b.writeln('For bill ${r.originalBillNo}');
  b.writeln(line);
  for (final it in r.items) {
    b.writeln(it.name);
    if (r.cfg.features.localNames && it.nameLocal.isNotEmpty) b.writeln(it.nameLocal);
    b.writeln(row('  ${qtyText(it.qty, it.unit)} x ${amount(it.unitPriceCents)}', amount(it.lineTotalCents)));
    if (it.discountCents != 0) b.writeln(row('  Discount', '-${amount(it.discountCents)}'));
    if (it.note.isNotEmpty) b.writeln('  (${it.note})');
  }
  b.writeln(line);
  b.writeln(row('Subtotal', amount(r.sale.subtotalCents)));
  if (r.sale.discountCents != 0) b.writeln(row('Discount', '-${amount(r.sale.discountCents)}'));
  if (r.sale.serviceCents != 0) b.writeln(row('Service charge', amount(r.sale.serviceCents)));
  b.writeln(row('TOTAL (${r.cfg.currency})', amount(r.sale.totalCents)));
  b.writeln(line);
  for (final p in r.payments) {
    b.writeln(row(paymentLabels[p.method] ?? p.method, amount(p.method == 'cash' ? p.tenderedCents : p.amountCents)));
    if (p.reference.isNotEmpty) b.writeln('  ${p.reference}');
    if (p.changeCents > 0) b.writeln(row('Change', amount(p.changeCents)));
  }
  b.writeln(line);
  if (r.cfg.receiptFooter.isNotEmpty) b.writeln(center(r.cfg.receiptFooter));
  return b.toString();
}

/// A receipt-width PDF for the phone's print service (works with most Bluetooth thermal printer apps).
Future<Uint8List> receiptPdf(String text, {double widthMm = 58}) async {
  final doc = pw.Document();
  final font = pw.Font.courier();
  doc.addPage(pw.Page(
    pageFormat: PdfPageFormat(widthMm * PdfPageFormat.mm, double.infinity, marginAll: 3 * PdfPageFormat.mm),
    build: (_) => pw.Text(text.replaceAll(RegExp(r'[^\x00-\x7F]'), ''), style: pw.TextStyle(font: font, fontSize: 7.4)),
  ));
  return doc.save();
}

Future<void> shareOrPrint(BuildContext context, String title, String text, {bool printOnly = false}) async {
  final choice = printOnly ? 'print' : await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (c) => Column(mainAxisSize: MainAxisSize.min, children: [
      ListTile(leading: const Icon(Icons.print), title: const Text('Print'), subtitle: const Text('Uses the phone\'s print service or your printer app'), onTap: () => Navigator.pop(c, 'print')),
      ListTile(leading: const Icon(Icons.share), title: const Text('Share as text'), subtitle: const Text('WhatsApp, SMS, email'), onTap: () => Navigator.pop(c, 'share')),
      const SizedBox(height: 12),
    ]),
  );
  if (choice == 'print') {
    final bytes = await receiptPdf(text);
    await Printing.layoutPdf(name: title, onLayout: (_) async => bytes);
  } else if (choice == 'share') {
    await SharePlus.instance.share(ShareParams(text: text, subject: title));
  }
}

Future<void> shareKitchenTicket(BuildContext context, AppState app, String label, List<(CartLine, double)> lines) async {
  final b = StringBuffer()
    ..writeln('KITCHEN ORDER')
    ..writeln(label)
    ..writeln(DateFormat('HH:mm').format(DateTime.now()))
    ..writeln('-' * 32);
  for (final (l, q) in lines) {
    b.writeln('${qtyText(q, l.unit)}  x  ${l.name}');
    if (l.note.isNotEmpty) b.writeln('    ** ${l.note}');
  }
  await shareOrPrint(context, 'Kitchen $label', b.toString());
}

class ReceiptScreen extends StatelessWidget {
  final String saleId;
  final bool justPaid;
  const ReceiptScreen({super.key, required this.saleId, this.justPaid = false});

  @override
  Widget build(BuildContext context) {
    final app = context.read<AppState>();
    return FutureBuilder<ReceiptData>(
      future: loadReceipt(app, saleId),
      builder: (context, snap) {
        if (!snap.hasData) return const Scaffold(body: Center(child: CircularProgressIndicator()));
        final r = snap.data!;
        final text = receiptText(r, copy: !justPaid);
        final change = r.payments.fold(0, (s, p) => s + p.changeCents);
        return Scaffold(
          appBar: AppBar(title: Text('Bill ${r.sale.billNo}')),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            if (justPaid)
              Card(
                color: brandPrimary,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(children: [
                    const Icon(Icons.check_circle, color: Colors.white, size: 40),
                    Text(change > 0 ? 'Give change ${app.money(change)}' : 'Paid', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
                  ]),
                ),
              ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: SelectableText(text, style: const TextStyle(fontFamily: 'monospace', fontSize: 13, height: 1.3)),
              ),
            ),
          ]),
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                Expanded(child: OutlinedButton.icon(onPressed: () => sendBill(context, app, r), icon: const Icon(Icons.send), label: const Text('Send bill'))),
                if (justPaid) ...[
                  const SizedBox(width: 12),
                  Expanded(child: FilledButton(onPressed: () => Navigator.pop(context), child: const Text('New sale'))),
                ],
              ]),
            ),
          ),
        );
      },
    );
  }
}
