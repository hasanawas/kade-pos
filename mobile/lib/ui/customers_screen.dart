import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'payment_picker.dart';

class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key});
  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  String q = '';
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: const Text('Customers and credit')),
      floatingActionButton: FloatingActionButton(onPressed: () => edit(app, null), child: const Icon(Icons.person_add)),
      body: FutureBuilder(
        key: ValueKey(app.rev),
        future: Future.wait([app.repo.customers(), app.repo.customerBalances()]),
        builder: (_, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final list = snap.data![0] as List<Customer>;
          final bal = snap.data![1] as Map<String, int>;
          final owed = bal.values.where((v) => v > 0).fold(0, (s, v) => s + v);
          final shown = list.where((c) => q.isEmpty || c.name.toLowerCase().contains(q.toLowerCase()) || c.phone.contains(q)).toList();
          return ListView(children: [
            Padding(padding: const EdgeInsets.all(8), child: Kpi('Owed to the shop', app.money(owed))),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Name or phone'), onChanged: (v) => setState(() => q = v))),
            for (final c in shown)
              ListTile(
                title: Text(c.name),
                subtitle: c.phone.isEmpty ? null : Text(c.phone),
                trailing: Text(amount(bal[c.id] ?? 0), style: TextStyle(fontWeight: FontWeight.bold, color: (bal[c.id] ?? 0) > 0 ? Colors.red.shade700 : null)),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CustomerDetail(customer: c))),
              ),
            const SizedBox(height: 80),
          ]);
        },
      ),
    );
  }

  Future<void> edit(AppState app, Customer? c) => editCustomer(context, app, c);
}

Future<void> editCustomer(BuildContext context, AppState app, Customer? c) async {
  final name = TextEditingController(text: c?.name);
  final phone = TextEditingController(text: c?.phone);
  final email = TextEditingController(text: c?.email);
  final address = TextEditingController(text: c?.address);
  final limit = TextEditingController(text: c == null || c.creditLimitCents == 0 ? '' : fromCents(c.creditLimitCents));
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(c == null ? 'New customer' : 'Edit customer'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, autofocus: true, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Name')),
        const SizedBox(height: 12),
        TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone')),
        const SizedBox(height: 12),
        TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email (for invoices)')),
        const SizedBox(height: 12),
        TextField(controller: address, maxLines: 2, minLines: 1, decoration: const InputDecoration(labelText: 'Address (for invoices)')),
        const SizedBox(height: 12),
        TextField(controller: limit, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Credit limit (empty = no limit)')),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Save'))],
    ),
  );
  if (ok != true || name.text.trim().isEmpty) return;
  await app.repo.saveCustomer(id: c?.id, name: name.text.trim(), phone: phone.text.trim(), email: email.text.trim(), address: address.text.trim(), creditLimitCents: toCents(limit.text));
  app.changed();
}

class CustomerDetail extends StatelessWidget {
  final Customer customer;
  const CustomerDetail({super.key, required this.customer});
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: Text(customer.name), actions: [IconButton(onPressed: () => editCustomer(context, app, customer), icon: const Icon(Icons.edit))]),
      body: FutureBuilder<List<Map<String, Object?>>>(
        key: ValueKey(app.rev),
        future: app.repo.ledger(customer.id),
        builder: (_, snap) {
          final rows = snap.data ?? [];
          var run = 0;
          final withBal = [for (final r in rows) (r, run += r['amount_cents'] as int)].reversed.toList();
          return ListView(children: [
            Padding(padding: const EdgeInsets.all(8), child: Kpi('Owes the shop', app.money(run), color: run > 0 ? Colors.orange.shade50 : null)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: FilledButton.icon(
                icon: const Icon(Icons.payments),
                label: const Text('Record a repayment'),
                onPressed: () async {
                  final v = await askPayment(context, 'Repayment from ${customer.name}', suggestedCents: run, message: 'Owes ${app.money(run)}');
                  if (v == null) return;
                  try {
                    await app.repo.recordRepayment(customer.id, v.cents, app.staff!.id, customer.name, method: v.choice.method, reference: v.choice.reference);
                    app.changed();
                  } catch (e) {
                    if (context.mounted) toast(context, e.toString(), error: true);
                  }
                },
              ),
            ),
            for (final (r, bal) in withBal)
              ListTile(
                dense: true,
                title: Text(r['note'] as String),
                subtitle: Text(DateFormat('d MMM yyyy').format(DateTime.parse(r['created_at'] as String).toLocal())),
                trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(amount(r['amount_cents'] as int), style: TextStyle(color: (r['amount_cents'] as int) < 0 ? brandPrimary : null, fontWeight: FontWeight.w600)),
                  Text('bal ${amount(bal)}', style: const TextStyle(fontSize: 11)),
                ]),
              ),
          ]);
        },
      ),
    );
  }
}
