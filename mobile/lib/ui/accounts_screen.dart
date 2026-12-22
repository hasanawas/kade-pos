import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/models.dart';
import '../data/repo.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'invoice_pdf.dart' show pdfTheme;
import 'payment_picker.dart' show paymentIcon;
import 'reports_screen.dart';

/// The accountant's view: profit and loss, money in and out, who owes what, and cheques.
class AccountsScreen extends StatefulWidget {
  /// 0 profit, 1 money in and out, 2 owed, 3 cheques, 4 sales.
  final int initialTab;
  const AccountsScreen({super.key, this.initialTab = 0});
  @override
  State<AccountsScreen> createState() => _AccountsScreenState();
}

enum Period { today, thisMonth, lastMonth, thisYear }

extension PeriodX on Period {
  String get label => switch (this) {
        Period.today => 'Today',
        Period.thisMonth => 'This month',
        Period.lastMonth => 'Last month',
        Period.thisYear => 'This year',
      };
  (DateTime, DateTime) get range {
    final n = DateTime.now();
    return switch (this) {
      Period.today => (DateTime(n.year, n.month, n.day), DateTime(n.year, n.month, n.day + 1)),
      Period.thisMonth => (DateTime(n.year, n.month), DateTime(n.year, n.month + 1)),
      Period.lastMonth => (DateTime(n.year, n.month - 1), DateTime(n.year, n.month)),
      Period.thisYear => (DateTime(n.year), DateTime(n.year + 1)),
    };
  }
}

class _AccountsScreenState extends State<AccountsScreen> {
  Period period = Period.thisMonth;
  DateTimeRange? custom;

  String get label => custom == null ? period.label : '${DateFormat('d MMM').format(custom!.start)} – ${DateFormat('d MMM yyyy').format(custom!.end)}';

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final (from, to) = custom == null ? period.range : (custom!.start, DateTime(custom!.end.year, custom!.end.month, custom!.end.day + 1));
    return DefaultTabController(
      length: 5,
      initialIndex: widget.initialTab,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Money report'),
          actions: [
            IconButton(
              tooltip: 'Profit and loss as PDF',
              icon: const Icon(Icons.picture_as_pdf),
              onPressed: () async {
                final a = await app.repo.accounts(from, to);
                final bytes = await accountsPdf(app, a, label);
                await SharePlus.instance.share(ShareParams(
                  files: [XFile.fromData(bytes, name: 'profit-and-loss.pdf', mimeType: 'application/pdf')],
                  fileNameOverrides: ['Profit and loss $label.pdf'],
                  subject: '${app.config!.shopName}: profit and loss, ${label.toLowerCase()}',
                ));
              },
            ),
          ],
          bottom: const TabBar(isScrollable: true, tabAlignment: TabAlignment.start, tabs: [
            Tab(text: 'Profit'),
            Tab(text: 'Money in and out'),
            Tab(text: 'Owed'),
            Tab(text: 'Cheques'),
            Tab(text: 'Sales'),
          ]),
        ),
        body: Column(children: [
          SizedBox(
            height: 50,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(12, 8, 12, 4), children: [
              for (final p in Period.values)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(label: Text(p.label), selected: custom == null && period == p, onSelected: (_) => setState(() {
                    period = p;
                    custom = null;
                  })),
                ),
              ChoiceChip(
                avatar: const Icon(Icons.date_range, size: 18),
                label: Text(custom == null ? 'Pick dates' : label),
                selected: custom != null,
                onSelected: (_) async {
                  final r = await showDateRangePicker(context: context, firstDate: DateTime(2020), lastDate: DateTime(2100), initialDateRange: custom);
                  if (r != null) setState(() => custom = r);
                },
              ),
            ]),
          ),
          Expanded(
            child: FutureBuilder(
              key: ValueKey('${app.rev}-$period-$custom'),
              future: app.repo.accounts(from, to),
              builder: (_, snap) {
                final a = snap.data;
                return TabBarView(children: [
                  a == null ? const Center(child: CircularProgressIndicator()) : _Profit(a),
                  a == null ? const Center(child: CircularProgressIndicator()) : _Money(a),
                  const _Owed(),
                  const _Cheques(),
                  const ReportsScreen(embedded: true),
                ]);
              },
            ),
          ),
        ]),
      ),
    );
  }
}

