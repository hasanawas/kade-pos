import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/currencies.dart';
import '../data/models.dart';
import '../data/repo.dart';
import '../state/app_state.dart';
import 'item_picker.dart';
import 'scan_actions.dart';
import 'scan_screen.dart';
import 'common.dart';
import 'invoice_pdf.dart';
import 'payment_picker.dart';

final _df = DateFormat('d MMM yyyy');

Color statusColor(String s) => switch (s) {
      'Paid' || 'Accepted' || 'Delivered' || 'Issued' || 'Invoiced' => Colors.green.shade700,
      'Ordered' || 'Open' || 'To deliver' => brandAccent,
      'Part paid' => Colors.blue.shade700,
      'Overdue' => Colors.red.shade700,
      'Cancelled' => Colors.grey,
      _ => Colors.orange.shade800,
    };

class StatusChip extends StatelessWidget {
  final String status;
  const StatusChip(this.status, {super.key});
  @override
  Widget build(BuildContext context) {
    final c = statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(20)),
      child: Text(status, style: TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }
}

/// All documents: invoices, quotations, receipts and the rest, with search and what is still owed.
class InvoicesScreen extends StatefulWidget {
  final InvoiceKind? initialKind;

  /// Shows only [initialKind], with its own title and New button (the supplier portal's Orders tab).
  final bool kindLocked;
  const InvoicesScreen({super.key, this.initialKind, this.kindLocked = false});
  @override
  State<InvoicesScreen> createState() => _InvoicesScreenState();
}

class _InvoicesScreenState extends State<InvoicesScreen> {
  late InvoiceKind? kind = widget.initialKind ?? InvoiceKind.invoice;
  String q = '';
  String status = 'all';
  DateTimeRange? range;
  String rangeLabel = 'Any date';

  List<(String, String)> get statusOptions => switch (kind) {
        InvoiceKind.invoice => [('all', 'Any status'), ('owing', 'Not paid yet'), ('Overdue', 'Overdue'), ('Part paid', 'Part paid'), ('Paid', 'Paid'), ('Cancelled', 'Cancelled')],
        InvoiceKind.salesOrder => [('all', 'Any status'), ('To deliver', 'To deliver'), ('Invoiced', 'Invoiced'), ('Cancelled', 'Cancelled')],
        InvoiceKind.quotation || InvoiceKind.proforma => [('all', 'Any status'), ('Open', 'Open'), ('Accepted', 'Accepted'), ('Cancelled', 'Cancelled')],
        _ => [('all', 'Any status'), ('Cancelled', 'Cancelled')],
      };

  bool keep(Invoice i) {
    if (range != null && (i.issueDate.isBefore(range!.start) || i.issueDate.isAfter(range!.end))) return false;
    return switch (status) {
      'all' => true,
      'owing' => !i.cancelled && i.balanceCents > 0,
      _ => i.status == status,
    };
  }

