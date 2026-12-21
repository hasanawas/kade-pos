import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../data/repo.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'scan_screen.dart';

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});
  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  String q = '';
  String? cat;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final menu = app.config!.type == BusinessType.restaurant;
    return Scaffold(
      appBar: AppBar(title: Text(menu ? 'Menu items' : 'Products'), actions: [
        IconButton(tooltip: 'Categories', onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CategoriesScreen())), icon: const Icon(Icons.category)),
      ]),
      floatingActionButton: FloatingActionButton.extended(onPressed: () => edit(null), icon: const Icon(Icons.add), label: const Text('Add')),
      body: FutureBuilder(
        key: ValueKey(app.rev),
        future: Future.wait([app.repo.products(), app.repo.categories(), app.repo.stockLevels()]),
        builder: (_, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final products = snap.data![0] as List<Product>;
          final cats = snap.data![1] as List<Category>;
          final levels = snap.data![2] as Map<String, double>;
          final s = q.toLowerCase();
          final shown = products.where((p) => (cat == null || p.categoryId == cat) && (s.isEmpty || p.name.toLowerCase().contains(s) || p.barcode.contains(s) || p.nameLocal.contains(q))).toList();
          return Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search'), onChanged: (v) => setState(() => q = v)),
            ),
            SizedBox(
              height: 48,
              child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8), children: [
                Padding(padding: const EdgeInsets.all(4), child: ChoiceChip(label: Text('All (${products.length})'), selected: cat == null, onSelected: (_) => setState(() => cat = null))),
                for (final c in cats) Padding(padding: const EdgeInsets.all(4), child: ChoiceChip(label: Text(c.name), selected: cat == c.id, onSelected: (_) => setState(() => cat = c.id))),
              ]),
            ),
            Expanded(
              child: shown.isEmpty
                  ? const EmptyState(Icons.inventory_2, 'Nothing here yet. Tap Add.')
                  : ListView.separated(
                      padding: const EdgeInsets.only(bottom: 88),
                      itemCount: shown.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final p = shown[i];
                        final st = levels[p.id] ?? 0;
                        final low = app.features.stock && p.trackStock && st <= p.reorderLevel;
                        return ListTile(
                          title: Text(p.name, style: TextStyle(color: p.active ? null : Colors.grey)),
                          subtitle: Text([
                            if (p.nameLocal.isNotEmpty) p.nameLocal,
                            if (p.barcode.isNotEmpty) p.barcode,
                            if (app.features.stock && p.trackStock) 'stock ${qtyText(st, p.unit)}',
                            if (!p.active) 'hidden',
                          ].join(' · '), style: TextStyle(color: low ? Colors.red.shade700 : null)),
                          trailing: Text('${amount(p.priceCents)}${p.soldByWeight ? '/kg' : ''}', style: const TextStyle(fontWeight: FontWeight.w600)),
                          onTap: () => edit(p),
                        );
                      },
                    ),
            ),
          ]);
        },
      ),
    );
  }

  Future<void> edit(Product? p) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => ProductForm(product: p)));
  }
}

class ProductForm extends StatefulWidget {
  final Product? product;
  const ProductForm({super.key, this.product});
  @override
  State<ProductForm> createState() => _ProductFormState();
}

class _ProductFormState extends State<ProductForm> {
  late final name = TextEditingController(text: widget.product?.name);
  late final local = TextEditingController(text: widget.product?.nameLocal);
  late final barcode = TextEditingController(text: widget.product?.barcode);
  late final price = TextEditingController(text: widget.product == null ? '' : fromCents(widget.product!.priceCents));
  late final cost = TextEditingController(text: widget.product == null ? '' : fromCents(widget.product!.costCents));
  late final reorder = TextEditingController(text: widget.product == null ? '' : '${widget.product!.reorderLevel}');
  final opening = TextEditingController();
  late String? cat = widget.product?.categoryId;
  late bool weight = widget.product?.soldByWeight ?? false;
  late bool track = widget.product?.trackStock ?? true;
  late bool active = widget.product?.active ?? true;
  List<Category> cats = [];

