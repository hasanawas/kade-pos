import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/models.dart';
import '../data/repo.dart';
import '../state/app_state.dart';
import 'common.dart';

class StockScreen extends StatelessWidget {
  /// 0 how many are left, 1 add stock, 2 history.
  final int initialTab;
  const StockScreen({super.key, this.initialTab = 0});
  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      initialIndex: initialTab,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Items left'),
          actions: [
            IconButton(
              tooltip: 'Low item warnings',
              icon: const Icon(Icons.notifications_active_outlined),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StockAlertSettings())),
            ),
          ],
          bottom: const TabBar(tabs: [Tab(text: 'Left'), Tab(text: 'Add'), Tab(text: 'History')]),
        ),
        body: const TabBarView(children: [_Levels(), _Receive(), _History()]),
      ),
    );
  }
}

class _Levels extends StatefulWidget {
  const _Levels();
  @override
  State<_Levels> createState() => _LevelsState();
}

class _LevelsState extends State<_Levels> {
  bool lowOnly = false;
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final cfg = app.config!;
    return FutureBuilder(
      key: ValueKey(app.rev),
      future: Future.wait([app.repo.products(), app.repo.stockLevels(), app.repo.stockAlerts(cfg), app.repo.itemsLeft(cfg)]),
      builder: (_, snap) {
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final products = (snap.data![0] as List<Product>).where((p) => p.trackStock).toList();
        final levels = snap.data![1] as Map<String, double>;
        final alerts = snap.data![2] as List<StockAlert>;
        final all = snap.data![3] as List<StockAlert>;
        final value = products.fold(0, (s, p) => s + ((levels[p.id] ?? 0).clamp(0, double.infinity) * p.costCents).round());
        final shown = lowOnly ? alerts : all;
        final toOrder = alerts.where((a) => a.suggestOrder > 0).toList();
        return ListView(children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: Row(children: [
              Expanded(child: Kpi('What they cost you', app.money(value))),
              Expanded(child: Kpi('Buy soon', '${alerts.length}', color: alerts.isEmpty ? null : Colors.orange.shade50)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: SegmentedButton<bool>(
              segments: const [ButtonSegment(value: false, label: Text('All items')), ButtonSegment(value: true, label: Text('Buy soon'))],
              selected: {lowOnly},
              onSelectionChanged: (s) => setState(() => lowOnly = s.first),
            ),
          ),
          if (cfg.planDays > 0 && lowOnly)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text('Warns when few are left, or when they will finish within ${cfg.planDays} days.',
                  style: Theme.of(context).textTheme.bodySmall),
            ),
          for (final a in shown) _AlertTile(a, onTap: () => changeLeft(context, app, a.product, a.level)),
          if (shown.isEmpty) EmptyState(Icons.check_circle_outline, lowOnly ? 'Nothing is running low' : 'No items are counted yet. Open an item and type how many you have.'),
          if (lowOnly && toOrder.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: OutlinedButton.icon(
                icon: const Icon(Icons.share),
                label: const Text('Share order list'),
                onPressed: () => SharePlus.instance.share(ShareParams(text: orderListText(app, toOrder), subject: 'Order list')),
              ),
            ),
        ]);
      },
    );
  }

}