  Future<void> pickPeriod() async {
    final n = DateTime.now();
    final today = DateTime(n.year, n.month, n.day);
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final o in ['Any date', 'This month', 'Last month', 'Last 3 months', 'This year', 'Pick dates…'])
            ListTile(title: Text(o), trailing: rangeLabel == o ? const Icon(Icons.check, color: brandSecondary) : null, onTap: () => Navigator.pop(c, o)),
        ]),
      ),
    );
    if (choice == null || !mounted) return;
    DateTimeRange? r;
    switch (choice) {
      case 'This month':
        r = DateTimeRange(start: DateTime(n.year, n.month), end: today);
      case 'Last month':
        r = DateTimeRange(start: DateTime(n.year, n.month - 1), end: DateTime(n.year, n.month, 0));
      case 'Last 3 months':
        r = DateTimeRange(start: DateTime(n.year, n.month - 2), end: today);
      case 'This year':
        r = DateTimeRange(start: DateTime(n.year), end: today);
      case 'Pick dates…':
        r = await showDateRangePicker(context: context, firstDate: DateTime(2020), lastDate: DateTime(2100), initialDateRange: range);
        if (r == null) return;
    }
    setState(() {
      range = r;
      rangeLabel = choice == 'Pick dates…' ? '${DateFormat('d MMM').format(r!.start)} – ${DateFormat('d MMM').format(r.end)}' : choice;
    });
  }

  Future<void> newDoc(AppState app) => startNewDoc(context, app);

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final kinds = app.config!.docKinds;
    if (kind != null && !kinds.contains(kind)) kind = InvoiceKind.invoice;
    final locked = widget.kindLocked && kind != null;
    return Scaffold(
      appBar: AppBar(title: Text(locked ? (kind == InvoiceKind.salesOrder ? 'Orders from shops' : kind!.plural) : 'Invoices and documents')),
      floatingActionButton: locked
          ? FloatingActionButton.extended(
              heroTag: 'new-${kind!.name}',
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => InvoiceEditor(kind: kind!))),
              icon: const Icon(Icons.add),
              label: Text('New ${kind!.label.toLowerCase()}'))
          : FloatingActionButton.extended(onPressed: () => newDoc(app), icon: const Icon(Icons.add), label: const Text('New')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: TextField(
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Number, customer or phone'),
            onChanged: (v) => setState(() => q = v),
          ),
        ),
        if (!locked) SizedBox(
          height: 48,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6), children: [
            for (final k in [null, ...kinds])
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(label: Text(k == null ? 'All' : k.plural), selected: kind == k, onSelected: (_) => setState(() {
                  kind = k;
                  status = 'all';
                })),
              ),
          ]),
        ),
        SizedBox(
          height: 44,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2), children: [
            ActionChip(
              avatar: Icon(Icons.date_range, size: 18, color: range == null ? null : brandSecondary),
              label: Text(rangeLabel),
              onPressed: pickPeriod,
            ),
            const SizedBox(width: 6),
            for (final o in statusOptions.skip(1))
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: FilterChip(label: Text(o.$2), selected: status == o.$1, onSelected: (v) => setState(() => status = v ? o.$1 : 'all')),
              ),
          ]),
        ),
        Expanded(
          child: FutureBuilder(
            key: ValueKey('${app.rev}-$kind-$q'),
            future: app.repo.invoices(kind: kind, query: q),
            builder: (_, snap) {
              if (!snap.hasData) return const Center(child: CircularProgressIndicator());
              final list = snap.data!.where(keep).toList();
              final shownTotal = list.where((i) => !i.cancelled && i.kind.showsPrices).fold<int>(0, (s, i) => s + i.totalCents);
              final owed = list.where((i) => !i.cancelled && i.kind == InvoiceKind.invoice).fold<int>(0, (s, i) => s + i.balanceCents);
              final overdue = list.where((i) => i.status == 'Overdue').fold<int>(0, (s, i) => s + i.balanceCents);
              return ListView(padding: const EdgeInsets.only(bottom: 88), children: [
                if (kind == InvoiceKind.invoice && list.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Row(children: [
                      Expanded(child: Kpi('Still to collect', app.money(owed))),
                      Expanded(child: Kpi('Overdue', app.money(overdue), color: overdue > 0 ? Colors.red.shade50 : null)),
                    ]),
                  ),
                if (list.isNotEmpty && (status != 'all' || range != null))
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                    child: Text('${list.length} shown · total ${app.money(shownTotal)}', style: const TextStyle(color: Colors.black54)),
                  ),
                if (list.isEmpty) EmptyState(docIcon(kind ?? InvoiceKind.invoice), 'Nothing here yet.\nTap "New" to make an invoice, quotation, receipt or other document.'),
                for (final i in list)
                  ListTile(
                    leading: CircleAvatar(backgroundColor: brandSecondary.withValues(alpha: 0.15), child: Icon(docIcon(i.kind), color: brandPrimary, size: 20)),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => InvoiceDetail(id: i.id))),
                    title: Row(children: [
                      Expanded(child: Text(i.customerName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600))),
                      if (i.kind.showsPrices)
                        Text(app.money(i.totalCents), style: TextStyle(fontWeight: FontWeight.w600, decoration: i.cancelled ? TextDecoration.lineThrough : null)),
                    ]),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(children: [
                        Expanded(child: Text('${i.number} · ${_df.format(i.issueDate)}', overflow: TextOverflow.ellipsis)),
                        StatusChip(i.status),
                      ]),
                    ),
                  ),
              ]);
            },
          ),
        ),
      ]),
    );
  }
}

IconData docIcon(InvoiceKind k) => switch (k) {
      InvoiceKind.invoice => Icons.description,
      InvoiceKind.quotation => Icons.request_quote,
      InvoiceKind.receipt => Icons.receipt,
      InvoiceKind.proforma => Icons.pending_actions,
      InvoiceKind.delivery => Icons.local_shipping,
      InvoiceKind.salesOrder => Icons.assignment,
      InvoiceKind.creditNote => Icons.assignment_return,
      InvoiceKind.purchaseOrder => Icons.shopping_cart_checkout,
    };

/// Builds the printable document for an invoice or quotation.
Future<InvoiceDoc> loadInvoiceDoc(AppState app, Invoice i) async {
  final lines = await app.repo.invoiceLines(i.id);
  final pays = await app.repo.invoicePayments(i.id);
  return InvoiceDoc(
    kind: i.kind, number: i.number, date: i.issueDate, dueDate: i.dueDate, customerName: i.customerName,
    customerPhone: i.customerPhone, customerEmail: i.customerEmail, customerAddress: i.customerAddress, lines: lines,
    subtotalCents: i.subtotalCents, discountCents: i.discountCents, taxCents: i.taxCents, taxPct: i.taxPct,
    totalCents: i.totalCents, paidCents: i.paidCents, notes: i.notes,
    status: i.cancelled ? 'Cancelled' : (i.status == 'Part paid' || i.status == 'Overdue' ? i.status : ''),
    photos: {
      for (final e in (await app.repo.productPhotos()).entries)
        if (lines.any((l) => l.productId == e.key)) e.key: e.value,
    },
    payments: [
      for (final p in pays)
        (label: '${paymentLabels[p['method']] ?? p['method']}${(p['note'] as String).isEmpty ? '' : ' (${p['note']})'}', cents: p['amount_cents'] as int, at: DateTime.parse(p['created_at'] as String).toLocal()),
    ],
  );
}

String docMessage(AppState app, InvoiceDoc d) {
  final c = app.config!;
  final b = StringBuffer('Hello ${d.customerName},\n\n');
  b.write('${d.title} ${d.number} from ${c.shopName}');
  if (d.kind.showsPrices) b.write(': ${app.money(d.totalCents)}');
  b.write('.');
  if (d.kind == InvoiceKind.invoice && d.balanceCents > 0) {
    b.write('\nBalance due: ${app.money(d.balanceCents)}');
    if (d.dueDate != null) b.write(' by ${_df.format(d.dueDate!)}');
    b.write('.');
    if (c.bankDetails.isNotEmpty) b.write('\n\nPayment details:\n${c.bankDetails}');
  }
  if (d.kind == InvoiceKind.receipt) b.write('\nPaid in full. Thank you!');
  b.write('\n\n${c.shopName}${c.phone.isEmpty ? '' : '\n${c.phone}'}');
  return b.toString();
}

