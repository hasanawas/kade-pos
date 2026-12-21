import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../data/repo.dart';
import '../state/app_state.dart';
import 'common.dart';

/// Production runs: what was made, when, and what each unit really cost.
class ProductionScreen extends StatelessWidget {
  const ProductionScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: const Text('Production')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProduceScreen())),
        icon: const Icon(Icons.precision_manufacturing),
        label: const Text('Record production'),
      ),
      body: FutureBuilder(
        key: ValueKey(app.rev),
        future: app.repo.productionRuns(),
        builder: (_, snap) {
          final runs = snap.data;
          if (runs == null) return const Center(child: CircularProgressIndicator());
          if (runs.isEmpty) {
            return const EmptyState(Icons.precision_manufacturing,
                'Nothing made yet.\n\n1. Add your raw materials as items (switch on "Raw material").\n2. Open a product and add its recipe.\n3. Tap Record production.');
          }
          final n = DateTime.now();
          final month = runs.where((r) => DateTime.parse(r.createdAt).toLocal().isAfter(DateTime(n.year, n.month)));
          return ListView(padding: const EdgeInsets.only(bottom: 88), children: [
            Padding(
              padding: const EdgeInsets.all(8),
              child: Row(children: [
                Expanded(child: Kpi('Runs this month', '${month.length}')),
                Expanded(child: Kpi('Cost of production this month', app.money(month.fold(0, (s, r) => s + r.materialCostCents + r.extraCostCents)))),
              ]),
            ),
            for (final r in runs)
              ListTile(
                leading: const CircleAvatar(backgroundColor: Color(0x2214B8A6), child: Icon(Icons.precision_manufacturing, color: brandSecondary)),
                title: Text('${r.productName} × ${qtyText(r.qty, 'each')}'.trim()),
                subtitle: Text('${r.number} · ${DateFormat('d MMM, h:mm a').format(DateTime.parse(r.createdAt).toLocal())}${r.note.isEmpty ? '' : ' · ${r.note}'}'),
                trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(app.money(r.materialCostCents + r.extraCostCents), style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text('${app.money(r.unitCostCents)} each', style: const TextStyle(fontSize: 12, color: Colors.black54)),
                ]),
              ),
          ]);
        },
      ),
    );
  }
}

/// Record that something was made: shows the materials it will use and the cost per unit.
class ProduceScreen extends StatefulWidget {
  final Product? product;
  const ProduceScreen({super.key, this.product});
  @override
  State<ProduceScreen> createState() => _ProduceScreenState();
}

class _ProduceScreenState extends State<ProduceScreen> {
  late Product? product = widget.product;
  final qty = TextEditingController();
  final extra = TextEditingController();
  final note = TextEditingController();
  List<Product> all = [];
  Set<String> withRecipe = {};
  Map<String, double> recipe = {}, levels = {};
  bool busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = context.read<AppState>().repo;
    all = await repo.products();
    withRecipe = await repo.productsWithRecipe();
    levels = await repo.stockLevels();
    if (product != null) recipe = await repo.recipe(product!.id);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final byId = {for (final p in all) p.id: p};
    final makeable = all.where((p) => withRecipe.contains(p.id)).toList();
    final q = double.tryParse(qty.text) ?? 0;
    var matCost = 0;
    for (final e in recipe.entries) {
      matCost += ((byId[e.key]?.costCents ?? 0) * e.value * q).round();
    }
    final total = matCost + toCents(extra.text);
    return Scaffold(
      appBar: AppBar(title: const Text('Record production')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (makeable.isEmpty && all.isNotEmpty)
          const Card(child: Padding(padding: EdgeInsets.all(12), child: Text('No product has a recipe yet. Open a product in Items and tap "Recipe".'))),
        DropdownButtonFormField<String>(
          initialValue: product?.id,
          decoration: const InputDecoration(labelText: 'What did you make?'),
          items: [for (final p in makeable) DropdownMenuItem(value: p.id, child: Text(p.name))],
          onChanged: (id) async {
            product = byId[id];
            recipe = await app.repo.recipe(id!);
            setState(() {});
          },
        ),
        const SizedBox(height: 12),
        TextField(controller: qty, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: 'How many', suffixText: product?.unit), onChanged: (_) => setState(() {})),
        const SizedBox(height: 12),
        TextField(
          controller: extra,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: moneyInput,
          decoration: InputDecoration(labelText: 'Other costs for this batch (optional)', helperText: 'Labour, gas, electricity', prefixText: '${app.config!.currency} '),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        TextField(controller: note, decoration: const InputDecoration(labelText: 'Note (optional)')),
        if (product != null && recipe.isNotEmpty) ...[
          const SizedBox(height: 20),
          const Text('Materials this uses', style: TextStyle(fontWeight: FontWeight.bold, color: brandPrimary)),
          for (final e in recipe.entries)
            Builder(builder: (_) {
              final m = byId[e.key];
              final need = e.value * q;
              final have = levels[e.key] ?? 0;
              final short = m != null && m.trackStock && need > have;
              return ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(short ? Icons.warning_amber : Icons.check_circle_outline, color: short ? Colors.orange : brandSecondary),
                title: Text(m?.name ?? 'Deleted item'),
                subtitle: Text('In stock ${qtyText(have, m?.unit ?? '')}${short ? ' · not enough' : ''}'),
                trailing: Text(qtyText(need, m?.unit ?? ''), style: const TextStyle(fontWeight: FontWeight.w600)),
              );
            }),
          const Divider(),
          Row(children: [const Expanded(child: Text('Cost of this batch')), Text(app.money(total), style: const TextStyle(fontWeight: FontWeight.bold))]),
          if (q > 0)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(children: [
                const Expanded(child: Text('Cost of one unit')),
                Text(app.money((total / q).round()), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: brandPrimary)),
              ]),
            ),
          if (q > 0 && product!.priceCents > 0)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Profit per unit: ${app.money(product!.priceFor('wholesale') - (total / q).round())} at wholesale'
                '${product!.wholesaleCents > 0 ? ', ${app.money(product!.priceCents - (total / q).round())} at retail' : ''}',
                style: const TextStyle(color: Colors.black54),
              ),
            ),
        ],
        const SizedBox(height: 20),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
          onPressed: busy || product == null
              ? null
              : () async {
                  setState(() => busy = true);
                  try {
                    await app.repo.produce(product!, q, extraCostCents: toCents(extra.text), note: note.text.trim(), staffId: app.staff!.id);
                    app.changed();
                    if (context.mounted) {
                      toast(context, '${qtyText(q, product!.unit)} ${product!.name} added to stock');
                      Navigator.pop(context);
                    }
                  } on PosException catch (e) {
                    if (context.mounted) toast(context, e.message, error: true);
                  } finally {
                    if (mounted) setState(() => busy = false);
                  }
                },
          child: const Text('Save production'),
        ),
      ]),
    );
  }
}

