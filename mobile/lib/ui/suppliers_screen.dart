import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../data/repo.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'purchases_screen.dart';

class SuppliersScreen extends StatelessWidget {
  const SuppliersScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: const Text('Suppliers')),
      floatingActionButton: FloatingActionButton(onPressed: () => editSupplier(context, app, null), child: const Icon(Icons.add)),
      body: FutureBuilder(
        key: ValueKey(app.rev),
        future: app.repo.suppliers(),
        builder: (_, snap) {
          final list = snap.data ?? [];
          if (snap.hasData && list.isEmpty) return const EmptyState(Icons.local_shipping, 'No suppliers yet.\nAdd the people and companies you buy from.');
          return ListView(children: [
            for (final s in list)
              ListTile(
                leading: const CircleAvatar(child: Icon(Icons.local_shipping, size: 18)),
                title: Text(s.name),
                subtitle: Text([s.phone, s.note].where((x) => x.isNotEmpty).join(' · ')),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SupplierDetail(s))),
              ),
          ]);
        },
      ),
    );
  }
}

Future<void> editSupplier(BuildContext context, AppState app, Supplier? s) async {
  final name = TextEditingController(text: s?.name);
  final phone = TextEditingController(text: s?.phone);
  final email = TextEditingController(text: s?.email);
  final address = TextEditingController(text: s?.address);
  final note = TextEditingController(text: s?.note);
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(s == null ? 'New supplier' : 'Edit supplier'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, autofocus: true, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Name')),
          const SizedBox(height: 12),
          TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone')),
          const SizedBox(height: 12),
          TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email')),
          const SizedBox(height: 12),
          TextField(controller: address, decoration: const InputDecoration(labelText: 'Address')),
          const SizedBox(height: 12),
          TextField(controller: note, decoration: const InputDecoration(labelText: 'What they supply / note')),
        ]),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Save'))],
    ),
  );
  if (ok != true || name.text.trim().isEmpty) return;
  await app.repo.saveSupplier(Supplier(id: s?.id ?? newId(), name: name.text.trim(), phone: phone.text.trim(), email: email.text.trim(), address: address.text.trim(), note: note.text.trim()));
  app.changed();
}

class SupplierDetail extends StatelessWidget {
  final Supplier s;
  const SupplierDetail(this.s, {super.key});
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final df = DateFormat('d MMM yyyy');
    return Scaffold(
      appBar: AppBar(title: Text(s.name), actions: [
        IconButton(tooltip: 'Edit', icon: const Icon(Icons.edit), onPressed: () async {
          await editSupplier(context, app, s);
          if (context.mounted) Navigator.pop(context);
        }),
        IconButton(tooltip: 'Delete', icon: const Icon(Icons.delete_outline), onPressed: () async {
          if (!await confirm(context, 'Delete ${s.name}?', 'Past payments and deliveries are kept.', ok: 'Delete', danger: true)) return;
          await app.repo.deleteSupplier(s.id);
          app.changed();
          if (context.mounted) Navigator.pop(context);
        }),
      ]),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PurchaseEditor(supplier: s))),
        icon: const Icon(Icons.add_shopping_cart),
        label: const Text('Goods you bought'),
      ),
      body: FutureBuilder(
        key: ValueKey(app.rev),
        future: app.repo.supplierHistory(s),
        builder: (_, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final h = snap.data!;
          final paid = h.payments.fold<int>(0, (x, e) => x + e.amountCents);
          return ListView(padding: const EdgeInsets.only(bottom: 88), children: [
            ListTile(title: Text([s.phone, s.email].where((x) => x.isNotEmpty).join(' · ')), subtitle: Text([s.address, s.note].where((x) => x.isNotEmpty).join('\n'))),
            FutureBuilder(
              future: app.repo.purchases(supplierId: s.id),
              builder: (_, ps) {
                final list = ps.data ?? const <Purchase>[];
                final owed = list.where((p) => !p.cancelled).fold<int>(0, (x, p) => x + p.balanceCents);
                return Column(children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Row(children: [
                      Expanded(child: Kpi('You owe ${s.name}', app.money(owed), color: owed > 0 ? Colors.orange.shade50 : null)),
                      Expanded(child: Kpi('Other payments', app.money(paid))),
                    ]),
                  ),
                  ListTile(
                    leading: const Icon(Icons.receipt_long),
                    title: Text('Purchases and bills (${list.length})'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PurchasesScreen(supplier: s))),
                  ),
                ]);
              },
            ),
            const Padding(padding: EdgeInsets.fromLTRB(16, 16, 16, 4), child: Text('Payments', style: TextStyle(fontWeight: FontWeight.bold))),
            if (h.payments.isEmpty) const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: Text('None yet', style: TextStyle(color: Colors.grey))),
            for (final e in h.payments)
              ListTile(dense: true, title: Text('${e.category}${e.description.isEmpty ? '' : ' · ${e.description}'}'), subtitle: Text(df.format(e.createdAt)), trailing: Text(amount(e.amountCents))),
            const Padding(padding: EdgeInsets.fromLTRB(16, 16, 16, 4), child: Text('Goods received', style: TextStyle(fontWeight: FontWeight.bold))),
            if (h.deliveries.isEmpty) const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: Text('Add goods with this supplier\'s name to see it here.', style: TextStyle(color: Colors.grey))),
            for (final d in h.deliveries)
              ListTile(
                dense: true,
                title: Text('${d['name'] ?? 'Item'}  +${qtyText((d['qty'] as num).toDouble(), (d['unit'] as String?) ?? 'each')}'),
                subtitle: Text('${df.format(DateTime.parse(d['created_at'] as String).toLocal())} · ${d['note']}'),
              ),
          ]);
        },
      ),
    );
  }
}