/// Share by WhatsApp, email or any app, print, or preview.
Future<void> printOrSharePdf(BuildContext context, AppState app, InvoiceDoc d, {Invoice? invoice}) async {
  final linkable = invoice != null && (invoice.kind == InvoiceKind.invoice || invoice.kind == InvoiceKind.receipt) && !invoice.cancelled;
  final hasPhone = waNumber(d.customerPhone, app.config!.country).length >= 9;
  final hasEmail = d.customerEmail.contains('@');
  final choice = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) => SafeArea(
      child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('${d.title} ${d.number}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        ListTile(leading: const Icon(Icons.share, color: brandSecondary), title: const Text('Send PDF'), subtitle: const Text('WhatsApp, Gmail, Viber, Google Drive or any app'), onTap: () => Navigator.pop(c, 'share')),
        if (linkable)
          ListTile(
            leading: const Icon(Icons.sync_alt, color: brandPrimary),
            title: const Text('Send to a shop that uses Mudalali'),
            subtitle: const Text('PDF plus a Mudalali file: the shop taps it once to add the stock and what they owe you'),
            onTap: () => Navigator.pop(c, 'kade'),
          ),
        ListTile(
          leading: const Icon(Icons.chat, color: Color(0xFF25D366)),
          title: const Text('WhatsApp message'),
          subtitle: Text(hasPhone ? 'Opens a chat with ${d.customerPhone} with the amount and details' : 'Add the customer\'s phone number to use this'),
          enabled: hasPhone,
          onTap: () => Navigator.pop(c, 'whatsapp'),
        ),
        ListTile(
          leading: const Icon(Icons.email, color: brandAccent),
          title: const Text('Email'),
          subtitle: Text(hasEmail ? 'PDF attached; send it to ${d.customerEmail}' : 'Opens Gmail or your email app with the PDF attached'),
          onTap: () => Navigator.pop(c, 'email'),
        ),
        ListTile(leading: const Icon(Icons.print), title: const Text('Print or save as PDF'), subtitle: const Text('Any printer the phone can use'), onTap: () => Navigator.pop(c, 'print')),
        ListTile(leading: const Icon(Icons.visibility), title: const Text('Preview'), onTap: () => Navigator.pop(c, 'preview')),
        const SizedBox(height: 8),
      ])),
    ),
  );
  if (choice == null) return;
  final bytes = await invoicePdf(app.config!, d, logo: await app.repo.logo());
  final name = '${d.title}-${d.number}'.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
  Future<XFile> file() async {
    return XFile.fromData(bytes, name: '$name.pdf', mimeType: 'application/pdf');
  }

  switch (choice) {
    case 'print':
      await Printing.layoutPdf(name: name, onLayout: (_) async => bytes);
    case 'preview':
      if (context.mounted) {
        await Navigator.push(context, MaterialPageRoute(builder: (_) => Scaffold(
              appBar: AppBar(title: Text('${d.title} ${d.number}')),
              body: PdfPreview(build: (_) async => bytes, pdfFileName: '$name.pdf', canChangeOrientation: false, canChangePageFormat: false, canDebug: false),
            )));
      }
    case 'whatsapp':
      final url = Uri.parse('https://wa.me/${waNumber(d.customerPhone, app.config!.country)}?text=${Uri.encodeComponent(docMessage(app, d))}');
      if (!await launchUrl(url, mode: LaunchMode.externalApplication) && context.mounted) toast(context, 'WhatsApp is not installed', error: true);
    case 'email':
      // Share with a subject and body: Gmail and other email apps attach the PDF.
      await SharePlus.instance.share(ShareParams(
        files: [await file()], fileNameOverrides: ['$name.pdf'],
        subject: '${d.title} ${d.number} from ${app.config!.shopName}',
        text: docMessage(app, d),
        title: hasEmail ? 'Send to ${d.customerEmail}' : 'Send by email',
      ));
    case 'kade':
      final json = await app.repo.invoiceShareFile(invoice!);
      await SharePlus.instance.share(ShareParams(
        files: [await file(), XFile.fromData(utf8.encode(json), name: '$name.mudalali.json', mimeType: 'application/json')],
        fileNameOverrides: ['$name.pdf', '$name.mudalali.json'],
        subject: '${d.title} ${d.number} from ${app.config!.shopName}',
        text: '${docMessage(app, d)}\n\nUsing Mudalali? Open Purchases, tap "Add a supplier\'s Mudalali invoice" and pick the .mudalali.json file.',
      ));
    default:
      await SharePlus.instance.share(ShareParams(files: [await file()], fileNameOverrides: ['$name.pdf'], subject: '${d.title} ${d.number} from ${app.config!.shopName}', text: docMessage(app, d)));
  }
}

