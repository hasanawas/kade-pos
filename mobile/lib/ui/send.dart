import 'ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/currencies.dart';
import '../data/file_names.dart';
import '../data/models.dart';
import '../data/repo.dart';
import '../state/app_state.dart';
import 'bills_screen.dart';
import 'bill_slip.dart';
import 'common.dart';
import 'design_screen.dart';
import 'dashboard.dart';
import 'invoices_screen.dart';
import 'receipt.dart';

/// Opens WhatsApp with [text] ready to send to [phone] (local numbers work as typed).
Future<void> whatsappTo(BuildContext context, String phone, String text) async {
  final url = Uri.parse('https://wa.me/${waNumber(phone, context.read<AppState>().config!.country)}?text=${Uri.encodeComponent(text)}');
  if (!await launchUrl(url, mode: LaunchMode.externalApplication) && context.mounted) toast(context, 'WhatsApp is not installed', error: true);
}

/// Asks for a phone number, filled in with [initial]. Returns null if cancelled.
Future<String?> askPhone(BuildContext context, {String initial = '', String title = "Customer's WhatsApp number"}) async {
  final v = await askText(context, title, label: context.read<AppState>().config!.country == 'lk' ? 'Phone, e.g. 077 123 4567' : 'Phone', initial: initial, keyboard: TextInputType.phone);
  if (v == null || v.replaceAll(RegExp(r'[^0-9]'), '').length < 7) return null;
  return v;
}

/// "Send bill" on the first page: make a new one, or pick one of the latest to send again.
Future<void> chooseBillToSend(BuildContext context, AppState app) async {
  final recent = await app.repo.recentBills(limit: 8);
  if (!context.mounted) return;
  final pick = await showModalBottomSheet<Object>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) => SafeArea(
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Send a bill', textAlign: TextAlign.center, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          if (app.features.invoices) ...[
            ListTile(leading: const IconBox(Icons.add, strong: true), title: const Text('Make a new invoice', style: TextStyle(fontWeight: FontWeight.w700)), subtitle: const Text('Then send it by WhatsApp, email, PDF or print'), onTap: () => Navigator.pop(c, 'new')),
            ListTile(leading: const IconBox(Icons.note_add), title: const Text('Other bill types', style: TextStyle(fontWeight: FontWeight.w700)), subtitle: const Text('Quotation, receipt, delivery note and more'), onTap: () => Navigator.pop(c, 'types')),
          ],
          if (recent.isNotEmpty) const Padding(padding: EdgeInsets.fromLTRB(16, 12, 16, 4), child: Text('Or send one of these', style: TextStyle(fontWeight: FontWeight.w700))),
          for (final b in recent)
            LineRow(title: b.party, sub: '${b.number} · ${friendlyDay(b.at)}', value: app.money(b.totalCents), status: b.status, statusColor: billStatusColor(b.status), onTap: () => Navigator.pop(c, b)),
          if (recent.isEmpty && !app.features.invoices) const Padding(padding: EdgeInsets.all(24), child: Text('No bills yet. Make a sale first.', textAlign: TextAlign.center)),
          const SizedBox(height: 8),
        ]),
      ),
    ),
  );
  if (pick == null || !context.mounted) return;
  switch (pick) {
    case 'new':
      await Navigator.push(context, MaterialPageRoute(builder: (_) => const InvoiceEditor(kind: InvoiceKind.invoice)));
    case 'types':
      await startNewDoc(context, app);
    case RecentBill b when b.till:
      final r = await loadReceipt(app, b.id);
      if (context.mounted) await sendBill(context, app, r);
    case RecentBill b:
      final inv = (await app.repo.invoice(b.id))!;
      final doc = await loadInvoiceDoc(app, inv);
      if (context.mounted) await printOrSharePdf(context, app, doc, invoice: inv);
  }
}

