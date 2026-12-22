import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../data/repo.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'photos.dart';
import 'production_screen.dart';
import 'scan_screen.dart';

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});
  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  String q = '';
  String? cat;
  String show = 'all'; // all, low, materials, goods, hidden
  String sort = 'name'; // name, price, stock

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
        future: Future.wait([app.repo.products(), app.repo.categories(), app.repo.stockLevels(), app.repo.productPhotos()]),
        builder: (_, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final products = snap.data![0] as List<Product>;
          final cats = snap.data![1] as List<Category>;
          final levels = snap.data![2] as Map<String, double>;
          final photos = snap.data![3] as Map<String, Uint8List>;
          final s = q.toLowerCase();
          bool isLow(Product p) => p.trackStock && (levels[p.id] ?? 0) <= p.reorderLevel;
          final shown = products.where((p) {
            if (cat != null && p.categoryId != cat) return false;
            if (s.isNotEmpty && !(p.name.toLowerCase().contains(s) || p.barcode.contains(s) || p.nameLocal.contains(q))) return false;
            return switch (show) {
              'low' => isLow(p),
              'materials' => p.isMaterial,
              'goods' => !p.isMaterial,
              'hidden' => !p.active,
              _ => true,
            };
          }).toList()
            ..sort((a, b) => switch (sort) {
                  'price' => b.priceCents.compareTo(a.priceCents),
                  'stock' => (levels[a.id] ?? 0).compareTo(levels[b.id] ?? 0),
                  _ => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
                });
          return Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Row(children: [
                Expanded(child: TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search name or barcode'), onChanged: (v) => setState(() => q = v))),
                PopupMenuButton<String>(
                  tooltip: 'Sort',
                  icon: const Icon(Icons.sort),
                  initialValue: sort,
                  onSelected: (v) => setState(() => sort = v),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'name', child: Text('Sort by name')),
                    PopupMenuItem(value: 'price', child: Text('Highest price first')),
                    PopupMenuItem(value: 'stock', child: Text('Lowest stock first')),
                  ],
                ),
              ]),
            ),
            SizedBox(
              height: 44,
              child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8), children: [
                for (final o in [
                  ('all', 'Everything'),
                  if (app.features.stock) ('low', 'Low stock'),
                  if (app.features.production) ('goods', 'Products'),
                  if (app.features.production) ('materials', 'Raw materials'),
                  ('hidden', 'Hidden'),
                ])
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: FilterChip(label: Text(o.$2), selected: show == o.$1, onSelected: (_) => setState(() => show = o.$1)),
                  ),
              ]),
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
                          leading: ProductThumb(photos[p.id], icon: p.isMaterial ? Icons.grain : Icons.inventory_2_outlined),
                          title: Text(p.name, style: TextStyle(color: p.active ? null : Colors.grey)),
                          subtitle: Text([
                            if (p.nameLocal.isNotEmpty) p.nameLocal,
                            if (p.barcode.isNotEmpty) p.barcode,
                            if (app.features.stock && p.trackStock) 'stock ${qtyText(st, p.unit)}',
                            if (p.isMaterial) 'raw material',
                            if (!p.active) 'hidden',
                          ].join(' · '), style: TextStyle(color: low ? Colors.red.shade700 : null)),
                          trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                            Text(p.isMaterial ? 'cost ${amount(p.costCents)}' : '${amount(p.priceCents)}${p.soldByWeight ? '/kg' : ''}', style: const TextStyle(fontWeight: FontWeight.w600)),
                            if (app.features.wholesale && p.wholesaleCents > 0) Text('wholesale ${amount(p.wholesaleCents)}', style: const TextStyle(fontSize: 12, color: Colors.black54)),
                          ]),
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
  late final reorder = TextEditingController(text: numText(widget.product?.reorderLevel ?? context.read<AppState>().config?.lowStockDefault ?? 0));
  final opening = TextEditingController();
  late String? cat = widget.product?.categoryId;
  late bool weight = widget.product?.soldByWeight ?? false;
  late bool track = widget.product?.trackStock ?? true;
  late bool active = widget.product?.active ?? true;
  late bool material = widget.product?.isMaterial ?? false;
  late String unit = widget.product?.unit ?? 'each';
  late final wholesale = TextEditingController(text: (widget.product?.wholesaleCents ?? 0) > 0 ? fromCents(widget.product!.wholesaleCents) : '');
  Uint8List? photo;
  bool photoChanged = false;
  List<Category> cats = [];

  @override
  void initState() {
    super.initState();
    final repo = context.read<AppState>().repo;
    repo.categories().then((c) => setState(() => cats = c));
    if (widget.product != null) repo.productPhoto(widget.product!.id).then((b) => setState(() => photo = b));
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
        Row(children: [
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () async {
              final b = await pickPhoto(context, canRemove: photo != null);
              if (b == null) return;
              setState(() {
                photo = b.isEmpty ? null : b;
                photoChanged = true;
              });
            },
            child: Stack(children: [
              ProductThumb(photo, size: 84, icon: Icons.add_a_photo_outlined),
              if (photo == null)
                const Positioned(bottom: 6, left: 0, right: 0, child: Text('Photo', textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: Color(0xFF8DA2B5)))),
            ]),
          ),
          const SizedBox(width: 14),
          Expanded(child: TextField(controller: name, autofocus: widget.product == null, decoration: const InputDecoration(labelText: 'Name'))),
        ]),
        if (f.production)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: material,
            onChanged: (v) => setState(() => material = v),
            title: const Text('Raw material or packing'),
            subtitle: const Text('Used to make your products. Not sold to customers.'),
          ),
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
        if (!material) Row(children: [
          Expanded(child: TextField(controller: price, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: moneyInput, decoration: InputDecoration(labelText: weight ? 'Price per kg' : 'Selling price', prefixText: '${app.config!.currency} '))),
          const SizedBox(width: 12),
          Expanded(child: TextField(controller: cost, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: moneyInput, decoration: InputDecoration(labelText: 'Cost (for profit)', prefixText: '${app.config!.currency} '))),
        ]),
        if (material)
          DropdownButtonFormField<String>(
            initialValue: unit,
            decoration: const InputDecoration(labelText: 'Measured in'),
            items: [for (final u in {'each', 'kg', 'g', 'L', 'ml', 'm', 'pack', 'roll', unit}) DropdownMenuItem(value: u, child: Text(u))],
            onChanged: (v) => setState(() => unit = v ?? 'each'),
          ),
        if (material) gap,
        if (material)
          TextField(controller: cost, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: moneyInput, decoration: InputDecoration(labelText: 'Cost per unit you buy', prefixText: '${app.config!.currency} ')),
        if (f.wholesale && !material) ...[
          gap,
          TextField(
            controller: wholesale,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: moneyInput,
            decoration: InputDecoration(labelText: 'Wholesale price (for shops)', helperText: 'Used on orders and invoices for shop customers', prefixText: '${app.config!.currency} '),
          ),
        ],
        if (f.production && !material && widget.product != null) ...[
          gap,
          OutlinedButton.icon(
            icon: const Icon(Icons.science_outlined),
            label: const Text('Recipe: what one unit is made of'),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RecipeScreen(product: widget.product!))),
          ),
        ],
        if (f.weighed && !material) SwitchListTile(contentPadding: EdgeInsets.zero, value: weight, onChanged: (v) => setState(() => weight = v), title: const Text('Sold loose by weight')),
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
        if (!material && app.features.retail) SwitchListTile(contentPadding: EdgeInsets.zero, value: active, onChanged: (v) => setState(() => active = v), title: const Text('Show on the sale screen')),
        const SizedBox(height: 16),
        FilledButton(style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)), onPressed: () => save(app), child: const Text('Save')),
      ]),
    );
  }

  Future<void> save(AppState app) async {
    if (name.text.trim().isEmpty) return toast(context, 'Enter a name', error: true);
    if (!material && toCents(price.text) <= 0) return toast(context, 'Enter a selling price', error: true);
    final p = Product(
      id: widget.product?.id ?? newId(),
      name: name.text.trim(),
      nameLocal: local.text.trim(),
      barcode: barcode.text.trim(),
      categoryId: cat,
      unit: material ? unit : (weight ? 'kg' : (widget.product?.isMaterial ?? false ? 'each' : (widget.product?.unit ?? 'each'))),
      soldByWeight: weight && !material,
      costCents: toCents(cost.text),
      priceCents: toCents(price.text),
      trackStock: track,
      reorderLevel: double.tryParse(reorder.text) ?? 0,
      active: material ? false : active,
      createdAt: widget.product?.createdAt ?? nowIso(),
      isMaterial: material,
      wholesaleCents: material ? 0 : toCents(wholesale.text),
    );
    try {
      await app.repo.saveProduct(p, openingStock: double.tryParse(opening.text) ?? 0);
      if (photoChanged) await app.repo.saveProductPhoto(p.id, photo);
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
