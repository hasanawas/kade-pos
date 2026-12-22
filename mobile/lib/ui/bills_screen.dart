import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'dashboard.dart';
import 'invoice_pdf.dart';
import 'invoices_screen.dart';
import 'receipt.dart';
import 'send.dart';

/// Every bill in one place: the ones from the till, and invoices and other documents.
class BillsHub extends StatelessWidget {
  const BillsHub({super.key});
  @override
  Widget build(BuildContext context) {
    final f = context.watch<AppState>().features;
    if (!f.invoices) return const BillsScreen();
    if (!f.retail) return const InvoicesScreen();
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(title: const Text('Bills'), bottom: const TabBar(tabs: [Tab(text: 'Shop bills'), Tab(text: 'Invoices')])),
        body: const TabBarView(children: [BillsScreen(embedded: true), InvoicesScreen(embedded: true)]),
      ),
    );
  }
}

class BillsScreen extends StatefulWidget {
  /// Inside another page that has its own title.
  final bool embedded;
  const BillsScreen({super.key, this.embedded = false});
  @override
  State<BillsScreen> createState() => _BillsScreenState();
}

class _BillsScreenState extends State<BillsScreen> {
  DateTime day = DateTime.now();
  String q = '';

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final from = DateTime(day.year, day.month, day.day);
    final future = q.isNotEmpty ? app.repo.findBills(q) : app.repo.salesBetween(from, from.add(const Duration(days: 1)));
    return Scaffold(
      appBar: widget.embedded ? null : AppBar(title: const Text('Bills')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Row(children: [
            Expanded(child: TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Find a bill number'), onChanged: (v) => setState(() => q = v.trim()))),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48), backgroundColor: Colors.white),
              icon: const Icon(Icons.calendar_today, size: 18),
              label: Text(friendlyDay(day)),
              onPressed: () async {
                final d = await showDatePicker(context: context, initialDate: day, firstDate: DateTime(2024), lastDate: DateTime.now());
                if (d != null) setState(() => day = d);
              },
            ),
          ]),
        ),
        Expanded(
          child: FutureBuilder<List<Sale>>(
            key: ValueKey('${app.rev}$q$day'),
            future: future,
            builder: (_, snap) {
              final bills = snap.data ?? [];
              if (snap.hasData && bills.isEmpty) return const EmptyState(Icons.receipt_long, 'No bills');
              final net = bills.where((b) => b.status != 'voided').fold(0, (s, b) => s + b.totalCents);
              return ListView(children: [
                Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4), child: Text('${bills.length} bills · net ${app.money(net)}', style: TextStyle(color: Colors.grey.shade700))),
                FlatCard(
                  margin: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  child: Column(children: [
                    for (final b in bills)
                      LineRow(
                        first: b == bills.first,
                        title: 'Bill ${b.billNo}',
                        sub: [DateFormat(q.isEmpty ? 'h:mm a' : 'd MMM, h:mm a').format(b.createdAt), if (b.tableName.isNotEmpty) b.tableName].join(' · '),
                        value: app.money(b.totalCents),
                        status: switch (b.status) { 'voided' => 'Cancelled', 'return' => 'Return', _ => '' },
                        statusColor: inkRed,
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BillDetailScreen(saleId: b.id))),
                      ),
                  ]),
                ),
              ]);
            },
          ),
        ),
      ]),
    );
  }
}

class BillDetailScreen extends StatefulWidget {
  final String saleId;
  const BillDetailScreen({super.key, required this.saleId});
  @override
  State<BillDetailScreen> createState() => _BillDetailScreenState();
}

