import 'ui.dart';
import 'package:provider/provider.dart';

import '../data/industries.dart';
import '../data/models.dart';
import '../data/repo.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'dashboard.dart';
import 'monthly_costs.dart';
import 'payment_picker.dart';

/// Money going out: rent, bills, salaries, supplier payments.
class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});
  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final end = DateTime(month.year, month.month + 1);
    return Scaffold(
      appBar: AppBar(title: const Text('Expenses')),
      floatingActionButton: FloatingActionButton.extended(onPressed: () => addExpense(context, app), icon: const Icon(Icons.add), label: const Text('Add expense')),
      body: FutureBuilder(
        key: ValueKey('${app.rev}-$month'),
        future: app.repo.expensesBetween(month, end),
        builder: (_, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final list = snap.data!;
          final total = list.fold<int>(0, (s, e) => s + e.amountCents);
          final byCat = <String, int>{};
          for (final e in list) {
            byCat[e.category] = (byCat[e.category] ?? 0) + e.amountCents;
          }
          return ListView(padding: const EdgeInsets.only(bottom: 88), children: [
            Row(children: [
              IconButton(onPressed: () => setState(() => month = DateTime(month.year, month.month - 1)), icon: const Icon(Icons.chevron_left)),
              Expanded(child: Text(uiDate('MMMM yyyy').format(month), textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium)),
              IconButton(
                onPressed: end.isAfter(DateTime.now()) ? null : () => setState(() => month = DateTime(month.year, month.month + 1)),
                icon: const Icon(Icons.chevron_right),
              ),
            ]),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: Kpi('Spent this month', app.money(total))),
            if (app.isManager)
              FlatCard(
                margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                color: mint,
                border: const Color(0xFFCFE6E3),
                child: ListTile(
                  leading: const Icon(Icons.event_repeat, color: inkTeal),
                  title: Text(list.any((e) => e.id.startsWith('monthly:')) ? 'Change monthly costs' : 'Fill in monthly costs', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text([for (final n in app.config!.costNames.take(3)) tr(n)].join(', ')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => MonthlyCostsScreen(month: month))),
                ),
              ),
            if (byCat.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final e in (byCat.entries.toList()..sort((a, b) => b.value.compareTo(a.value))))
                    Chip(label: Text('${tr(e.key)}  ${amount(e.value)}'), visualDensity: VisualDensity.compact),
                ]),
              ),
            if (list.isEmpty) const EmptyState(Icons.receipt_outlined, 'No expenses this month.'),
            for (final e in list)
              ListTile(
                leading: const CircleAvatar(child: Icon(Icons.south_west, size: 18)),
                title: Text(e.description.isEmpty ? e.category : '${e.category} · ${e.description}'),
                subtitle: Text(e.id.startsWith('monthly:') ? 'Monthly cost' : '${uiDate('d MMM, h:mm a').format(e.createdAt)} · ${paymentLabels[e.method] ?? e.method}'),
                trailing: Text(amount(e.amountCents), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                onLongPress: () async {
                  if (!await confirm(context, 'Delete this expense?', '${e.category} ${app.money(e.amountCents)}', ok: 'Delete', danger: true)) return;
                  await app.repo.deleteExpense(e.id, app.staff!.id);
                  app.changed();
                },
              ),
          ]);
        },
      ),
    );
  }
}

Future<void> addExpense(BuildContext context, AppState app, {Supplier? supplier}) async {
  final amt = TextEditingController();
  final desc = TextEditingController(text: supplier == null ? '' : supplier.name);
  var cat = supplier == null ? 'Electricity' : 'Goods';
  final pay = PaymentChoice();
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => StatefulBuilder(
      builder: (d, set) => AlertDialog(
        title: Text(supplier == null ? 'Add expense' : 'Pay ${supplier.name}'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: amt, autofocus: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: moneyInput, decoration: InputDecoration(labelText: tr('Amount'))),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: cat,
              decoration: InputDecoration(labelText: tr('What for')),
              items: [for (final c in {...expenseCategories, ...app.config!.costNames}) DropdownMenuItem(value: c, child: Text(c))],
              onChanged: (v) => set(() => cat = v!),
            ),
            const SizedBox(height: 12),
            TextField(controller: desc, decoration: InputDecoration(labelText: tr('Note (optional)'))),
            const SizedBox(height: 12),
            const Align(alignment: Alignment.centerLeft, child: Text('Paid by')),
            const SizedBox(height: 6),
            PaymentPicker(value: pay, onChanged: () => set(() {})),
            if (app.shift != null && pay.method == 'cash')
              const Padding(padding: EdgeInsets.only(top: 8), child: Text('Cash is taken from the drawer for this shift.', style: TextStyle(color: Colors.grey))),
          ]),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Save'))],
      ),
    ),
  );
  if (ok != true) return;
  try {
    await app.repo.addExpense(category: cat, description: [desc.text.trim(), if (pay.reference.isNotEmpty) pay.reference].where((s) => s.isNotEmpty).join(' · '), amountCents: toCents(amt.text), method: pay.method, shiftId: app.shift?.id, supplierId: supplier?.id, staffId: app.staff!.id);
    app.changed();
  } on PosException catch (e) {
    if (context.mounted) toast(context, e.message, error: true);
  }
}