  @override
  void initState() {
    super.initState();
    context.read<AppState>().repo.categories().then((c) => setState(() => cats = c));
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final f = app.features;
    const gap = SizedBox(height: 12);
    return Scaffold(
      appBar: AppBar(title: Text(widget.product == null ? 'Add item' : 'Edit item'), actions: [
        if (widget.product != null)
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              if (!await confirm(context, 'Delete ${widget.product!.name}?', 'Old bills keep their copy of it.', ok: 'Delete', danger: true)) return;
              await app.repo.deleteProduct(widget.product!.id);
              app.changed();
              if (context.mounted) Navigator.pop(context);
            },
          ),
      ]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(controller: name, autofocus: widget.product == null, decoration: const InputDecoration(labelText: 'Name')),
        if (f.localNames) ...[gap, TextField(controller: local, decoration: const InputDecoration(labelText: 'Name in Sinhala or Tamil (optional)'))],
        if (f.barcode) ...[
          gap,
          TextField(
            controller: barcode,
            decoration: InputDecoration(
              labelText: 'Barcode (optional)',
              suffixIcon: IconButton(icon: const Icon(Icons.qr_code_scanner), onPressed: () async {
                final c = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const ScanScreen()));
                if (c != null) barcode.text = c;
              }),
            ),
          ),
        ],
        gap,
        DropdownButtonFormField<String?>(
          initialValue: cat,
          decoration: const InputDecoration(labelText: 'Category'),
          items: [const DropdownMenuItem(value: null, child: Text('None')), for (final c in cats) DropdownMenuItem(value: c.id, child: Text(c.name))],
          onChanged: (v) => setState(() => cat = v),
        ),
        gap,
        Row(children: [
          Expanded(child: TextField(controller: price, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: moneyInput, decoration: InputDecoration(labelText: weight ? 'Price per kg' : 'Selling price', prefixText: '${app.config!.currency} '))),
          const SizedBox(width: 12),
          Expanded(child: TextField(controller: cost, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: moneyInput, decoration: InputDecoration(labelText: 'Cost (for profit)', prefixText: '${app.config!.currency} '))),
        ]),
        if (f.weighed) SwitchListTile(contentPadding: EdgeInsets.zero, value: weight, onChanged: (v) => setState(() => weight = v), title: const Text('Sold loose by weight')),
        if (f.stock) ...[
          SwitchListTile(contentPadding: EdgeInsets.zero, value: track, onChanged: (v) => setState(() => track = v), title: const Text('Track stock for this item')),
          if (track)
            Row(children: [
              Expanded(child: TextField(controller: reorder, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Low stock at'))),
              if (widget.product == null) ...[
                const SizedBox(width: 12),
                Expanded(child: TextField(controller: opening, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Stock now'))),
              ],
            ]),
        ],
        SwitchListTile(contentPadding: EdgeInsets.zero, value: active, onChanged: (v) => setState(() => active = v), title: const Text('Show on the sale screen')),
        const SizedBox(height: 16),
        FilledButton(style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)), onPressed: () => save(app), child: const Text('Save')),
      ]),
    );
  }

  Future<void> save(AppState app) async {
    if (name.text.trim().isEmpty) return toast(context, 'Enter a name', error: true);
    if (toCents(price.text) <= 0) return toast(context, 'Enter a selling price', error: true);
    final p = Product(
      id: widget.product?.id ?? newId(),
      name: name.text.trim(),
      nameLocal: local.text.trim(),
      barcode: barcode.text.trim(),
      categoryId: cat,
      unit: weight ? 'kg' : 'each',
      soldByWeight: weight,
      costCents: toCents(cost.text),
      priceCents: toCents(price.text),
      trackStock: track,
      reorderLevel: double.tryParse(reorder.text) ?? 0,
      active: active,
      createdAt: widget.product?.createdAt ?? nowIso(),
    );
    try {
      await app.repo.saveProduct(p, openingStock: double.tryParse(opening.text) ?? 0);
      app.changed();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) toast(context, e.toString(), error: true);
    }
  }
}

class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: const Text('Categories')),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final n = await askText(context, 'New category', label: 'Name');
          if (n == null || n.trim().isEmpty) return;
          await app.repo.saveCategory(name: n.trim());
          app.changed();
        },
        child: const Icon(Icons.add),
      ),
      body: FutureBuilder<List<Category>>(
        key: ValueKey(app.rev),
        future: app.repo.categories(),
        builder: (_, snap) => ListView(children: [
          for (final c in snap.data ?? <Category>[])
            ListTile(
              title: Text(c.name),
              onTap: () async {
                final n = await askText(context, 'Rename category', initial: c.name);
                if (n == null || n.trim().isEmpty) return;
                await app.repo.saveCategory(id: c.id, name: n.trim(), sort: c.sort, color: c.color);
                app.changed();
              },
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  if (!await confirm(context, 'Delete ${c.name}?', 'Items in it are kept, without a category.', ok: 'Delete', danger: true)) return;
                  await app.repo.deleteCategory(c.id);
                  app.changed();
                },
              ),
            ),
        ]),
      ),
    );
  }
}