/// What one unit of a product is made of.
class RecipeScreen extends StatefulWidget {
  final Product product;
  const RecipeScreen({super.key, required this.product});
  @override
  State<RecipeScreen> createState() => _RecipeScreenState();
}

class _RecipeScreenState extends State<RecipeScreen> {
  Map<String, double> items = {};
  List<Product> materials = [];
  bool loaded = false;

  @override
  void initState() {
    super.initState();
    final repo = context.read<AppState>().repo;
    () async {
      items = await repo.recipe(widget.product.id);
      materials = (await repo.products()).where((p) => p.id != widget.product.id).toList()
        ..sort((a, b) => (a.isMaterial == b.isMaterial) ? a.name.compareTo(b.name) : (a.isMaterial ? -1 : 1));
      if (mounted) setState(() => loaded = true);
    }();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final byId = {for (final p in materials) p.id: p};
    final cost = items.entries.fold<int>(0, (s, e) => s + ((byId[e.key]?.costCents ?? 0) * e.value).round());
    return Scaffold(
      appBar: AppBar(title: Text('Recipe: ${widget.product.name}')),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Add material'),
        onPressed: () async {
          final m = await showModalBottomSheet<Product>(
            context: context,
            isScrollControlled: true,
            builder: (c) => SafeArea(
              child: ListView(shrinkWrap: true, children: [
                const ListTile(title: Text('Pick a raw material', style: TextStyle(fontWeight: FontWeight.bold))),
                for (final p in materials.where((p) => !items.containsKey(p.id)))
                  ListTile(leading: Icon(p.isMaterial ? Icons.grain : Icons.inventory_2_outlined), title: Text(p.name), subtitle: Text('${app.money(p.costCents)} per ${p.unit}'), onTap: () => Navigator.pop(c, p)),
              ]),
            ),
          );
          if (m == null || !context.mounted) return;
          final v = await askText(context, 'How much ${m.name} for one ${widget.product.name}?', label: 'Quantity in ${m.unit}', number: true);
          final q = double.tryParse(v ?? '');
          if (q == null || q <= 0) return;
          setState(() => items[m.id] = q);
        },
      ),
      body: !loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.only(bottom: 140), children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Text('List what goes into ONE unit. When you record production, the app takes these out of stock and works out the real cost.'),
              ),
              for (final e in items.entries)
                ListTile(
                  title: Text(byId[e.key]?.name ?? 'Deleted item'),
                  subtitle: Text('${qtyText(e.value, byId[e.key]?.unit ?? '')} · ${app.money(((byId[e.key]?.costCents ?? 0) * e.value).round())}'),
                  onTap: () async {
                    final v = await askText(context, 'Quantity of ${byId[e.key]?.name}', label: byId[e.key]?.unit ?? '', initial: '${e.value}', number: true);
                    final q = double.tryParse(v ?? '');
                    if (q != null) setState(() => q <= 0 ? items.remove(e.key) : items[e.key] = q);
                  },
                  trailing: IconButton(icon: const Icon(Icons.close), onPressed: () => setState(() => items.remove(e.key))),
                ),
              const Divider(),
              ListTile(
                title: const Text('Materials cost per unit', style: TextStyle(fontWeight: FontWeight.bold)),
                trailing: Text(app.money(cost), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                  onPressed: () async {
                    try {
                      await app.repo.saveRecipe(widget.product.id, items);
                      app.changed();
                      if (context.mounted) Navigator.pop(context);
                    } on PosException catch (e) {
                      if (context.mounted) toast(context, e.message, error: true);
                    }
                  },
                  child: const Text('Save recipe'),
                ),
              ),
            ]),
    );
  }
}
