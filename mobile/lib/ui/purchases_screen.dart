import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../data/repo.dart';
import '../state/app_state.dart';
import 'scan_actions.dart';
import 'scan_screen.dart';
import 'common.dart';
import 'invoices_screen.dart' show StatusChip;
import 'payment_picker.dart';

final _df = DateFormat('d MMM yyyy');

/// Goods bought from suppliers: stock goes up and unpaid bills are tracked.
class PurchasesScreen extends StatefulWidget {
  final Supplier? supplier;
  const PurchasesScreen({super.key, this.supplier});
  @override
  State<PurchasesScreen> createState() => _PurchasesScreenState();
}

class _PurchasesScreenState extends State<PurchasesScreen> {
  String q = '';
  String status = 'all'; // all, owing, Paid, Cancelled
  bool thisMonth = false;

  Future<void> importInvoice(AppState app) => importKadeInvoice(context, app);

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: Text(widget.supplier == null ? 'Goods you bought' : 'Purchases from ${widget.supplier!.name}'), actions: [
        IconButton(tooltip: "Add a supplier's Mudalali invoice", icon: const Icon(Icons.file_open), onPressed: () => importInvoice(app)),
      ]),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PurchaseEditor(supplier: widget.supplier))),
        icon: const Icon(Icons.add_shopping_cart),
        label: const Text('Add goods you bought'),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Supplier, bill number'), onChanged: (v) => setState(() => q = v)),
        ),
        SizedBox(
          height: 44,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2), children: [
            FilterChip(label: const Text('This month'), selected: thisMonth, onSelected: (v) => setState(() => thisMonth = v)),
            const SizedBox(width: 6),
            for (final o in [('owing', 'Not paid yet'), ('Paid', 'Paid'), ('Cancelled', 'Cancelled')])
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: FilterChip(label: Text(o.$2), selected: status == o.$1, onSelected: (v) => setState(() => status = v ? o.$1 : 'all')),
              ),
          ]),
        ),
        Expanded(
          child: FutureBuilder(
            key: ValueKey('${app.rev}-$q'),
            future: app.repo.purchases(supplierId: widget.supplier?.id, query: q),
            builder: (_, snap) {
              if (!snap.hasData) return const Center(child: CircularProgressIndicator());
              final month = DateTime(DateTime.now().year, DateTime.now().month);
              final list = snap.data!.where((p) {
                if (thisMonth && p.date.isBefore(month)) return false;
                return switch (status) {
                  'owing' => !p.cancelled && p.balanceCents > 0,
                  'all' => true,
                  _ => p.status == status,
                };
              }).toList();
              final owed = list.where((p) => !p.cancelled).fold<int>(0, (s, p) => s + p.balanceCents);
              final bought = list.where((p) => !p.cancelled && !p.date.isBefore(month)).fold<int>(0, (s, p) => s + p.totalCents);
              return ListView(padding: const EdgeInsets.only(bottom: 88), children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(children: [
                    Expanded(child: Kpi('Still to pay suppliers', app.money(owed), color: owed > 0 ? Colors.orange.shade50 : null)),
                    Expanded(child: Kpi('Bought this month', app.money(bought))),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.sync_alt),
                    label: const Text("Add a supplier's Mudalali invoice"),
                    onPressed: () => importInvoice(app),
                  ),
                ),
                if (list.isEmpty)
                  const EmptyState(Icons.add_shopping_cart, 'Nothing here yet.\nWhen you buy goods, add them here. Your count goes up and you can see what you still owe.'),
                for (final p in list)
                  ListTile(
                    leading: CircleAvatar(backgroundColor: brandSecondary.withValues(alpha: 0.15), child: const Icon(Icons.local_shipping, color: brandPrimary, size: 20)),
                    title: Row(children: [
                      Expanded(child: Text(p.supplierName, style: const TextStyle(fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis)),
                      Text(app.money(p.totalCents), style: TextStyle(fontWeight: FontWeight.w600, decoration: p.cancelled ? TextDecoration.lineThrough : null)),
                    ]),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(children: [
                        Expanded(child: Text([p.number, if (p.billRef.isNotEmpty) 'bill ${p.billRef}', _df.format(p.date)].join(' · '), overflow: TextOverflow.ellipsis)),
                        StatusChip(p.status == 'To pay' ? 'Unpaid' : p.status),
                      ]),
                    ),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PurchaseDetail(id: p.id))),
                  ),
              ]);
            },
          ),
        ),
      ]),
    );
  }
}

