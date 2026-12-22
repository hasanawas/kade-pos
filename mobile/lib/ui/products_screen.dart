import 'dart:typed_data';

import 'ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../data/repo.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'photos.dart';
import 'production_screen.dart';
import 'scan_screen.dart';
import 'starter_list.dart';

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
    return Scaffold(
      appBar: AppBar(title: Text(app.config!.itemsWord), actions: [
        PopupMenuButton<String>(
          tooltip: tr('More choices'),
          onSelected: (v) {
            if (v == 'groups') {
              Navigator.push(context, MaterialPageRoute(builder: (_) => const CategoriesScreen()));
            } else if (v == 'list') {
              Navigator.push(context, MaterialPageRoute(builder: (_) => const StarterList()));
            } else if (v == 'hidden') {
              setState(() {
                show = 'hidden';
                cat = null;
              });
            } else {
              setState(() => sort = v);
            }
          },
          itemBuilder: (_) => [
            CheckedPopupMenuItem(value: 'name', checked: sort == 'name', child: const Text('A to Z')),
            CheckedPopupMenuItem(value: 'price', checked: sort == 'price', child: const Text('Highest price first')),
            if (app.features.stock) CheckedPopupMenuItem(value: 'stock', checked: sort == 'stock', child: const Text('Lowest stock first')),
            const PopupMenuDivider(),
            if (hasStarterList(app.config!.type)) const PopupMenuItem(value: 'list', child: Text('Add from the ready list')),
            const PopupMenuItem(value: 'groups', child: Text('Groups of items')),
            const PopupMenuItem(value: 'hidden', child: Text('Show hidden items')),
          ],
        ),
      ]),
      floatingActionButton: FloatingActionButton.extended(onPressed: () => edit(null), icon: const Icon(Icons.add), label: const Text('Add item')),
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
              child: TextField(decoration: InputDecoration(prefixIcon: Icon(Icons.search), hintText: tr('Search items')), onChanged: (v) => setState(() => q = v)),
            ),
            // One row of choices: what kind, then the owner's own groups.
            SizedBox(
              height: 52,
              child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8), children: [
                for (final o in [
                  ('all', 'All (${products.length})'),
                  if (app.features.stock) ('low', 'Running low'),
                  if (app.features.production) ('goods', 'What I sell'),
                  if (app.features.production) ('materials', 'Materials'),
                  if (show == 'hidden') ('hidden', 'Hidden'),
                ])
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: ChoiceChip(
                      label: Text(o.$2),
                      selected: cat == null && show == o.$1,
                      onSelected: (_) => setState(() {
                        show = o.$1;
                        cat = null;
                      }),
                    ),
                  ),
                for (final c in cats)
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: ChoiceChip(
                      label: Text(c.name),
                      selected: cat == c.id,
                      onSelected: (_) => setState(() {
                        cat = c.id;
                        show = 'all';
                      }),
                    ),
                  ),
              ]),
            ),
            Expanded(
              child: shown.isEmpty
                  ? products.isEmpty && hasStarterList(app.config!.type)
                      ? EmptyState(Icons.checklist, 'Start from a ready list: type your prices and save.', action: 'Open the list', onAction: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StarterList())))
                      : EmptyState(Icons.inventory_2, products.isEmpty ? 'Tap Add item to add the first thing you sell.' : 'Nothing found here.')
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
                          title: Text(p.name, style: TextStyle(fontWeight: FontWeight.w600, color: p.active || p.isMaterial ? null : Colors.grey)),
                          subtitle: Text([
                            if (p.nameLocal.isNotEmpty) p.nameLocal,
                            if (app.features.stock && p.trackStock) st <= 0 ? 'none left' : '${qtyText(st, p.unit)} left${low ? ', running low' : ''}',
                            if (p.isMaterial) 'material',
                            if (!p.active && !p.isMaterial) 'hidden',
                          ].join(' · '), style: TextStyle(color: low ? Colors.red.shade700 : null)),
                          trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                            Text(p.isMaterial ? 'cost ${app.money(p.costCents)}' : '${app.money(p.priceCents)}${p.soldByWeight ? ' /kg' : ''}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                            if (app.features.wholesale && p.wholesaleCents > 0) Text('for shops ${amount(p.wholesaleCents)}', style: const TextStyle(fontSize: 12, color: Colors.black54)),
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

  /// Filled in for a new item, when it was just scanned or searched for.
  final String barcode, name;
  const ProductForm({super.key, this.product, this.barcode = '', this.name = ''});
  @override
  State<ProductForm> createState() => _ProductFormState();
}