class InvoiceDetail extends StatelessWidget {
  final String id;
  const InvoiceDetail({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return FutureBuilder(
      key: ValueKey(app.rev),
      future: () async {
        final i = (await app.repo.invoice(id))!;
        return (i, await app.repo.invoiceLines(id), await app.repo.invoicePayments(id));
      }(),
      builder: (context, snap) {
        if (!snap.hasData) return const Scaffold(body: Center(child: CircularProgressIndicator()));
        final (inv, lines, pays) = snap.data!;
        final isInvoice = inv.kind == InvoiceKind.invoice;
        return Scaffold(
          appBar: AppBar(
            title: Text(inv.number),
            actions: [
              IconButton(tooltip: 'Print or share', icon: const Icon(Icons.picture_as_pdf), onPressed: () async {
                final d = await loadInvoiceDoc(app, inv);
                if (context.mounted) await printOrSharePdf(context, app, d, invoice: inv);
              }),
              PopupMenuButton<String>(
                onSelected: (v) => _menu(context, app, inv, lines, v),
                itemBuilder: (_) => [
                  if (!inv.cancelled && inv.convertedTo == null) const PopupMenuItem(value: 'edit', child: Text('Edit')),
                  const PopupMenuItem(value: 'copy', child: Text('Duplicate')),
                  if (!inv.cancelled && (inv.kind == InvoiceKind.invoice || inv.kind == InvoiceKind.receipt)) ...[
                    if (app.config!.docKinds.contains(InvoiceKind.delivery)) const PopupMenuItem(value: 'delivery', child: Text('Make delivery note')),
                    if (app.config!.docKinds.contains(InvoiceKind.creditNote)) const PopupMenuItem(value: 'credit', child: Text('Make credit note (refund)')),
                  ],
                  if (!inv.cancelled && inv.kind == InvoiceKind.quotation && app.config!.docKinds.contains(InvoiceKind.proforma))
                    const PopupMenuItem(value: 'proforma', child: Text('Make proforma invoice')),
                  if (!inv.cancelled) PopupMenuItem(value: 'cancel', child: Text('Cancel ${inv.kind.label.toLowerCase()}')),
                ],
              ),
            ],
          ),
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    onPressed: () async {
                      final d = await loadInvoiceDoc(app, inv);
                      if (context.mounted) await printOrSharePdf(context, app, d, invoice: inv);
                    },
                    icon: const Icon(Icons.send),
                    label: const Text('Send / print'),
                  ),
                ),
                if (!inv.cancelled && _primary(context, app, inv) != null) ...[
                  const SizedBox(width: 10),
                  Expanded(flex: 2, child: _primary(context, app, inv)!),
                ],
              ]),
            ),
          ),
          body: ListView(padding: const EdgeInsets.all(12), children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(inv.customerName, style: Theme.of(context).textTheme.titleLarge)),
                    StatusChip(inv.status),
                  ]),
                  for (final s in [inv.customerPhone, inv.customerEmail, inv.customerAddress].where((s) => s.isNotEmpty)) Text(s),
                  const SizedBox(height: 12),
                  Text('${inv.kind.label} date: ${_df.format(inv.issueDate)}'),
                  if (inv.dueDate != null && inv.kind.dueLabel != null) Text('${inv.kind.dueLabel}: ${_df.format(inv.dueDate!)}'),
                ]),
              ),
            ),
            Card(
              child: Column(children: [
                for (final l in lines)
                  ListTile(
                    dense: true,
                    title: Text(l.description),
                    subtitle: Text('${qtyText(l.qty, l.unit)} × ${amount(l.unitPriceCents)}${l.discountCents > 0 ? '  · discount ${amount(l.discountCents)}' : ''}'),
                    trailing: Text(amount(l.totalCents), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(children: [
                    _row('Subtotal', amount(inv.subtotalCents)),
                    if (inv.discountCents > 0) _row('Discount', '-${amount(inv.discountCents)}'),
                    if (inv.taxCents > 0) _row('VAT ${inv.taxPct}%', amount(inv.taxCents)),
                    _row('Total', app.money(inv.totalCents), bold: true),
                    if (isInvoice) ...[
                      _row('Paid', app.money(inv.paidCents)),
                      _row('Balance due', app.money(inv.balanceCents), bold: true, color: inv.balanceCents > 0 ? Colors.red.shade700 : Colors.green.shade700),
                    ],
                  ]),
                ),
              ]),
            ),
            if (pays.isNotEmpty)
              Card(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Padding(padding: EdgeInsets.fromLTRB(16, 12, 16, 0), child: Text('Payments', style: TextStyle(fontWeight: FontWeight.bold))),
                  for (final p in pays)
                    ListTile(
                      dense: true,
                      leading: const Icon(Icons.check_circle, color: Colors.green),
                      title: Text('${paymentLabels[p['method']] ?? p['method']}  ·  ${app.money(p['amount_cents'] as int)}'),
                      subtitle: Text([_df.format(DateTime.parse(p['created_at'] as String).toLocal()), p['note'] as String].where((s) => s.isNotEmpty).join(' · ')),
                      trailing: IconButton(
                        tooltip: 'Remove payment',
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () async {
                          if (!await confirm(context, 'Remove this payment?', 'Use this if it was entered by mistake.', ok: 'Remove', danger: true)) return;
                          if (!context.mounted) return;
                          final ok = await managerApproval(context, 'Remove a payment');
                          if (ok == null) return;
                          await app.repo.deleteInvoicePayment(p['id'] as String, app.staff!.id, ok.id);
                          app.changed();
                        },
                      ),
                    ),
                ]),
              ),
            if (inv.notes.isNotEmpty) Card(child: ListTile(title: const Text('Notes'), subtitle: Text(inv.notes))),
          ]),
        );
      },
    );
  }

  /// The main next step for this document, if there is one.
  Widget? _primary(BuildContext context, AppState app, Invoice inv) {
    const big = Size.fromHeight(52);
    if (inv.kind == InvoiceKind.invoice) {
      if (inv.balanceCents <= 0) return null;
      return FilledButton.icon(
        style: FilledButton.styleFrom(minimumSize: big),
        onPressed: () => recordPayment(context, app, inv),
        icon: const Icon(Icons.payments),
        label: const Text('Record payment'),
      );
    }
    if (inv.kind == InvoiceKind.quotation || inv.kind == InvoiceKind.proforma || inv.kind == InvoiceKind.salesOrder) {
      if (inv.convertedTo != null) {
        return FilledButton(
          style: FilledButton.styleFrom(minimumSize: big),
          onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => InvoiceDetail(id: inv.convertedTo!))),
          child: const Text('Open the invoice'),
        );
      }
      return FilledButton.icon(
        style: FilledButton.styleFrom(minimumSize: big),
        onPressed: () async {
          try {
            final n = await app.repo.convertQuotation(inv, app.staff!.id, app.config!.dueDays);
            app.changed();
            if (context.mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => InvoiceDetail(id: n.id)));
          } on PosException catch (e) {
            if (context.mounted) toast(context, e.message, error: true);
          }
        },
        icon: const Icon(Icons.task_alt),
        label: Text(inv.kind == InvoiceKind.salesOrder ? 'Delivered: make invoice' : 'Accepted: make invoice'),
      );
    }
    return null;
  }

  Widget _row(String k, String v, {bool bold = false, Color? color}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(k, style: TextStyle(fontWeight: bold ? FontWeight.bold : null)),
          Text(v, style: TextStyle(fontWeight: bold ? FontWeight.bold : null, color: color, fontSize: bold ? 16 : null)),
        ]),
      );

  Future<void> _menu(BuildContext context, AppState app, Invoice inv, List<InvoiceLine> lines, String v) async {
    switch (v) {
      case 'edit':
        Navigator.push(context, MaterialPageRoute(builder: (_) => InvoiceEditor(kind: inv.kind, existing: inv, existingLines: lines)));
      case 'copy':
        Navigator.push(context, MaterialPageRoute(builder: (_) => InvoiceEditor(kind: inv.kind, copyOf: inv, existingLines: lines)));
      case 'delivery':
        Navigator.push(context, MaterialPageRoute(builder: (_) => InvoiceEditor(kind: InvoiceKind.delivery, copyOf: inv, existingLines: lines)));
      case 'credit':
        Navigator.push(context, MaterialPageRoute(builder: (_) => InvoiceEditor(kind: InvoiceKind.creditNote, copyOf: inv, existingLines: lines)));
      case 'proforma':
        Navigator.push(context, MaterialPageRoute(builder: (_) => InvoiceEditor(kind: InvoiceKind.proforma, copyOf: inv, existingLines: lines)));
      case 'cancel':
        if (!await confirm(context, 'Cancel ${inv.number}?', inv.kind.stockSign != 0 ? 'Stock is put back as it was. The number stays used.' : 'It will be marked cancelled. The number stays used.', ok: 'Cancel it', danger: true)) return;
        if (!context.mounted) return;
        final ok = await managerApproval(context, 'Cancel ${inv.number}');
        if (ok == null) return;
        try {
          await app.repo.cancelInvoice(inv.id, app.staff!.id, ok.id);
          app.changed();
        } on PosException catch (e) {
          if (context.mounted) toast(context, e.message, error: true);
        }
    }
  }
}

