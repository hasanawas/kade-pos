import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'invoices_screen.dart';
import 'payment_picker.dart';

class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key});
  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  String q = '';
  String show = 'all'; // all, shops, public, owing
  String? route;
  bool byOwed = false;
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final wholesale = app.features.wholesale;
    return Scaffold(
      appBar: AppBar(title: Text(wholesale ? 'Customers and shops' : 'Customers and credit'), actions: [
        IconButton(
          tooltip: byOwed ? 'Sort by name' : 'Who owes most first',
          icon: Icon(byOwed ? Icons.sort_by_alpha : Icons.trending_down),
          onPressed: () => setState(() => byOwed = !byOwed),
        ),
      ]),
      floatingActionButton: FloatingActionButton(onPressed: () => edit(app, null), child: const Icon(Icons.person_add)),
      body: FutureBuilder(
        key: ValueKey(app.rev),
        future: Future.wait([app.repo.customers(), app.repo.customerBalances(), app.repo.invoiceBalancesByCustomer()]),
        builder: (_, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final list = snap.data![0] as List<Customer>;
          final credit = snap.data![1] as Map<String, int>;
          final invs = snap.data![2] as Map<String, int>;
          final bal = {for (final c in list) c.id: (credit[c.id] ?? 0) + (invs[c.id] ?? 0)};
          final owed = bal.values.where((v) => v > 0).fold(0, (s, v) => s + v);
          final routes = {for (final c in list) if (c.route.isNotEmpty) c.route}.toList()..sort();
          final shown = list.where((c) {
            if (q.isNotEmpty && !(c.name.toLowerCase().contains(q.toLowerCase()) || c.phone.contains(q))) return false;
            if (route != null && c.route != route) return false;
            return switch (show) {
              'shops' => c.isShop,
              'public' => !c.isShop,
              'owing' => (bal[c.id] ?? 0) > 0,
              _ => true,
            };
          }).toList();
          if (byOwed) shown.sort((a, b) => (bal[b.id] ?? 0).compareTo(bal[a.id] ?? 0));
          return ListView(children: [
            Padding(padding: const EdgeInsets.all(8), child: Kpi('Customers owe you', app.money(owed))),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Name or phone'), onChanged: (v) => setState(() => q = v))),
            SizedBox(
              height: 48,
              child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8), children: [
                for (final o in [('all', 'All'), if (wholesale) ('shops', 'Shops'), if (wholesale) ('public', 'Public'), ('owing', 'Owes money')])
                  Padding(padding: const EdgeInsets.all(4), child: FilterChip(label: Text(o.$2), selected: show == o.$1, onSelected: (_) => setState(() => show = o.$1))),
                for (final r in routes)
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: FilterChip(avatar: const Icon(Icons.route, size: 16), label: Text(r), selected: route == r, onSelected: (v) => setState(() => route = v ? r : null)),
                  ),
              ]),
            ),
            for (final c in shown)
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: (c.isShop ? brandSecondary : brandPrimary).withValues(alpha: 0.12),
                  child: Icon(c.isShop ? Icons.storefront : Icons.person, color: c.isShop ? brandSecondary : brandPrimary),
                ),
                title: Text(c.name),
                subtitle: Text([if (c.phone.isNotEmpty) c.phone, if (c.route.isNotEmpty) c.route, if (c.isShop) 'wholesale prices'].join(' · ')),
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
  final route = TextEditingController(text: c?.route);
  var shop = c?.isShop ?? app.features.wholesale;
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => StatefulBuilder(builder: (d, setD) => AlertDialog(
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
        if (app.features.wholesale) ...[
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: shop,
            onChanged: (v) => setD(() => shop = v),
            title: const Text('Shop or business'),
            subtitle: const Text('Gets wholesale prices'),
          ),
          TextField(controller: route, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Route or area (optional)', hintText: 'e.g. Kandy')),
        ],
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Save'))],
    )),
  );
  if (ok != true || name.text.trim().isEmpty) return;
  await app.repo.saveCustomer(id: c?.id, name: name.text.trim(), phone: phone.text.trim(), email: email.text.trim(), address: address.text.trim(), creditLimitCents: toCents(limit.text),
      priceTier: shop ? 'wholesale' : 'retail', route: route.text.trim());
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
          void newDoc(InvoiceKind k) => Navigator.push(context, MaterialPageRoute(builder: (_) => InvoiceEditor(kind: k, customer: customer)));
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
            if (app.features.invoices)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: Row(children: [
                  if (app.features.orders) Expanded(child: OutlinedButton.icon(icon: const Icon(Icons.assignment), label: const Text('New order'), onPressed: () => newDoc(InvoiceKind.salesOrder))),
                  if (app.features.orders) const SizedBox(width: 8),
                  Expanded(child: OutlinedButton.icon(icon: const Icon(Icons.description), label: const Text('New invoice'), onPressed: () => newDoc(InvoiceKind.invoice))),
                ]),
              ),
            if (app.features.invoices)
              FutureBuilder(
                future: app.repo.invoices(),
                builder: (_, s2) {
                  final mine = (s2.data ?? []).where((i) => i.customerId == customer.id).toList();
                  if (mine.isEmpty) return const SizedBox.shrink();
                  return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Padding(padding: EdgeInsets.fromLTRB(16, 16, 16, 4), child: Text('Invoices and orders', style: TextStyle(fontWeight: FontWeight.bold, color: brandPrimary))),
                    for (final i in mine.take(20))
                      ListTile(
                        dense: true,
                        leading: Icon(docIcon(i.kind), color: brandPrimary),
                        title: Text('${i.number} · ${app.money(i.totalCents)}'),
                        subtitle: Text(DateFormat('d MMM yyyy').format(i.issueDate)),
                        trailing: StatusChip(i.status),
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => InvoiceDetail(id: i.id))),
                      ),
                  ]);
                },
              ),
            if (withBal.isNotEmpty) const Padding(padding: EdgeInsets.fromLTRB(16, 16, 16, 4), child: Text('Credit book', style: TextStyle(fontWeight: FontWeight.bold, color: brandPrimary))),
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
