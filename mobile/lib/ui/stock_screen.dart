import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../state/app_state.dart';
import 'common.dart';

class StockScreen extends StatelessWidget {
  const StockScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(title: const Text('Stock'), bottom: const TabBar(tabs: [Tab(text: 'Levels'), Tab(text: 'Receive'), Tab(text: 'History')])),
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
  bool lowOnly = true;
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return FutureBuilder(
      key: ValueKey(app.rev),
      future: Future.wait([app.repo.products(), app.repo.stockLevels()]),
      builder: (_, snap) {
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final products = (snap.data![0] as List<Product>).where((p) => p.trackStock).toList();
        final levels = snap.data![1] as Map<String, double>;
        final value = products.fold(0, (s, p) => s + ((levels[p.id] ?? 0).clamp(0, double.infinity) * p.costCents).round());
        final low = products.where((p) => (levels[p.id] ?? 0) <= p.reorderLevel).toList();
        final shown = lowOnly ? low : products;
        return ListView(children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: Row(children: [
              Expanded(child: Kpi('Stock value at cost', app.money(value))),
              Expanded(child: Kpi('Low stock', '${low.length}', color: low.isEmpty ? null : Colors.orange.shade50)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: SegmentedButton<bool>(
              segments: const [ButtonSegment(value: true, label: Text('Low stock')), ButtonSegment(value: false, label: Text('All'))],
              selected: {lowOnly},
              onSelectionChanged: (s) => setState(() => lowOnly = s.first),
            ),
          ),
          for (final p in shown)
            ListTile(
              title: Text(p.name),
              subtitle: Text('Low at ${qtyText(p.reorderLevel, p.unit)}'),
              trailing: Text(qtyText(levels[p.id] ?? 0, p.unit), style: TextStyle(fontWeight: FontWeight.bold, color: (levels[p.id] ?? 0) <= p.reorderLevel ? Colors.red.shade700 : null)),
              onTap: () => adjust(context, app, p, levels[p.id] ?? 0),
            ),
          if (shown.isEmpty) const EmptyState(Icons.check_circle_outline, 'Nothing is low on stock'),
        ]);
      },
    );
  }

  Future<void> adjust(BuildContext context, AppState app, Product p, double current) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.bold)), subtitle: Text('In stock: ${qtyText(current, p.unit)}')),
        ListTile(leading: const Icon(Icons.fact_check), title: const Text('Set counted quantity'), onTap: () => Navigator.pop(c, 'count')),
        ListTile(leading: const Icon(Icons.delete_sweep), title: const Text('Record wastage or damage'), onTap: () => Navigator.pop(c, 'wastage')),
        const SizedBox(height: 12),
      ]),
    );
    if (choice == null || !context.mounted) return;
    final v = await askText(context, choice == 'count' ? 'Counted on the shelf' : 'Quantity wasted', number: true);
    final n = double.tryParse(v ?? '');
    if (n == null) return;
    final note = choice == 'wastage' && context.mounted ? (await askText(context, 'Why?', hint: 'expired, broken, rats…') ?? '') : 'stock count';
    await app.repo.adjustStock(p, choice == 'count' ? n - current : -n, choice == 'count' ? 'adjustment' : 'wastage', note, app.staff!.id);
    app.changed();
  }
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
      Text('Goods received from a supplier', style: Theme.of(context).textTheme.titleMedium),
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
      TextField(controller: invoice, decoration: const InputDecoration(labelText: 'Invoice number (optional)')),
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
                if (context.mounted) toast(context, 'Stock added');
              },
        child: const Text('Save and add to stock'),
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
    final qty = double.tryParse(await askText(context, 'Quantity of ${p.name}', number: true) ?? '');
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