class _ProductFormState extends State<ProductForm> {
  late final name = TextEditingController(text: widget.product?.name ?? widget.name);
  late final local = TextEditingController(text: widget.product?.nameLocal);
  late final barcode = TextEditingController(text: widget.product?.barcode ?? widget.barcode);
  late final price = TextEditingController(text: widget.product == null ? '' : fromCents(widget.product!.priceCents));
  late final cost = TextEditingController(text: widget.product == null ? '' : fromCents(widget.product!.costCents));
  late final reorder = TextEditingController(text: numText(widget.product?.reorderLevel ?? context.read<AppState>().config?.lowStockDefault ?? 0));
  final opening = TextEditingController();
  late String? cat = widget.product?.categoryId;
  late bool weight = widget.product?.soldByWeight ?? false;
  // Food and things made to order are not counted, unless a number is typed or the switch is on.
  late final madeToOrder = {BusinessType.home, BusinessType.restaurant, BusinessType.services}.contains(context.read<AppState>().config?.type);
  late bool track = widget.product?.trackStock ?? !madeToOrder;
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
    Widget money(TextEditingController c, String label) => TextField(
          controller: c,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: moneyInput,
          decoration: InputDecoration(labelText: tr(label), prefixText: '${app.config!.currency} '),
        );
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
          Expanded(child: TextField(controller: name, autofocus: widget.product == null, decoration: InputDecoration(labelText: tr('Name *')))),
        ]),
        if (f.production || app.config!.type == BusinessType.home) ...[
          gap,
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [ButtonSegment(value: false, label: Text('I sell this')), ButtonSegment(value: true, label: Text('I make things from it'))],
            selected: {material},
            onSelectionChanged: (v) => setState(() {
              material = v.first;
              if (material) track = true;
            }),
          ),
        ],
        if (f.barcode) ...[
          gap,
          TextField(
            controller: barcode,
            decoration: InputDecoration(
              labelText: tr('Barcode (if it has one)'),
              suffixIcon: Padding(
                padding: const EdgeInsets.all(6),
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: brandSecondary, foregroundColor: brandPrimary, padding: const EdgeInsets.symmetric(horizontal: 12)),
                  icon: const Icon(Icons.qr_code_scanner),
                  label: const Text('Scan'),
                  onPressed: () async {
                    final c = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const ScanScreen()));
                    if (c != null) barcode.text = c;
                  },
                ),
              ),
            ),
          ),
        ],
        // A haircut has no weight, so salons are not asked.
        if (!material && (weight || app.config!.type != BusinessType.services)) ...[
          gap,
          Row(children: [
            const Text('Sold by', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
            const SizedBox(width: 14),
            Expanded(
              child: SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [ButtonSegment(value: false, label: Text('Piece')), ButtonSegment(value: true, label: Text('kg'))],
                selected: {weight},
                onSelectionChanged: (v) => setState(() => weight = v.first),
              ),
            ),
          ]),
        ],
        gap,
        if (!material) money(price, weight ? 'Price for 1 kg *' : 'Selling price *'),
        if (f.wholesale && !material) ...[gap, money(wholesale, weight ? 'Price for shops, 1 kg' : 'Price for shops')],
        if (material) ...[
          DropdownButtonFormField<String>(
            initialValue: unit,
            decoration: InputDecoration(labelText: tr('Measured in')),
            items: [for (final u in {'each', 'kg', 'g', 'L', 'ml', 'm', 'pack', 'roll', unit}) DropdownMenuItem(value: u, child: Text(u))],
            onChanged: (v) => setState(() => unit = v ?? 'each'),
          ),
        ],
        gap,
        money(cost, material ? 'What you pay for one' : (weight ? 'What 1 kg costs you (to see your profit)' : 'What it costs you (to see your profit)')),
        if (f.stock && (track || madeToOrder) && widget.product == null) ...[
          gap,
          TextField(controller: opening, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: tr(weight && !material ? 'How many kg do you have now?' : 'How many do you have now?'), helperText: madeToOrder ? tr('Leave empty if you make it when it is ordered') : null)),
        ],
        if (f.production && !material && widget.product != null) ...[
          gap,
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            icon: const Icon(Icons.science_outlined),
            label: const Text('What is one made of?'),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RecipeScreen(product: widget.product!))),
          ),
        ],
        gap,
        Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: ExpansionTile(
            shape: const Border(),
            title: const Text('More options', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(f.stock ? 'Group, low item warning and more' : 'Group and more'),
            childrenPadding: const EdgeInsets.fromLTRB(12, 6, 12, 14),
            children: [
              DropdownButtonFormField<String?>(
                initialValue: cat,
                decoration: InputDecoration(labelText: tr('Group')),
                items: [const DropdownMenuItem(value: null, child: Text('None')), for (final c in cats) DropdownMenuItem(value: c.id, child: Text(c.name))],
                onChanged: (v) => setState(() => cat = v),
              ),
              if (f.localNames) ...[gap, TextField(controller: local, decoration: InputDecoration(labelText: tr('Name in Sinhala or Tamil')))],
              if (f.stock) ...[
                SwitchListTile(contentPadding: EdgeInsets.zero, value: track, onChanged: (v) => setState(() => track = v), title: const Text('Count how many are left')),
                if (track) TextField(controller: reorder, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: tr(weight && !material ? 'Warn me when this many kg are left' : 'Warn me when this many are left'))),
              ],
              if (!material && f.retail) SwitchListTile(contentPadding: EdgeInsets.zero, value: active, onChanged: (v) => setState(() => active = v), title: const Text('Show on the sale screen')),
            ],
          ),
        ),
        const SizedBox(height: 16),
        FilledButton(style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)), onPressed: () => save(app), child: const Text('Save')),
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
      unit: material ? unit : (weight ? 'kg' : ((widget.product?.isMaterial ?? false) || (widget.product?.soldByWeight ?? false) ? 'each' : (widget.product?.unit ?? 'each'))),
      soldByWeight: weight && !material,
      costCents: toCents(cost.text),
      priceCents: toCents(price.text),
      trackStock: track || (double.tryParse(opening.text) ?? 0) > 0,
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
      if (mounted) Navigator.pop(context, p);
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
      appBar: AppBar(title: const Text('Groups of items')),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final n = await askText(context, 'New group', label: 'Name, for example Drinks');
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
                final n = await askText(context, 'Rename group', initial: c.name);
                if (n == null || n.trim().isEmpty) return;
                await app.repo.saveCategory(id: c.id, name: n.trim(), sort: c.sort, color: c.color);
                app.changed();
              },
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  if (!await confirm(context, 'Delete ${c.name}?', 'Items in it are kept, without a group.', ok: 'Delete', danger: true)) return;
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