Future<void> recordPayment(BuildContext context, AppState app, Invoice inv) async {
  final r = await askPayment(context, 'Record payment', suggestedCents: inv.balanceCents, message: 'Balance due: ${app.money(inv.balanceCents)}');
  if (r == null) return;
  try {
    await app.repo.addInvoicePayment(inv.id, method: r.choice.method, amountCents: r.cents, note: r.choice.reference, shiftId: app.shift?.id, staffId: app.staff!.id);
    app.changed();
    if (context.mounted) toast(context, r.cents >= inv.balanceCents ? 'Paid in full' : 'Payment saved');
  } on PosException catch (e) {
    if (context.mounted) toast(context, e.message, error: true);
  }
}

/// Create or edit an invoice or quotation.
class InvoiceEditor extends StatefulWidget {
  final InvoiceKind kind;
  final Invoice? existing;
  final Invoice? copyOf;
  final List<InvoiceLine>? existingLines;
  final Customer? customer;

  /// An item already on the first line, for example one just scanned.
  final Product? startWith;
  const InvoiceEditor({super.key, required this.kind, this.existing, this.copyOf, this.existingLines, this.customer, this.startWith});
  @override
  State<InvoiceEditor> createState() => _InvoiceEditorState();
}

class _InvoiceEditorState extends State<InvoiceEditor> {
  late final src = widget.existing ?? widget.copyOf;
  late final name = TextEditingController(text: src?.customerName);
  late final phone = TextEditingController(text: src?.customerPhone);
  late final email = TextEditingController(text: src?.customerEmail);
  late final address = TextEditingController(text: src?.customerAddress);
  late final notes = TextEditingController(text: src?.notes ?? context.read<AppState>().config!.docNotes[widget.kind.name]);
  final paidWith = PaymentChoice();
  late final discount = TextEditingController(text: (src?.discountCents ?? 0) == 0 ? '' : fromCents(src!.discountCents));
  late final tax = TextEditingController();
  String? customerId;
  String tier = 'retail';
  late DateTime issue;
  DateTime? due;
  late List<InvoiceLine> lines = [for (final l in widget.existingLines ?? const <InvoiceLine>[]) l.copy()];
  bool saving = false;
  bool hasSaved = false;