/// More came in, count again, damaged, or when to warn: everything about how many are left of one item.
Future<void> changeLeft(BuildContext context, AppState app, Product p, double current) async {
  final choice = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (c) => Column(mainAxisSize: MainAxisSize.min, children: [
      ListTile(title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.bold)), subtitle: Text('You have ${leftText(current, p.unit)}')),
      ListTile(leading: const Icon(Icons.add_box), title: const Text('More came in'), subtitle: const Text('Adds to what you have'), onTap: () => Navigator.pop(c, 'more')),
      ListTile(leading: const Icon(Icons.fact_check), title: const Text('I counted them'), subtitle: const Text('Type the right number'), onTap: () => Navigator.pop(c, 'count')),
      ListTile(leading: const Icon(Icons.delete_sweep), title: const Text('Some were damaged or thrown away'), onTap: () => Navigator.pop(c, 'wastage')),
      ListTile(leading: const Icon(Icons.notifications_active_outlined), title: const Text('Warn me when few are left'), subtitle: Text('Now: at ${leftText(p.reorderLevel, p.unit)}'), onTap: () => Navigator.pop(c, 'level')),
      const SizedBox(height: 12),
    ]),
  );
  if (choice == null || !context.mounted) return;
  if (choice == 'level') {
    final v = await askText(context, 'Warn me when ${p.name} is at or below', initial: numText(p.reorderLevel), number: true);
    final n = double.tryParse(v ?? '');
    if (n == null) return;
    await app.repo.setReorderLevels([p.id], n);
    app.changed();
    return;
  }
  final v = await askText(context, switch (choice) { 'more' => 'How many came in?', 'count' => 'How many are there?', _ => 'How many were lost?' }, number: true);
  final n = double.tryParse(v ?? '');
  if (n == null || n < 0) return;
  if (choice == 'more') {
    if (n > 0) await app.repo.receiveStock([(product: p, qty: n, costCents: 0)], '', '', app.staff!.id, updateCost: false);
    app.changed();
    return;
  }
  final note = choice == 'wastage' && context.mounted ? (await askText(context, 'Why?', hint: 'expired, broken, rats…') ?? '') : 'stock count';
  await app.repo.adjustStock(p, choice == 'count' ? n - current : -n, choice == 'count' ? 'adjustment' : 'wastage', note, app.staff!.id);
  app.changed();
}

class _Receive extends StatefulWidget {
  const _Receive();
  @override
  State<_Receive> createState() => _ReceiveState();
}

class _ReceiveState extends State<_Receive> {
  final supplier = TextEditingController();
  final invoice = TextEditingController();
  final lines = <({Product product, double qty, int costCents})>[];

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final total = lines.fold(0, (s, l) => s + (l.qty * l.costCents).round());
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text('Goods that came in', style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 12),
      TextField(
        controller: supplier,
        decoration: InputDecoration(
          labelText: 'Supplier (optional)',
          suffixIcon: IconButton(
            tooltip: 'Saved suppliers',
            icon: const Icon(Icons.local_shipping),
            onPressed: () async {
              final list = await app.repo.suppliers();
              if (!context.mounted) return;
              final pick = await showModalBottomSheet<String>(
                context: context,
                showDragHandle: true,
                builder: (c) => ListView(shrinkWrap: true, children: [
                  if (list.isEmpty) const EmptyState(Icons.local_shipping, 'No saved suppliers yet. Add them under More > Suppliers.'),
                  for (final x in list) ListTile(title: Text(x.name), subtitle: Text(x.phone), onTap: () => Navigator.pop(c, x.name)),
                ]),
              );
              if (pick != null) supplier.text = pick;
            },
          ),
        ),
      ),
      const SizedBox(height: 12),
      TextField(controller: invoice, decoration: const InputDecoration(labelText: 'Bill number (optional)')),
      const SizedBox(height: 12),
      for (final l in lines)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l.product.name),
          subtitle: Text('${qtyText(l.qty, l.product.unit)} × ${amount(l.costCents)}'),
          trailing: IconButton(icon: const Icon(Icons.close), onPressed: () => setState(() => lines.remove(l))),
        ),
      OutlinedButton.icon(onPressed: () => addLine(app), icon: const Icon(Icons.add), label: const Text('Add item')),
      const SizedBox(height: 16),
      Text('Invoice total ${app.money(total)}', style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 12),
      FilledButton(
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
        onPressed: lines.isEmpty
            ? null
            : () async {
                await app.repo.receiveStock(lines, supplier.text.trim(), invoice.text.trim(), app.staff!.id);
                setState(() {
                  lines.clear();
                  supplier.clear();
                  invoice.clear();
                });
                app.changed();
                if (context.mounted) toast(context, 'Added');
              },
        child: const Text('Save'),
      ),
    ]);
  }

  Future<void> addLine(AppState app) async {
    final products = (await app.repo.products()).where((p) => p.trackStock).toList();
    if (!mounted) return;
    final p = await showModalBottomSheet<Product>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) {
        var q = '';
        return StatefulBuilder(builder: (c, set) {
          final shown = products.where((p) => q.isEmpty || p.name.toLowerCase().contains(q.toLowerCase()) || p.barcode == q).toList();
          return SizedBox(
            height: MediaQuery.of(c).size.height * 0.75,
            child: Column(children: [
              Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: TextField(autofocus: true, decoration: const InputDecoration(prefixIcon: Icon(Icons.search)), onChanged: (v) => set(() => q = v))),
              Expanded(child: ListView(children: [for (final p in shown) ListTile(title: Text(p.name), onTap: () => Navigator.pop(c, p))])),
            ]),
          );
        });
      },
    );
    if (p == null || !mounted) return;
    final qty = double.tryParse(await askText(context, 'How many of ${p.name}', number: true) ?? '');
    if (qty == null || qty <= 0 || !mounted) return;
    final cost = await askText(context, 'Cost each', number: true, initial: fromCents(p.costCents));
    if (cost == null) return;
    setState(() => lines.add((product: p, qty: qty, costCents: toCents(cost))));
  }
}