class PurchaseDetail extends StatelessWidget {
  final String id;
  const PurchaseDetail({super.key, required this.id});
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return FutureBuilder(
      key: ValueKey(app.rev),
      future: () async {
        return (await app.repo.purchase(id), await app.repo.purchaseItems(id), await app.repo.purchasePayments(id));
      }(),
      builder: (context, snap) {
        if (!snap.hasData) return const Scaffold(body: Center(child: CircularProgressIndicator()));
        final (p, items, pays) = snap.data!;
        final pu = p!;
        return Scaffold(
          appBar: AppBar(title: Text(pu.number), actions: [
            if (!pu.cancelled)
              IconButton(
                tooltip: 'Cancel this',
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  if (!await confirm(context, 'Cancel ${pu.number}?', 'Use this if it was entered by mistake. Your count goes back down and its payments are removed.', ok: 'Cancel it', danger: true)) return;
                  if (!context.mounted) return;
                  final ok = await managerApproval(context, 'Cancel this');
                  if (ok == null) return;
                  await app.repo.cancelPurchase(pu.id, app.staff!.id, ok.id);
                  app.changed();
                },
              ),
          ]),
          bottomNavigationBar: pu.cancelled || pu.balanceCents <= 0
              ? null
              : SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                      icon: const Icon(Icons.payments),
                      label: Text('Pay supplier  ·  ${app.money(pu.balanceCents)} owed'),
                      onPressed: () async {
                        final r = await askPayment(context, 'Pay ${pu.supplierName}', suggestedCents: pu.balanceCents, amountLabel: 'Amount paid', message: 'Still owed: ${app.money(pu.balanceCents)}');
                        if (r == null) return;
                        try {
                          await app.repo.addPurchasePayment(pu.id, method: r.choice.method, amountCents: r.cents, reference: r.choice.reference, shiftId: app.shift?.id, staffId: app.staff!.id);
                          app.changed();
                        } on PosException catch (e) {
                          if (context.mounted) toast(context, e.message, error: true);
                        }
                      },
                    ),
                  ),
                ),
          body: ListView(padding: const EdgeInsets.all(12), children: [
            Card(
              child: ListTile(
                title: Text(pu.supplierName, style: Theme.of(context).textTheme.titleLarge),
                subtitle: Text([_df.format(pu.date), if (pu.billRef.isNotEmpty) 'Supplier bill ${pu.billRef}', if (pu.notes.isNotEmpty) pu.notes].join('\n')),
                trailing: StatusChip(pu.status == 'To pay' ? 'Unpaid' : pu.status),
              ),
            ),
            Card(
              child: Column(children: [
                for (final i in items)
                  ListTile(
                    dense: true,
                    title: Text(i['description'] as String),
                    subtitle: Text('${qtyText((i['qty'] as num).toDouble(), i['unit'] as String)} × ${amount(i['unit_cost_cents'] as int)}'),
                    trailing: Text(amount(i['line_total_cents'] as int), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(children: [
                    if (pu.discountCents > 0) _row('Discount', '-${amount(pu.discountCents)}'),
                    _row('Total', app.money(pu.totalCents), bold: true),
                    _row('Paid', app.money(pu.paidCents)),
                    _row('Still owed', app.money(pu.balanceCents), bold: true),
                  ]),
                ),
              ]),
            ),
            if (pays.isNotEmpty)
              Card(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Padding(padding: EdgeInsets.fromLTRB(16, 12, 16, 0), child: Text('Payments', style: TextStyle(fontWeight: FontWeight.bold))),
                  for (final x in pays)
                    ListTile(
                      dense: true,
                      leading: Icon(paymentIcon(x['method'] as String)),
                      title: Text('${paymentLabels[x['method']] ?? x['method']}  ·  ${app.money(x['amount_cents'] as int)}'),
                      subtitle: Text([_df.format(DateTime.parse(x['created_at'] as String).toLocal()), x['reference'] as String].where((s) => s.isNotEmpty).join(' · ')),
                    ),
                ]),
              ),
          ]),
        );
      },
    );
  }

  Widget _row(String k, String v, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(k, style: TextStyle(fontWeight: bold ? FontWeight.bold : null)),
          Text(v, style: TextStyle(fontWeight: bold ? FontWeight.bold : null)),
        ]),
      );
}

/// Enter what was bought, from whom, and how much was paid now.
class PurchaseEditor extends StatefulWidget {
  final Supplier? supplier;
  const PurchaseEditor({super.key, this.supplier});
  @override
  State<PurchaseEditor> createState() => _PurchaseEditorState();
}