  @override
  void initState() {
    super.initState();
    final cfg = context.read<AppState>().config!;
    customerId = src?.customerId;
    // "Choose a saved customer" shows only when there is someone to choose.
    if (widget.kind != InvoiceKind.purchaseOrder) {
      context.read<AppState>().repo.customers().then((all) {
        if (all.isNotEmpty && mounted) setState(() => hasSaved = true);
      });
    }
    // Orders come from shops, so they start at the shop price. Choosing a customer sets that customer's own.
    if (src == null && widget.kind == InvoiceKind.salesOrder && cfg.features.wholesale) tier = 'wholesale';
    if (widget.startWith != null) {
      lines.add(_lineFor(widget.startWith!, 1));
    }
    final pre = widget.customer;
    if (pre == null && customerId != null) {
      context.read<AppState>().repo.customers().then((all) {
        final c = all.where((x) => x.id == customerId).firstOrNull;
        if (c != null && mounted) setState(() => tier = c.priceTier);
      });
    }
    final today = DateTime.now();
    issue = widget.existing?.issueDate ?? DateTime(today.year, today.month, today.day);
    final days = switch (widget.kind) {
      InvoiceKind.invoice => cfg.dueDays,
      InvoiceKind.quotation || InvoiceKind.proforma => 14,
      InvoiceKind.purchaseOrder => 7,
      InvoiceKind.salesOrder => 2,
      _ => null,
    };
    due = widget.existing != null ? widget.existing!.dueDate : (days == null ? null : DateTime(issue.year, issue.month, issue.day + days));
    if (pre != null) _useCustomer(pre);
    final pct = src?.taxPct ?? cfg.taxPct;
    tax.text = pct == 0 ? '' : (pct % 1 == 0 ? pct.toInt().toString() : pct.toString());
  }

  double get taxPct => double.tryParse(tax.text.trim()) ?? 0;

  Future<void> pickDate(bool isDue) async {
    final d = await showDatePicker(context: context, initialDate: (isDue ? due : issue) ?? issue, firstDate: DateTime(2020), lastDate: DateTime(2100));
    if (d != null) setState(() => isDue ? due = d : issue = d);
  }