Widget _line(BuildContext context, String label, int cents, {bool bold = false, bool minus = false, Color? color, String? hint}) {
  final app = context.read<AppState>();
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(fontWeight: bold ? FontWeight.bold : null, fontSize: bold ? 16 : 14)),
          if (hint != null) Text(hint, style: const TextStyle(color: Colors.grey, fontSize: 12)),
        ]),
      ),
      Text('${minus && cents != 0 ? '- ' : ''}${app.money(cents)}', style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.w500, fontSize: bold ? 16 : 14, color: color)),
    ]),
  );
}

Widget _card(String title, List<Widget> children, {Widget? trailing}) => Card(
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Expanded(child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: brandPrimary))), ?trailing]),
          const SizedBox(height: 8),
          ...children,
        ]),
      ),
    );

class _Profit extends StatelessWidget {
  final Accounts a;
  const _Profit(this.a);
  @override
  Widget build(BuildContext context) {
    final app = context.read<AppState>();
    final good = a.netProfit >= 0;
    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      Card(
        margin: const EdgeInsets.all(12),
        color: good ? const Color(0xFFE6F7F5) : Colors.red.shade50,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(children: [
            Text(good ? 'Profit' : 'Loss', style: TextStyle(color: good ? const Color(0xFF0F766E) : Colors.red.shade800, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text(app.money(a.netProfit.abs()), style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: good ? const Color(0xFF0F766E) : Colors.red.shade800)),
            const SizedBox(height: 4),
            const Text('What is left after paying for goods and expenses', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey)),
          ]),
        ),
      ),
      _card('Income', [
        _line(context, 'Sales at the till', a.tillSales, hint: 'Bills, after returns'),
        if (a.docSales != 0) _line(context, 'Invoices and receipts', a.docSales, hint: 'Without VAT, after credit notes'),
        const Divider(),
        _line(context, 'Total income', a.income, bold: true),
      ]),
      _card('Cost of goods sold', [
        _line(context, 'What the sold goods cost you', a.cogs, minus: true, hint: 'From the cost price of each item'),
        const Divider(),
        _line(context, 'Profit before expenses', a.grossProfit, bold: true),
      ]),
      _card('Expenses', [
        if (a.expenses.isEmpty) const Text('No expenses in this period', style: TextStyle(color: Colors.grey)),
        for (final e in a.expenses.entries) _line(context, e.key, e.value, minus: true),
        const Divider(),
        _line(context, 'All expenses', a.expenseTotal, bold: true, minus: true),
      ]),
      _card('Profit left', [
        _line(context, good ? 'Profit' : 'Loss', a.netProfit, bold: true, color: good ? const Color(0xFF0F766E) : Colors.red.shade700),
        if (a.vat != 0) _line(context, 'VAT you must pay to the government', a.vat, hint: 'Not part of your profit'),
        if (a.purchased != 0) _line(context, 'Goods you bought', a.purchased, hint: 'Counted as cost only when sold'),
      ]),
    ]);
  }
}

class _Money extends StatelessWidget {
  final Accounts a;
  const _Money(this.a);
  @override
  Widget build(BuildContext context) {
    final methods = {...a.moneyIn.keys, ...a.moneyOut.keys}.toList()..sort((x, y) => payMethods.indexOf(x).compareTo(payMethods.indexOf(y)));
    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(children: [
          Expanded(child: Kpi('Money in', context.read<AppState>().money(a.inTotal), color: const Color(0xFFE6F7F5))),
          Expanded(child: Kpi('Money out', context.read<AppState>().money(a.outTotal), color: Colors.orange.shade50)),
        ]),
      ),
      _card('By payment type', [
        if (methods.isEmpty) const Text('Nothing in this period', style: TextStyle(color: Colors.grey)),
        for (final m in methods) ...[
          Row(children: [
            Icon(paymentIcon(m), size: 20, color: brandPrimary),
            const SizedBox(width: 8),
            Text(paymentLabels[m] ?? m, style: const TextStyle(fontWeight: FontWeight.w600)),
          ]),
          _line(context, 'In', a.moneyIn[m] ?? 0),
          _line(context, 'Out', a.moneyOut[m] ?? 0, minus: true),
          _line(context, 'Net', (a.moneyIn[m] ?? 0) - (a.moneyOut[m] ?? 0), bold: true),
          const Divider(),
        ],
      ]),
      const Padding(
        padding: EdgeInsets.symmetric(horizontal: 20, vertical: 4),
        child: Text('Money in: counter payments, invoice payments and customers paying back. Money out: expenses and payments to suppliers.', style: TextStyle(color: Colors.grey, fontSize: 12)),
      ),
    ]);
  }
}