/// Sends a till bill to the customer: WhatsApp, PDF invoice, plain text or the printer.
Future<void> sendBill(BuildContext context, AppState app, ReceiptData r) async {
  final text = receiptText(r);
  final choice = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (c) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('Send bill ${r.sale.billNo}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
        ListTile(
          leading: const Icon(Icons.chat, color: Color(0xFF25D366)),
          title: const Text('WhatsApp the customer'),
          subtitle: Text(r.customerPhone.isEmpty ? 'Type their number, the bill goes as a message' : 'To ${r.customerName ?? ''} ${r.customerPhone}'),
          onTap: () => Navigator.pop(c, 'whatsapp'),
        ),
        ListTile(
          leading: Icon(Icons.image, color: inkBlue),
          title: const Text('Send as a picture'),
          subtitle: const Text('The bill in your design, on WhatsApp or any app'),
          onTap: () => Navigator.pop(c, 'picture'),
        ),
        ListTile(
          leading: Icon(Icons.picture_as_pdf, color: inkRed),
          title: const Text('Send as a PDF invoice'),
          subtitle: const Text('With your logo, on WhatsApp, email or print'),
          onTap: () => Navigator.pop(c, 'pdf'),
        ),
        ListTile(leading: const Icon(Icons.share), title: const Text('Share as text'), subtitle: const Text('SMS, Viber, email and other apps'), onTap: () => Navigator.pop(c, 'text')),
        ListTile(leading: const Icon(Icons.print), title: const Text('Print the slip'), subtitle: const Text('Phone print service or your printer app'), onTap: () => Navigator.pop(c, 'print')),
        const SizedBox(height: 8),
      ]),
    ),
  );
  if (choice == null || !context.mounted) return;
  switch (choice) {
    case 'whatsapp':
      final phone = r.customerPhone.isNotEmpty ? r.customerPhone : await askPhone(context);
      if (phone == null || !context.mounted) return;
      // Triple backticks keep the columns lined up in WhatsApp.
      await whatsappTo(context, phone, 'Thank you for shopping at ${r.cfg.shopName}!\n```\n$text\n```');
    case 'picture':
      final png = await slipPicture(context, billSlip(app, r));
      final name = '${billFileName(r)}.png';
      await SharePlus.instance.share(ShareParams(files: [XFile.fromData(png, name: name, mimeType: 'image/png')], fileNameOverrides: [name]));
    case 'pdf':
      await printOrSharePdf(context, app, billAsDoc(r));
    case 'text':
      await SharePlus.instance.share(ShareParams(text: text, subject: 'Bill ${r.sale.billNo} from ${r.cfg.shopName}'));
    case 'print' when r.cfg.billDesign != 'plain':
      final bytes = await slipPdf(await slipPicture(context, billSlip(app, r)));
      await Printing.layoutPdf(name: billFileName(r), onLayout: (_) async => bytes);
    case 'print':
      await shareOrPrint(context, billFileName(r), text, printOnly: true);
  }
}

/// The file name of a counter bill, without the ending.
String billFileName(ReceiptData r) => businessFileName(r.cfg.shopName, 'Bill', number: r.sale.billNo, date: r.sale.createdAt);

/// A polite reminder of what a customer or shop owes, with the unpaid invoices and bank details.
String reminderText(AppState app, Customer c, {required int creditCents, required List<Invoice> unpaid}) {
  final cfg = app.config!;
  final total = creditCents + unpaid.fold<int>(0, (s, i) => s + i.balanceCents);
  final b = StringBuffer('Hello ${c.name},\n\nA friendly reminder from ${cfg.shopName}: your balance is ${app.money(total)}.');
  if (unpaid.isNotEmpty) {
    b.write('\n');
    for (final i in unpaid) {
      b.write('\n• ${i.number} (${DateFormat('d MMM').format(i.issueDate)}): ${app.money(i.balanceCents)}');
      if (i.dueDate != null && i.dueDate!.isBefore(DateTime.now())) b.write(', was due ${DateFormat('d MMM').format(i.dueDate!)}');
    }
  }
  if (creditCents > 0) b.write('\n• Credit book: ${app.money(creditCents)}');
  if (cfg.bankDetails.isNotEmpty) b.write('\n\nPayment details:\n${cfg.bankDetails}');
  b.write('\n\nThank you!\n${cfg.shopName}${cfg.phone.isEmpty ? '' : '\n${cfg.phone}'}');
  return b.toString();
}

/// Today's numbers in a short message, to send to yourself, a partner or the owner.
Future<String> daySummaryText(AppState app, {DateTime? day}) async {
  final d = day ?? DateTime.now();
  final from = DateTime(d.year, d.month, d.day), to = DateTime(d.year, d.month, d.day + 1);
  final a = await app.repo.accounts(from, to);
  final top = await app.repo.topProducts(from, to, limit: 3);
  final methods = {...a.moneyIn.keys, ...a.moneyOut.keys}.toList()..sort((x, y) => payMethods.indexOf(x).compareTo(payMethods.indexOf(y)));
  final b = StringBuffer('${app.config!.shopName}: ${DateFormat('EEE d MMM yyyy').format(d)}\n')
    ..write('\nSales: ${app.money(a.income + a.vat)}')
    ..write('\nProfit after expenses: ${app.money(a.netProfit)}')
    ..write('\nMoney in: ${app.money(a.inTotal)} · out: ${app.money(a.outTotal)}');
  for (final m in methods) {
    b.write('\n  ${paymentLabels[m] ?? m}: in ${app.money(a.moneyIn[m] ?? 0)}');
    if ((a.moneyOut[m] ?? 0) > 0) b.write(', out ${app.money(a.moneyOut[m]!)}');
  }
  if (a.expenseTotal > 0) b.write('\nExpenses: ${app.money(a.expenseTotal)}');
  if (top.isNotEmpty) {
    b.write('\n\nBest sellers today:');
    for (final (name, cents) in top) {
      b.write('\n  $name: ${app.money(cents)}');
    }
  }
  b.write('\n\nStill to collect: ${app.money(a.toCollect)}');
  if (a.toPay > 0) b.write('\nWe owe suppliers: ${app.money(a.toPay)}');
  return b.toString();
}

Future<void> shareDaySummary(BuildContext context, AppState app) async {
  final text = await daySummaryText(app);
  await SharePlus.instance.share(ShareParams(text: text, subject: "Today's summary"));
}