class _BillDetailScreenState extends State<BillDetailScreen> {
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return FutureBuilder<ReceiptData>(
      key: ValueKey(app.rev),
      future: loadReceipt(app, widget.saleId),
      builder: (context, snap) {
        if (!snap.hasData) return const Scaffold(body: Center(child: CircularProgressIndicator()));
        final r = snap.data!;
        final text = receiptText(r, copy: true);
        return Scaffold(
          appBar: AppBar(title: Text('Bill ${r.sale.billNo}')),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            if (r.sale.voidReason != null) Card(color: Colors.orange.shade50, child: ListTile(title: Text(r.sale.status == 'voided' ? 'Cancelled' : 'Return'), subtitle: Text(r.sale.voidReason!))),
            Card(child: Padding(padding: const EdgeInsets.all(16), child: SelectableText(text, style: const TextStyle(fontFamily: 'monospace', fontSize: 13)))),
          ]),
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
                FilledButton.icon(onPressed: () => sendBill(context, app, r), icon: const Icon(Icons.send), label: const Text('Send bill')),
                if (r.sale.status != 'voided')
                  OutlinedButton.icon(onPressed: () => printOrSharePdf(context, app, billAsDoc(r)), icon: const Icon(Icons.picture_as_pdf), label: const Text('A4 invoice')),
                if (r.sale.status == 'completed') OutlinedButton.icon(onPressed: () => doReturn(app, r), icon: const Icon(Icons.undo), label: const Text('Return items')),
                if (r.sale.status == 'completed')
                  OutlinedButton.icon(style: OutlinedButton.styleFrom(foregroundColor: Colors.red.shade700), onPressed: () => doVoid(app, r), icon: const Icon(Icons.block), label: const Text('Cancel bill')),
              ]),
            ),
          ),
        );
      },
    );
  }

  Future<void> doVoid(AppState app, ReceiptData r) async {
    final reason = await askText(context, 'Cancel bill ${r.sale.billNo}', label: 'Reason', hint: 'e.g. wrong items rung up');
    if (reason == null || reason.trim().isEmpty || !mounted) return;
    final m = await managerApproval(context, 'Only a manager can cancel a bill.');
    if (m == null) return;
    try {
      await app.repo.voidSale(r.sale.id, app.staff!.id, m.id, reason.trim());
      app.changed();
      if (mounted) toast(context, 'Bill cancelled');
    } catch (e) {
      if (mounted) toast(context, e.toString(), error: true);
    }
  }

  Future<void> doReturn(AppState app, ReceiptData r) async {
    final done = await app.repo.returnedQty(r.sale.id);
    if (!mounted) return;
    final qty = <String, double>{};
    final reasonCtl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(builder: (c, set) => AlertDialog(
            title: const Text('Return items'),
            content: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                for (final it in r.items)
                  Builder(builder: (_) {
                    final left = round3(it.qty - (done[it.productId] ?? 0));
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(it.name),
                      subtitle: Text('Can return up to ${qtyText(left, it.unit)}'),
                      trailing: SizedBox(
                        width: 70,
                        child: TextField(
                          enabled: left > 0,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(hintText: '0'),
                          onChanged: (v) => qty[it.id] = double.tryParse(v) ?? 0,
                        ),
                      ),
                    );
                  }),
                TextField(controller: reasonCtl, decoration: const InputDecoration(labelText: 'Reason', hintText: 'e.g. damaged packet')),
              ]),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
              FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Money back')),
            ],
          )),
    );
    if (ok != true || !mounted) return;
    if (reasonCtl.text.trim().isEmpty) return toast(context, 'Give a reason', error: true);
    final m = await managerApproval(context, 'Returns need a manager.');
    if (m == null || !mounted) return;
    try {
      final ret = await app.repo.returnItems(r.sale, [for (final it in r.items) (item: it, qty: qty[it.id] ?? 0)],
          staffId: app.staff!.id, approvedBy: m.id, shiftId: app.shift?.id, reason: reasonCtl.text.trim());
      app.changed();
      if (mounted) Navigator.push(context, MaterialPageRoute(builder: (_) => ReceiptScreen(saleId: ret.id)));
    } catch (e) {
      if (mounted) toast(context, e.toString(), error: true);
    }
  }
}

/// A bill from the till, laid out as an A4 invoice (paid in full).
InvoiceDoc billAsDoc(ReceiptData r) {
  final s = r.sale;
  final lines = [
    for (final i in r.items)
      InvoiceLine(description: i.name, qty: i.qty, unit: i.unit, unitPriceCents: i.unitPriceCents, discountCents: i.discountCents),
  ];
  final paid = r.payments.where((p) => p.method != 'credit').fold<int>(0, (x, p) => x + p.amountCents);
  return InvoiceDoc(
    kind: InvoiceKind.invoice, number: s.billNo, date: s.createdAt, customerName: r.customerName ?? 'Cash customer',
    lines: lines, subtotalCents: lines.fold(0, (x, l) => x + l.totalCents),
    discountCents: s.discountCents - r.items.fold<int>(0, (x, i) => x + i.discountCents),
    taxCents: s.serviceCents, taxLabel: 'Service charge', totalCents: s.totalCents, paidCents: paid,
    payments: [for (final p in r.payments) if (p.method != 'credit') (label: paymentLabels[p.method] ?? p.method, cents: p.amountCents, at: s.createdAt)],
  );
}