class _History extends StatelessWidget {
  const _History();
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return FutureBuilder<List<Map<String, Object?>>>(
      key: ValueKey(app.rev),
      future: app.repo.stockHistory(),
      builder: (_, snap) => ListView(children: [
        for (final m in snap.data ?? <Map<String, Object?>>[])
          ListTile(
            dense: true,
            title: Text('${m['name'] ?? ''}'),
            subtitle: Text('${m['reason']} · ${DateFormat('d MMM HH:mm').format(DateTime.parse(m['created_at'] as String).toLocal())}${(m['note'] as String).isEmpty ? '' : ' · ${m['note']}'}'),
            trailing: Text('${(m['qty'] as num) > 0 ? '+' : ''}${m['qty']}', style: TextStyle(color: (m['qty'] as num) < 0 ? Colors.red.shade700 : brandPrimary, fontWeight: FontWeight.bold)),
          ),
      ]),
    );
  }
}


class _AlertTile extends StatelessWidget {
  final StockAlert a;
  final VoidCallback onTap;
  const _AlertTile(this.a, {required this.onTap});
  @override
  Widget build(BuildContext context) {
    final p = a.product;
    final color = switch (a.status) {
      StockStatus.out => Colors.red.shade700,
      StockStatus.low => Colors.deepOrange.shade700,
      StockStatus.soon => Colors.amber.shade800,
      StockStatus.ok => null,
    };
    final bits = [
      if (a.status != StockStatus.ok) a.label,
      'warns at ${leftText(p.reorderLevel, p.unit)}',
      if (a.perDay >= 0.1) 'sells about ${leftText(double.parse(a.perDay.toStringAsFixed(1)), p.unit)} a day',
    ];
    return ListTile(
      leading: Icon(a.status == StockStatus.ok ? Icons.inventory_2_outlined : Icons.warning_amber_rounded, color: color),
      title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text([bits.join(' · '), if (a.status != StockStatus.ok && a.suggestOrder > 0) 'Buy about ${leftText(a.suggestOrder, p.unit)}'].join('\n')),
      isThreeLine: a.status != StockStatus.ok && a.suggestOrder > 0,
      trailing: Text(a.level <= 0 ? 'None left' : '${leftText(a.level, p.unit)} left', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: color ?? brandText)),
      onTap: onTap,
    );
  }
}