  Future<void> chooseCustomer(AppState app) async {
    final list = await app.repo.customers();
    if (!mounted) return;
    final c = await showModalBottomSheet<Customer>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        builder: (_, sc) => ListView(controller: sc, children: [
          if (list.isEmpty) const EmptyState(Icons.people_outline, 'No saved customers yet. Type the details instead.'),
          for (final x in list)
            ListTile(
              leading: Icon(x.isShop ? Icons.storefront : Icons.person_outline, color: brandPrimary),
              title: Text(x.name),
              subtitle: Text([x.phone, x.route, x.address].where((s) => s.isNotEmpty).join(' · ')),
              onTap: () => Navigator.pop(c, x),
            ),
        ]),
      ),
    );
    if (c == null) return;
    setState(() => _useCustomer(c));
  }

  void _useCustomer(Customer c) {
    customerId = c.id;
    name.text = c.name;
    phone.text = c.phone;
    email.text = c.email;
    // The address block on the invoice also carries the contact person and VAT number.
    address.text = [
      if (c.contactPerson.isNotEmpty) 'Attn: ${c.contactPerson}',
      if (c.address.isNotEmpty) c.address,
      if (c.taxNo.isNotEmpty) 'VAT/BR: ${c.taxNo}',
    ].join('\n');
    if (c.payDays > 0 && widget.existing == null && widget.kind == InvoiceKind.invoice) {
      due = DateTime(issue.year, issue.month, issue.day + c.payDays);
    }
    final was = tier;
    tier = context.read<AppState>().features.wholesale ? c.priceTier : 'retail';
    if (was != tier && lines.isNotEmpty) {
      // Re-price lines that came from items when switching between shop and public customers.
      context.read<AppState>().repo.products().then((ps) {
        final byId = {for (final p in ps) p.id: p};
        if (!mounted) return;
        setState(() {
          for (final l in lines) {
            final p = byId[l.productId];
            if (p != null) l.unitPriceCents = p.priceFor(tier);
          }
        });
      });
    }
  }

  int _price(Product p) => widget.kind == InvoiceKind.purchaseOrder ? p.costCents : p.priceFor(tier);

  InvoiceLine _lineFor(Product p, double qty) =>
      InvoiceLine(productId: p.id, description: p.name, unit: p.unit, qty: qty, unitPriceCents: _price(p), costCents: p.costCents);

  /// Adds an item, or more of it when it is already on the list.
  void _put(Product p, double qty) => setState(() {
        final same = lines.where((l) => l.productId == p.id && l.discountCents == 0).firstOrNull;
        same == null ? lines.add(_lineFor(p, qty)) : same.qty = round3(same.qty + qty);
      });

  Future<void> chooseItems() async {
    final picked = await Navigator.push<List<(Product, double)>>(
      context,
      MaterialPageRoute(builder: (_) => ItemPicker(price: _price, materials: widget.kind == InvoiceKind.purchaseOrder)),
    );
    if (picked == null || !mounted) return;
    for (final (p, q) in picked) {
      _put(p, q);
    }
  }

  Future<void> scanItems(AppState app) => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ScanScreen(
            title: 'Scan items',
            onCode: (c, code) async {
              final p = await findOrAddItem(c, app, code);
              if (p == null || !c.mounted) return null;
              final n = p.soldByWeight ? await askQty(c, p.unit) : 1.0;
              if (n == null || n <= 0 || !mounted) return null;
              _put(p, n);
              return '${p.name}  ·  ${app.money(_price(p))}';
            },
          ),
        ),
      );

  Future<void> addCustom() async {
    final line = InvoiceLine(description: '', unitPriceCents: 0);
    if (await editLine(line, isNew: true)) setState(() => lines.add(line));
  }

  /// Edits a line in place. Returns false if cancelled.
  Future<bool> editLine(InvoiceLine l, {bool isNew = false}) async {
    final desc = TextEditingController(text: l.description);
    final qty = TextEditingController(text: qtyText(l.qty, 'each'));
    final price = TextEditingController(text: l.unitPriceCents == 0 ? '' : fromCents(l.unitPriceCents));
    final disc = TextEditingController(text: l.discountCents == 0 ? '' : fromCents(l.discountCents));
    final r = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(isNew ? 'Add something else' : 'Change this item'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: desc, autofocus: l.description.isEmpty, maxLines: 3, minLines: 1, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'What is it?', hintText: 'For example delivery')),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: TextField(controller: qty, autofocus: l.description.isNotEmpty, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: 'Quantity${l.unit == 'each' ? '' : ' (${l.unit})'}'))),
              const SizedBox(width: 12),
              Expanded(child: TextField(controller: price, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: moneyInput, decoration: const InputDecoration(labelText: 'Price each'))),
            ]),
            const SizedBox(height: 12),
            TextField(controller: disc, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: moneyInput, decoration: const InputDecoration(labelText: 'Discount on this (optional)')),
          ]),
        ),
        actions: [
          if (!isNew) TextButton(onPressed: () => Navigator.pop(d, 'remove'), child: Text('Remove', style: TextStyle(color: Colors.red.shade700))),
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, 'ok'), child: const Text('OK')),
        ],
      ),
    );
    if (r == 'remove') {
      setState(() => lines.remove(l));
      return false;
    }
    if (r != 'ok') return false;
    final q = double.tryParse(qty.text.trim()) ?? 0;
    if (desc.text.trim().isEmpty || q <= 0) {
      if (mounted) toast(context, 'Enter what it is and how many', error: true);
      return false;
    }
    setState(() {
      l.description = desc.text.trim();
      l.qty = round3(q);
      l.unitPriceCents = toCents(price.text);
      l.discountCents = toCents(disc.text);
    });
    return true;
  }

  Future<void> save(AppState app) async {
    setState(() => saving = true);
    try {
      final inv = await app.repo.saveInvoice(
        id: widget.existing?.id, kind: widget.kind, customerId: customerId, customerName: name.text, customerPhone: phone.text,
        customerEmail: email.text, customerAddress: address.text, issueDate: issue, dueDate: due, lines: lines,
        discountCents: toCents(discount.text), taxPct: taxPct, notes: notes.text.trim(), staffId: app.staff!.id,
        paidWith: paidWith.method, paidRef: paidWith.reference, shiftId: app.shift?.id,
      );
      // Remember new customers so they can be picked next time.
      if (customerId == null && widget.kind != InvoiceKind.purchaseOrder && name.text.trim().isNotEmpty && phone.text.trim().isNotEmpty) {
        await app.repo.saveCustomer(name: name.text.trim(), phone: phone.text.trim(), email: email.text.trim(), address: address.text.trim());
      }
      app.changed();
      if (!mounted) return;
      if (widget.existing != null) {
        Navigator.pop(context);
      } else {
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => InvoiceDetail(id: inv.id)));
      }
    } on PosException catch (e) {
      setState(() => saving = false);
      if (mounted) toast(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final t = Repo.invoiceTotals(lines, toCents(discount.text), taxPct);
    final title = '${widget.existing == null ? 'New' : 'Edit'} ${widget.kind.label.toLowerCase()}';
    return Scaffold(
      appBar: AppBar(title: Text(widget.existing == null ? title : '$title ${widget.existing!.number}')),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: saving ? null : () => save(app),
            child: Text('Save  ·  ${app.money(t.total)}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ),
        ),
      ),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        _head(widget.kind == InvoiceKind.purchaseOrder ? 'Who are you buying from?' : 'Who is it for?'),
        if (hasSaved) ...[
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50), backgroundColor: Colors.white),
            onPressed: () => chooseCustomer(app),
            icon: const Icon(Icons.person_search),
            label: const Text('Choose a saved customer'),
          ),
          const SizedBox(height: 10),
        ],
        TextField(controller: name, textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: widget.kind == InvoiceKind.purchaseOrder ? 'Supplier name *' : 'Customer or shop name *', prefixIcon: const Icon(Icons.person)), onChanged: (_) => customerId = null),
        const SizedBox(height: 10),
        TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone (to send it to them)', prefixIcon: Icon(Icons.phone))),
        const SizedBox(height: 22),
        _head(widget.kind == InvoiceKind.salesOrder ? 'What do they want?' : 'What is on it?'),
        for (final l in lines)
          Card(
            margin: const EdgeInsets.symmetric(vertical: 4),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => editLine(l),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 6, 6),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(child: Text(l.description, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
                      const SizedBox(width: 8),
                      Text(amount(l.totalCents), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                    ]),
                  ),
                  Row(children: [
                    Expanded(child: Text('${amount(l.unitPriceCents)} each${l.discountCents > 0 ? '  · -${amount(l.discountCents)}' : ''}', style: const TextStyle(color: Colors.black54))),
                    QtyStepper(qty: l.qty, unit: l.unit, onChanged: (n) => setState(() => n <= 0 ? lines.remove(l) : l.qty = round3(n))),
                  ]),
                ]),
              ),
            ),
          ),
        const SizedBox(height: 6),
        Row(children: [
          if (app.features.barcode) ...[
            Expanded(child: _big(Icons.qr_code_scanner, 'Scan', () => scanItems(app), filled: true)),
            const SizedBox(width: 10),
          ],
          Expanded(child: _big(Icons.touch_app, 'Choose items', chooseItems, filled: !app.features.barcode)),
        ]),
        Align(
          alignment: Alignment.center,
          child: TextButton.icon(onPressed: addCustom, icon: const Icon(Icons.edit_note), label: const Text('Type something else')),
        ),
        const SizedBox(height: 8),
        if (widget.kind.dueLabel != null) ...[
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50), backgroundColor: Colors.white),
            onPressed: () => pickDate(true),
            icon: const Icon(Icons.event_available),
            label: Text('${widget.kind.dueLabel}: ${due == null ? 'choose a date' : _df.format(due!)}'),
          ),
          const SizedBox(height: 10),
        ],
        if (widget.kind == InvoiceKind.receipt) ...[
          const SizedBox(height: 12),
          const Text('Paid by'),
          const SizedBox(height: 6),
          PaymentPicker(value: paidWith),
        ],
        // Things most bills do not need stay folded away.
        Card(
          clipBehavior: Clip.antiAlias,
          child: ExpansionTile(
            shape: const Border(),
            title: const Text('More options', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: const Text('Discount, VAT, address, date, notes'),
            childrenPadding: const EdgeInsets.fromLTRB(12, 6, 12, 14),
            children: [
              Row(children: [
                Expanded(child: TextField(controller: discount, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: moneyInput, decoration: const InputDecoration(labelText: 'Discount (amount)'), onChanged: (_) => setState(() {}))),
                const SizedBox(width: 10),
                Expanded(child: TextField(controller: tax, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'VAT / tax %'), onChanged: (_) => setState(() {}))),
              ]),
              const SizedBox(height: 10),
              TextField(controller: address, maxLines: 3, minLines: 1, decoration: const InputDecoration(labelText: 'Address')),
              const SizedBox(height: 10),
              TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email')),
              const SizedBox(height: 10),
              TextField(controller: notes, maxLines: 3, minLines: 1, decoration: const InputDecoration(labelText: 'Note to print on it')),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                onPressed: () => pickDate(false),
                icon: const Icon(Icons.event),
                label: Text('Date: ${_df.format(issue)}'),
              ),
            ],
          ),
        ),
        // The Save button shows the total. The steps show only when there is a discount or VAT.
        if (toCents(discount.text) > 0 || t.tax != 0) Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              _sum('Subtotal', amount(t.subtotal)),
              if (toCents(discount.text) > 0) _sum('Discount', '-${amount(toCents(discount.text))}'),
              if (t.tax != 0) _sum('VAT $taxPct%', amount(t.tax)),
              _sum('Total', app.money(t.total), bold: true),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _head(String t) => Padding(padding: const EdgeInsets.fromLTRB(4, 4, 4, 10), child: Text(t, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)));

  Widget _big(IconData icon, String label, VoidCallback onTap, {required bool filled}) => FilledButton.icon(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(60),
          backgroundColor: filled ? brandSecondary : Colors.white,
          foregroundColor: brandPrimary,
          side: BorderSide(color: filled ? brandSecondary : const Color(0xFFC9D4E0)),
        ),
        onPressed: onTap,
        icon: Icon(icon, size: 26),
        label: Text(label, style: const TextStyle(fontSize: 16)),
      );

  Widget _sum(String k, String v, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(k, style: TextStyle(fontWeight: bold ? FontWeight.bold : null)),
          Text(v, style: TextStyle(fontWeight: bold ? FontWeight.bold : null, fontSize: bold ? 17 : null)),
        ]),
      );
}