class _Owed extends StatelessWidget {
  const _Owed();
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return FutureBuilder(
      key: ValueKey(app.rev),
      future: () async {
        final custs = await app.repo.customers();
        final bal = await app.repo.customerBalances();
        final invs = (await app.repo.invoices(kind: InvoiceKind.invoice)).where((i) => !i.cancelled && i.balanceCents > 0).toList();
        final pay = await app.repo.payables();
        final levels = await app.repo.stockLevels();
        final value = (await app.repo.products()).where((p) => p.trackStock).fold<int>(0, (s, p) => s + ((levels[p.id] ?? 0).clamp(0, double.infinity) * p.costCents).round());
        return (custs.where((c) => (bal[c.id] ?? 0) > 0).map((c) => (c.name, bal[c.id]!)).toList(), invs, pay, value);
      }(),
      builder: (_, snap) {
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final (credit, invs, pay, value) = snap.data!;
        final collect = credit.fold<int>(0, (s, c) => s + c.$2) + invs.fold<int>(0, (s, i) => s + i.balanceCents);
        final toPay = pay.values.fold<int>(0, (s, v) => s + v);
        return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(children: [
              Expanded(child: Kpi('To collect', app.money(collect), color: const Color(0xFFE6F7F5))),
              Expanded(child: Kpi('To pay', app.money(toPay), color: toPay > 0 ? Colors.orange.shade50 : null)),
            ]),
          ),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: Kpi('What your items cost you', app.money(value))),
          _card('Customers who owe you', [
            if (credit.isEmpty && invs.isEmpty) const Text('Nobody owes you money', style: TextStyle(color: Colors.grey)),
            for (final c in credit) _line(context, c.$1, c.$2, hint: 'Credit book'),
            for (final i in invs) _line(context, i.customerName, i.balanceCents, hint: '${i.number} · ${i.status}', color: i.status == 'Late' ? Colors.red.shade700 : null),
          ]),
          _card('You owe suppliers', [
            if (pay.isEmpty) const Text('You do not owe any supplier', style: TextStyle(color: Colors.grey)),
            for (final e in pay.entries) _line(context, e.key, e.value),
          ]),
        ]);
      },
    );
  }
}

class _Cheques extends StatelessWidget {
  const _Cheques();
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final df = DateFormat('d MMM yyyy');
    return FutureBuilder(
      key: ValueKey(app.rev),
      future: app.repo.cheques(),
      builder: (_, snap) {
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final list = snap.data!;
        if (list.isEmpty) return const EmptyState(Icons.edit_note, 'No cheques yet.\nWhen someone pays by cheque, or you pay a supplier by cheque, it shows here until it clears.');
        final pending = list.where((c) => c['status'] == 'pending').toList();
        return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(children: [
              Expanded(child: Kpi('To bank (received)', app.money(pending.where((c) => c['dir'] == 'in').fold<int>(0, (s, c) => s + (c['amount_cents'] as int))))),
              Expanded(child: Kpi('Not cleared (given)', app.money(pending.where((c) => c['dir'] == 'out').fold<int>(0, (s, c) => s + (c['amount_cents'] as int))))),
            ]),
          ),
          for (final c in list)
            ListTile(
              leading: CircleAvatar(
                backgroundColor: c['dir'] == 'in' ? const Color(0xFFE6F7F5) : Colors.orange.shade50,
                child: Icon(c['dir'] == 'in' ? Icons.call_received : Icons.call_made, color: c['dir'] == 'in' ? const Color(0xFF0F766E) : Colors.orange.shade800),
              ),
              title: Text('${c['party'] == '' ? c['doc'] : c['party']}  ·  ${app.money(c['amount_cents'] as int)}'),
              subtitle: Text([c['reference'] as String? ?? '', '${c['doc']} · ${df.format(DateTime.parse(c['created_at'] as String).toLocal())}'].where((s) => s.isNotEmpty).join('\n')),
              isThreeLine: (c['reference'] as String? ?? '').isNotEmpty,
              trailing: PopupMenuButton<String>(
                initialValue: c['status'] as String,
                onSelected: (v) async {
                  await app.repo.setChequeStatus(c['id'] as String, v, app.staff!.id);
                  app.changed();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'pending', child: Text('Not cleared yet')),
                  PopupMenuItem(value: 'cleared', child: Text('Cleared')),
                  PopupMenuItem(value: 'bounced', child: Text('Returned by bank')),
                ],
                child: Chip(
                  label: Text(switch (c['status']) { 'cleared' => 'Cleared', 'bounced' => 'Returned by bank', _ => 'Pending' }),
                  backgroundColor: switch (c['status']) { 'cleared' => const Color(0xFFE6F7F5), 'bounced' => Colors.red.shade50, _ => Colors.amber.shade50 },
                ),
              ),
            ),
        ]);
      },
    );
  }
}