/// A list to send to a supplier or keep for the market run.
String orderListText(AppState app, List<StockAlert> items) {
  final b = StringBuffer('Order list · ${app.config!.shopName}\n');
  for (final a in items) {
    b.write('\n• ${a.product.name}: ${leftText(a.suggestOrder, a.product.unit)}');
  }
  return b.toString();
}

/// Customizable stock alerts: default level, how far ahead to warn, how much to order, and levels for many items at once.
class StockAlertSettings extends StatefulWidget {
  const StockAlertSettings({super.key});
  @override
  State<StockAlertSettings> createState() => _StockAlertSettingsState();
}

class _StockAlertSettingsState extends State<StockAlertSettings> {
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = app.config!;
    Future<void> num(String title, String initial, void Function(double v) apply, {String? message}) async {
      final v = await askText(context, title, initial: initial, number: true, message: message);
      final n = double.tryParse(v ?? '');
      if (n == null || n < 0) return;
      apply(n);
      await app.saveConfig(c);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Low item warnings')),
      body: ListView(children: [
        SwitchListTile(
          secondary: const Icon(Icons.event_note),
          title: const Text('Warn before items run out'),
          subtitle: Text(c.planDays > 0 ? 'Warns ${c.planDays} days ahead, from how fast each item sells' : 'Off: warns only when few are left'),
          value: c.planDays > 0,
          onChanged: (v) async {
            c.planDays = v ? 7 : 0;
            await app.saveConfig(c);
          },
        ),
        if (c.planDays > 0)
          ListTile(
            leading: const SizedBox(),
            title: const Text('Days ahead to warn'),
            subtitle: Text('${c.planDays} days'),
            onTap: () => num('Warn this many days before an item runs out', '${c.planDays}', (n) => c.planDays = n.round().clamp(1, 365),
                message: 'Pick how long your supplier takes to deliver, plus a little extra.'),
          ),
        ListTile(
          leading: const Icon(Icons.shopping_cart_checkout),
          title: const Text('How much to buy each time'),
          subtitle: Text('${c.orderDays} days of sales'),
          onTap: () => num('Buy enough for how many days?', '${c.orderDays}', (n) => c.orderDays = n.round().clamp(1, 365)),
        ),
        ListTile(
          leading: const Icon(Icons.low_priority),
          title: const Text('Warn when this many are left (new items)'),
          subtitle: Text('${numText(c.lowStockDefault)} (you can change it on each item)'),
          onTap: () => num('Warn when this many are left (new items)', numText(c.lowStockDefault), (n) => c.lowStockDefault = n),
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.edit_note),
          title: const Text('Set the warning for many items'),
          subtitle: const Text('All items, or one group'),
          onTap: () => bulk(context, app),
        ),
      ]),
    );
  }

  Future<void> bulk(BuildContext context, AppState app) async {
    final cats = await app.repo.categories();
    if (!context.mounted) return;
    final pick = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          ListTile(leading: const Icon(Icons.select_all), title: const Text('All items'), onTap: () => Navigator.pop(c, '*')),
          for (final k in cats) ListTile(leading: const Icon(Icons.folder_outlined), title: Text(k.name), onTap: () => Navigator.pop(c, k.id)),
        ]),
      ),
    );
    if (pick == null || !context.mounted) return;
    final name = pick == '*' ? 'all items' : cats.firstWhere((k) => k.id == pick).name;
    final v = await askText(context, 'Warn when this many are left ($name)', number: true, message: 'Every item in $name will warn at this number.');
    final n = double.tryParse(v ?? '');
    if (n == null || n < 0) return;
    final ids = (await app.repo.products()).where((p) => p.trackStock && (pick == '*' || p.categoryId == pick)).map((p) => p.id).toList();
    await app.repo.setReorderLevels(ids, n);
    app.changed();
    if (context.mounted) toast(context, 'Updated ${ids.length} ${ids.length == 1 ? 'item' : 'items'}');
  }
}