/// The kinds of document each portal offers, most used first.
List<InvoiceKind> docKindsFor(AppState app) {
  final supplier = app.portal == Portal.supplier;
  return [
    InvoiceKind.invoice,
    if (supplier || app.features.orders) InvoiceKind.salesOrder,
    InvoiceKind.receipt,
    InvoiceKind.quotation,
    InvoiceKind.proforma,
    InvoiceKind.delivery,
    InvoiceKind.creditNote,
    InvoiceKind.purchaseOrder,
  ];
}

/// "What do you want to make?": every document type, then opens the editor.
/// A type that was switched off is switched on when it is first used, so it shows in the lists.
Future<void> startNewDoc(BuildContext context, AppState app, {Customer? customer}) async {
  final kinds = docKindsFor(app);
  final k = await showModalBottomSheet<InvoiceKind>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) => SafeArea(
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(padding: EdgeInsets.only(bottom: 4), child: Text('What do you want to make?', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
          for (final k in kinds)
            ListTile(
              leading: CircleAvatar(backgroundColor: brandSecondary.withValues(alpha: 0.14), child: Icon(docIcon(k), color: brandPrimary)),
              title: Text(k.label, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(k.hint),
              onTap: () => Navigator.pop(c, k),
            ),
          const SizedBox(height: 8),
        ]),
      ),
    ),
  );
  if (k == null || !context.mounted) return;
  final cfg = app.config!;
  if (!cfg.docKinds.contains(k)) {
    final c = (await app.repo.config())!;
    c.enabledDocs = [...c.enabledDocs, k.name];
    await app.saveConfig(c);
  }
  if (!context.mounted) return;
  Navigator.push(context, MaterialPageRoute(builder: (_) => InvoiceEditor(kind: k, customer: customer)));
}