class _PurchaseEditorState extends State<PurchaseEditor> {
  Supplier? supplier;
  late final name = TextEditingController(text: widget.supplier?.name);
  final billRef = TextEditingController();
  final discount = TextEditingController();
  final notes = TextEditingController();
  final paid = TextEditingController();
  final pay = PaymentChoice();
  DateTime date = DateTime.now();
  final lines = <PurchaseLine>[];
  bool paidInFull = true;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    supplier = widget.supplier;
  }

  int get total => lines.fold<int>(0, (s, l) => s + l.totalCents) - toCents(discount.text);

  Future<void> chooseSupplier(AppState app) async {
    final list = await app.repo.suppliers();
    if (!mounted) return;
    final s = await showModalBottomSheet<Supplier>(
      context: context,
      showDragHandle: true,
      builder: (c) => ListView(shrinkWrap: true, children: [
        if (list.isEmpty) const EmptyState(Icons.local_shipping, 'No saved suppliers yet. Type the name, it will be saved.'),
        for (final x in list) ListTile(title: Text(x.name), subtitle: Text(x.phone), onTap: () => Navigator.pop(c, x)),
      ]),
    );
    if (s == null) return;
    setState(() {
      supplier = s;
      name.text = s.name;
    });
  }

  Future<void> addProduct(AppState app) async {
    final products = await app.repo.products(includeHidden: false);
    if (!mounted) return;
    final p = await showModalBottomSheet<Product>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) {
        var q = '';
        return StatefulBuilder(builder: (c, set) {
          final shown = products.where((p) => q.isEmpty || p.name.toLowerCase().contains(q.toLowerCase()) || p.barcode == q).toList();
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.8,
            builder: (_, sc) => Column(children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: TextField(autofocus: true, decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search items'), onChanged: (v) => set(() => q = v)),
              ),
              Expanded(
                child: ListView(controller: sc, children: [
                  for (final p in shown) ListTile(title: Text(p.name), subtitle: Text('Cost ${amount(p.costCents)}'), onTap: () => Navigator.pop(c, p)),
                ]),
              ),
            ]),
          );
        });
      },
    );
    if (p == null) return;
    final l = PurchaseLine(product: p, description: p.name, unit: p.unit, unitCostCents: p.costCents);
    if (await editLine(l, isNew: true)) setState(() => lines.add(l));
  }

  /// Scan each box that came in, and type how many and what it cost.
  Future<void> scanItems(AppState app) => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ScanScreen(
            title: 'Scan what you bought',
            onCode: (c, code) async {
              final p = await findOrAddItem(c, app, code);
              if (p == null || !mounted) return null;
              final l = PurchaseLine(product: p, description: p.name, unit: p.unit, unitCostCents: p.costCents);
              if (!await editLine(l, isNew: true) || !mounted) return null;
              setState(() => lines.add(l));
              return '${p.name}  ·  ${qtyText(l.qty, l.unit)}';
            },
          ),
        ),
      );

  Future<bool> editLine(PurchaseLine l, {bool isNew = false}) async {
    final desc = TextEditingController(text: l.description);
    final qty = TextEditingController(text: isNew ? '' : qtyText(l.qty, 'each'));
    final cost = TextEditingController(text: l.unitCostCents == 0 ? '' : fromCents(l.unitCostCents));
    final r = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(l.product?.name ?? (isNew ? 'Add a line' : 'Edit line')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          if (l.product == null) TextField(controller: desc, autofocus: true, decoration: const InputDecoration(labelText: 'What was bought')),
          if (l.product == null) const SizedBox(height: 12),
          Row(children: [
            Expanded(child: TextField(controller: qty, autofocus: l.product != null, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: 'How many${l.unit == 'each' ? '' : ' (${l.unit})'}'))),
            const SizedBox(width: 12),
            Expanded(child: TextField(controller: cost, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: moneyInput, decoration: const InputDecoration(labelText: 'Cost each'))),
          ]),
        ]),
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
    final q = double.tryParse(qty.text.trim()) ?? 0;
    if (r != 'ok' || q <= 0 || (l.product == null && desc.text.trim().isEmpty)) return false;
    setState(() {
      l.description = l.product?.name ?? desc.text.trim();
      l.qty = round3(q);
      l.unitCostCents = toCents(cost.text);
    });
    return true;
  }

  Future<void> save(AppState app) async {
    setState(() => saving = true);
    try {
      var s = supplier;
      if (s == null && name.text.trim().isNotEmpty) {
        final existing = (await app.repo.suppliers()).where((x) => x.name.toLowerCase() == name.text.trim().toLowerCase()).firstOrNull;
        s = existing ?? await app.repo.saveSupplier(Supplier(id: newId(), name: name.text.trim()));
      }
      final p = await app.repo.savePurchase(
        supplier: s, supplierName: name.text, billRef: billRef.text, date: date, lines: lines, discountCents: toCents(discount.text),
        notes: notes.text.trim(), paidCents: paidInFull ? total : toCents(paid.text), method: pay.method, reference: pay.reference,
        shiftId: app.shift?.id, staffId: app.staff!.id,
      );
      app.changed();
      if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => PurchaseDetail(id: p.id)));
    } on PosException catch (e) {
      setState(() => saving = false);
      if (mounted) toast(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: const Text('Goods you bought')),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: saving ? null : () => save(app),
            child: Text('Save  ·  ${app.money(total)}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ),
        ),
      ),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        const Text('Add what you bought. Your count goes up and the cost is updated, so your profit is right.', style: TextStyle(color: Colors.grey)),
        const SizedBox(height: 12),
        TextField(
          controller: name,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: 'Supplier *',
            suffixIcon: IconButton(tooltip: 'Saved suppliers', icon: const Icon(Icons.local_shipping), onPressed: () => chooseSupplier(app)),
          ),
          onChanged: (_) => supplier = null,
        ),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: TextField(controller: billRef, decoration: const InputDecoration(labelText: 'Their bill number'))),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () async {
                final d = await showDatePicker(context: context, initialDate: date, firstDate: DateTime(2020), lastDate: DateTime(2100));
                if (d != null) setState(() => date = d);
              },
              icon: const Icon(Icons.event),
              label: Text(_df.format(date)),
            ),
          ),
        ]),
        const SizedBox(height: 16),
        const Text('What did you buy?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        Row(children: [
          if (app.features.barcode) ...[
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(60), backgroundColor: brandSecondary, foregroundColor: brandPrimary),
                onPressed: () => scanItems(app),
                icon: const Icon(Icons.qr_code_scanner, size: 26),
                label: const Text('Scan', style: TextStyle(fontSize: 16)),
              ),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(60), backgroundColor: Colors.white),
              onPressed: () => addProduct(app),
              icon: const Icon(Icons.touch_app, size: 26),
              label: const Text('Choose item', style: TextStyle(fontSize: 16)),
            ),
          ),
        ]),
        Center(
          child: TextButton.icon(
            onPressed: () async {
              final l = PurchaseLine(description: '');
              if (await editLine(l, isNew: true)) setState(() => lines.add(l));
            },
            icon: const Icon(Icons.edit_note),
            label: const Text('Type something else'),
          ),
        ),
        if (lines.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No items yet.', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey))),
        for (final l in lines)
          Card(
            margin: const EdgeInsets.symmetric(vertical: 3),
            child: ListTile(
              onTap: () => editLine(l),
              title: Text(l.description),
              subtitle: Text('${qtyText(l.qty, l.unit)} × ${amount(l.unitCostCents)}'),
              trailing: Text(amount(l.totalCents), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            ),
          ),
        const SizedBox(height: 12),
        TextField(controller: discount, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: moneyInput, decoration: const InputDecoration(labelText: 'Discount from supplier'), onChanged: (_) => setState(() {})),
        const SizedBox(height: 16),
        Text('Payment', style: Theme.of(context).textTheme.titleMedium),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Paid in full now'),
          subtitle: const Text('Turn off if you will pay later or paid only part'),
          value: paidInFull,
          onChanged: (v) => setState(() => paidInFull = v),
        ),
        if (!paidInFull)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TextField(controller: paid, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: moneyInput, decoration: const InputDecoration(labelText: 'Paid now (leave empty if nothing)'), onChanged: (_) => setState(() {})),
          ),
        if (paidInFull || toCents(paid.text) > 0) PaymentPicker(value: pay),
        const SizedBox(height: 12),
        TextField(controller: notes, decoration: const InputDecoration(labelText: 'Note (optional)')),
      ]),
    );
  }
}


/// Picks a Mudalali invoice file that a supplier sent (WhatsApp, email…) and adds it as a purchase:
/// stock goes up and the amount owed to the supplier is recorded.
Future<void> importKadeInvoice(BuildContext context, AppState app) async {
  final f = await FilePicker.pickFile();
  if (f == null) return;
  try {
    final p = await app.repo.importSupplierInvoice(utf8.decode(await f.readAsBytes()), staffId: app.staff!.id, shiftId: app.shift?.id);
    app.changed();
    if (!context.mounted) return;
    toast(context, 'Added ${p.billRef} from ${p.supplierName}: your count is updated');
    Navigator.push(context, MaterialPageRoute(builder: (_) => PurchaseDetail(id: p.id)));
  } catch (e) {
    if (context.mounted) toast(context, e.toString(), error: true);
  }
}