/// A one-page profit and loss statement, to share with a bank, partner or accountant.
Future<Uint8List> accountsPdf(AppState app, Accounts a, String periodLabel) async {
  final c = app.config!;
  final doc = pw.Document(theme: await pdfTheme());
  final navy = PdfColor.fromInt(0xFF15304B);
  final df = DateFormat('d MMM yyyy');
  String m(int v) => '${c.currency} ${amount(v)}';
  pw.Widget row(String k, int v, {bool bold = false, bool minus = false}) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 3),
        child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          pw.Text(k, style: pw.TextStyle(fontWeight: bold ? pw.FontWeight.bold : null)),
          pw.Text('${minus && v != 0 ? '(' : ''}${m(v)}${minus && v != 0 ? ')' : ''}', style: pw.TextStyle(fontWeight: bold ? pw.FontWeight.bold : null)),
        ]),
      );
  pw.Widget head(String t) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 14, bottom: 4),
        child: pw.Text(t.toUpperCase(), style: pw.TextStyle(color: navy, fontWeight: pw.FontWeight.bold, fontSize: 10, letterSpacing: 0.8)),
      );
  final logo = app.logo;
  doc.addPage(pw.Page(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(40),
    build: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      pw.Row(children: [
        if (logo != null) pw.Container(width: 48, height: 48, margin: const pw.EdgeInsets.only(right: 12), child: pw.Image(pw.MemoryImage(logo), fit: pw.BoxFit.contain)),
        pw.Expanded(
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text(c.shopName.replaceAll(RegExp(r'[\u0B80-\u0BFF\u0D80-\u0DFF]'), ''), style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: navy)),
            pw.Text('Profit and loss statement', style: const pw.TextStyle(fontSize: 12)),
            pw.Text('$periodLabel: ${df.format(a.from)} to ${df.format(a.to.subtract(const Duration(days: 1)))}', style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
          ]),
        ),
      ]),
      pw.SizedBox(height: 8),
      pw.Container(height: 3, color: PdfColor.fromInt(0xFF14B8A6)),
      head('Income'),
      row('Sales at the till (after returns)', a.tillSales),
      row('Invoices and receipts (without VAT)', a.docSales),
      row('Total income', a.income, bold: true),
      head('Cost of goods sold'),
      row('Cost of the goods sold', a.cogs, minus: true),
      row('Profit before expenses', a.grossProfit, bold: true),
      head('Expenses'),
      for (final e in a.expenses.entries) row(e.key, e.value, minus: true),
      row('All expenses', a.expenseTotal, bold: true, minus: true),
      pw.Divider(),
      row(a.netProfit >= 0 ? 'NET PROFIT' : 'NET LOSS', a.netProfit, bold: true),
      head('Other figures'),
      row('VAT collected', a.vat),
      row('Goods you bought', a.purchased),
      row('Money in', a.inTotal),
      row('Money out', a.outTotal),
      row('Customers owe you', a.toCollect),
      row('You owe suppliers', a.toPay),
      row('What your items cost you', a.stockValue),
      pw.Spacer(),
      pw.Text('Made with Mudalali on ${df.format(DateTime.now())}. Figures come from the records kept in the app.', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
    ]),
  ));
  return doc.save();
}

/// Print the statement directly.
Future<void> printAccounts(AppState app, Accounts a, String label) async {
  final bytes = await accountsPdf(app, a, label);
  await Printing.layoutPdf(name: 'Profit and loss', onLayout: (_) async => bytes);
}
