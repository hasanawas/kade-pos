import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../data/repo.dart';
import '../data/industries.dart';
import '../data/models.dart';
import '../data/pictures.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'dashboard.dart';
import 'photos.dart';
import 'products_screen.dart';
import 'ui.dart';

bool hasStarterList(ShopConfig c) => c.line.items.isNotEmpty || (c.readyList?.isNotEmpty ?? false);

/// A ready list of common things. The owner types a price next to what they sell and saves them all at once.
/// It is theirs to change: names, pictures, units and groups, with rows added or taken off.
class StarterList extends StatefulWidget {
  const StarterList({super.key});
  @override
  State<StarterList> createState() => _StarterListState();
}

class _StarterListState extends State<StarterList> {
  final prices = <String, TextEditingController>{};
  final counts = <String, TextEditingController>{};
  Map<String, Product> have = {};
  Map<String, Uint8List> photos = {};
  bool busy = false;

  /// The list as it is now. Each change is saved at once, so it is still there the next time.
  late List<(String, List<ReadyItem>)> groups = _load();

  /// Suppliers and home businesses also see what they buy to make things.
  bool get _materials {
    final c = context.read<AppState>().config!;
    return c.features.production || c.type == BusinessType.home;
  }

  List<(String, List<ReadyItem>)> _load() => [for (final (g, l) in context.read<AppState>().config!.ownReadyList) (g, [...l])];

  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    final repo = context.read<AppState>().repo;
    final all = await repo.products(), ph = await repo.productPhotos();
    if (!mounted) return;
    setState(() {
      have = {for (final p in all) p.name: p};
      photos = ph;
    });
  }

  @override
  void dispose() {
    for (final c in [...prices.values, ...counts.values]) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _ctl(Map<String, TextEditingController> m, String k) => m.putIfAbsent(k, TextEditingController.new);
  String _key(ReadyItem i) => '${i.material}${i.name}';
  int _price(ReadyItem i) => toCents(prices[_key(i)]?.text ?? '');

  Future<void> _keep() async {
    final app = context.read<AppState>();
    setState(() {});
    await app.saveConfig(app.config!..ownReadyList = groups);
  }

  Future<void> save(AppState app) async {
    setState(() => busy = true);
    final repo = app.repo;
    try {
      final cats = {for (final c in await repo.categories()) c.name: c.id};
      for (final (group, lines) in groups) {
        for (final i in lines) {
          final price = _price(i);
          if (price <= 0 || have.containsKey(i.name)) continue;
          final cat = i.material ? null : cats[group] ??= (await repo.saveCategory(name: group)).id;
          final p = Product(
            id: newId(), name: i.name, nameLocal: i.local, categoryId: cat, unit: i.unit, soldByWeight: measuredUnits.contains(i.unit),
            priceCents: i.material ? 0 : price, costCents: i.material ? price : 0, isMaterial: i.material, active: !i.material,
            trackStock: i.counted, reorderLevel: i.counted ? app.config!.lowStockDefault : 0, createdAt: nowIso(),
          );
          await repo.saveProduct(p, openingStock: i.counted ? double.tryParse(counts[_key(i)]?.text.trim() ?? '') ?? 0 : 0);
          if (i.photo.isNotEmpty) await repo.saveProductPhoto(p.id, base64Decode(i.photo));
          have = {...have, i.name: p};
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => busy = false);
        toast(context, '$e', error: true);
      }
      return;
    }
    app.changed();
    if (!mounted) return;
    Navigator.pop(context);
  }

  bool _taken(String name, [ReadyItem? but]) => groups.any((g) => g.$2.any((x) => x != but && x.name.toLowerCase() == name.toLowerCase()));

  /// Adds a row to [group], or changes [old]. Prices already typed stay with the row.
  Future<void> edit(int group, [ReadyItem? old]) async {
    final app = context.read<AppState>();
    final r = await showModalBottomSheet<Object>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _RowSheet(old: old, material: old?.material ?? groups[group].$1 == materialsGroup, units: app.config!.line.units, counts: app.features.stock, taken: (n) => _taken(n, old)),
    );
    if (r == null || !mounted) return;
    final list = groups[group].$2;
    if (r == 'remove') {
      list.remove(old);
    } else {
      final item = r as ReadyItem;
      if (old == null) {
        list.add(item);
      } else {
        list[list.indexOf(old)] = item;
        if (_key(old) != _key(item)) {
          for (final m in [prices, counts]) {
            final c = m.remove(_key(old));
            if (c != null) m[_key(item)] = c;
          }
        }
      }
    }
    await _keep();
  }

  Future<void> picture(int group, ReadyItem i) async {
    final b = await pickPhoto(context, canRemove: i.photo.isNotEmpty, name: i.name);
    if (b == null || !mounted) return;
    final list = groups[group].$2;
    list[list.indexOf(i)] = i.change(photo: b.isEmpty ? '' : base64Encode(b));
    await _keep();
  }

  Future<void> nameGroup([int? at]) async {
    final v = (await askText(context, at == null ? 'New group' : 'Change the group name', label: 'Group name', initial: at == null ? '' : tr(groups[at].$1)))?.trim();
    if (v == null || v.isEmpty || !mounted || (at != null && v == tr(groups[at].$1))) return;
    if (groups.any((g) => g.$1 == v)) return toast(context, 'It is already in the list', error: true);
    if (at == null) {
      // New groups go before the materials, which stay last.
      final m = groups.indexWhere((g) => g.$1 == materialsGroup);
      groups.insert(m < 0 ? groups.length : m, (v, []));
    } else {
      groups[at] = (v, groups[at].$2);
    }
    await _keep();
  }

  Future<void> reset() async {
    if (!await confirm(context, 'Put the first list back?', 'Your changes to this list are lost. Items you already saved stay as they are.', ok: 'Put it back') || !mounted) return;
    final app = context.read<AppState>();
    await app.saveConfig(app.config!..readyList = null);
    if (mounted) setState(() => groups = _load());
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final n = [for (final (_, l) in groups) for (final i in l) if (!have.containsKey(i.name) && _price(i) > 0) i].length;
    Widget box(TextEditingController c, String hint) => Expanded(
          child: TextField(
            controller: c,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(hintText: tr(hint), contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
            onChanged: (_) => setState(() {}),
          ),
        );
    Widget row(int g, ReadyItem i) {
      final p = have[i.name];
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Tooltip(
            message: tr('Change the picture'),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: p == null ? () => picture(g, i) : () => open(p),
              child: ProductThumb(p != null && photos[p.id] != null ? photos[p.id] : (i.photo.isEmpty ? null : base64Decode(i.photo)), name: i.name, size: 60),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              InkWell(
                onTap: p == null ? () => edit(g, i) : () => open(p),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(i.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
                      if (i.local.isNotEmpty) Text(i.local, style: const TextStyle(color: inkSoft, fontSize: 13)),
                      if (p != null) Text('Already added · ${app.money(i.material ? p.costCents : p.priceCents)}', style: const TextStyle(color: inkTeal, fontSize: 13)),
                    ]),
                  ),
                  Padding(padding: const EdgeInsets.fromLTRB(8, 4, 10, 4), child: Icon(Icons.edit_outlined, size: 20, color: inkSoft, semanticLabel: tr('Change'))),
                ]),
              ),
              if (p == null)
                Padding(
                  padding: const EdgeInsets.only(top: 8, right: 8),
                  child: Row(children: [
                    box(_ctl(prices, _key(i)), i.unit == 'each' ? (i.material ? 'Cost' : 'Price') : 'Per ${i.unit}'),
                    if (i.counted && app.features.stock) ...[const SizedBox(width: 8), box(_ctl(counts, _key(i)), i.unit == 'each' ? 'Count' : '${unitWord(2, i.unit)} left')],
                  ]),
                ),
            ]),
          ),
        ]),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(app.config!.itemsWord), actions: [
        if (app.config!.readyList != null)
          PopupMenuButton<String>(
            tooltip: tr('More choices'),
            onSelected: (_) => reset(),
            itemBuilder: (_) => const [PopupMenuItem(value: 'reset', child: Text('Put the first list back'))],
          ),
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: n == 0 || busy ? null : () => save(app),
            child: Text(n == 0 ? 'Type a price to add it' : 'Save $n'),
          ),
        ),
      ),
      // Every row stays built, so prices typed far apart are all kept.
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Type your price next to what you sell. Leave the rest empty.', style: TextStyle(color: inkSoft, fontSize: 14.5)),
          const Text('Tap a name or a picture to change it.', style: TextStyle(color: inkSoft, fontSize: 14.5)),
          for (final (g, (group, lines)) in groups.indexed)
            if (_materials || group != materialsGroup) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 14, 0, 4),
                child: Row(children: [
                  Flexible(child: Text(group, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
                  if (group != materialsGroup) IconButton(tooltip: tr('Change the group name'), visualDensity: VisualDensity.compact, onPressed: () => nameGroup(g), icon: const Icon(Icons.edit_outlined, size: 18, color: inkSoft)),
                ]),
              ),
              FlatCard(
                margin: EdgeInsets.zero,
                child: Column(children: [
                  for (final i in lines) ...[row(g, i), const Divider(height: 1)],
                  InkWell(
                    onTap: () => edit(g),
                    child: const Padding(
                      padding: EdgeInsets.all(14),
                      child: Row(children: [Icon(Icons.add, color: inkTeal), SizedBox(width: 10), Expanded(child: Text('Add your own', style: TextStyle(color: inkTeal, fontWeight: FontWeight.w700, fontSize: 15)))]),
                    ),
                  ),
                ]),
              ),
            ],
          const SizedBox(height: 14),
          OutlinedButton.icon(onPressed: nameGroup, icon: const Icon(Icons.create_new_folder_outlined), label: const Text('Add a group')),
        ]),
      ),
    );
  }

  /// Something already saved opens on its own page.
  Future<void> open(Product p) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => ProductForm(product: p)));
    if (mounted) await refresh();
  }
}

/// Changes one row of the list, or fills in a new one. Returns the row, or 'remove'.
class _RowSheet extends StatefulWidget {
  final ReadyItem? old;
  final bool material, counts;
  final List<String> units;
  final bool Function(String) taken;
  const _RowSheet({required this.old, required this.material, required this.units, required this.counts, required this.taken});
  @override
  State<_RowSheet> createState() => _RowSheetState();
}

class _RowSheetState extends State<_RowSheet> {
  late final name = TextEditingController(text: widget.old?.name), local = TextEditingController(text: widget.old?.local);
  late String unit = widget.old?.unit ?? widget.units.first, photo = widget.old?.photo ?? '';
  late bool counted = widget.old?.counted ?? true, allUnits = false;

  @override
  void dispose() {
    name.dispose();
    local.dispose();
    super.dispose();
  }

  Future<void> save() async {
    final n = name.text.trim();
    if (n.isEmpty) return toast(context, 'Enter the name', error: true);
    if (widget.taken(n)) return toast(context, 'It is already in the list', error: true);
    // A new name that no picture suits keeps the one it had.
    final was = widget.old == null ? null : pictureFor(widget.old!.name);
    if (photo.isEmpty && was != null && pictureFor(n) == null) {
      final b = await rootBundle.load(pictureAsset(was));
      if (!mounted) return;
      photo = base64Encode(b.buffer.asUint8List(b.offsetInBytes, b.lengthInBytes));
    }
    Navigator.pop<Object>(context, (name: n, local: local.text.trim(), unit: unit, counted: counted, material: widget.material, photo: photo));
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 20, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(widget.old == null ? 'Add your own' : 'Change this item', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
            const SizedBox(height: 14),
            Row(children: [
              InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () async {
                  final b = await pickPhoto(context, canRemove: photo.isNotEmpty, name: name.text);
                  if (b != null && mounted) setState(() => photo = b.isEmpty ? '' : base64Encode(b));
                },
                child: Column(children: [
                  ProductThumb(photo.isEmpty ? null : base64Decode(photo), name: name.text, size: 78, icon: Icons.add_a_photo_outlined),
                  const SizedBox(height: 4),
                  const Text('Change', style: TextStyle(color: inkTeal, fontWeight: FontWeight.w600, fontSize: 13)),
                ]),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(children: [
                  TextField(controller: name, autofocus: widget.old == null, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(labelText: tr('Name *')), onChanged: (_) => setState(() {})),
                  const SizedBox(height: 10),
                  TextField(controller: local, decoration: InputDecoration(labelText: tr('Name in Sinhala or Tamil'))),
                ]),
              ),
            ]),
            const SizedBox(height: 14),
            const Text('Sold by', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Wrap(spacing: 8, children: [
              for (final u in {...widget.units, unit, if (allUnits) ...everyUnit}) ChoiceChip(showCheckmark: false, label: Text(unitName(u)), selected: unit == u, onSelected: (_) => setState(() => unit = u)),
              if (!allUnits) ActionChip(label: const Text('Other'), onPressed: () => setState(() => allUnits = true)),
            ]),
            if (widget.counts) SwitchListTile(contentPadding: EdgeInsets.zero, value: counted, onChanged: (v) => setState(() => counted = v), title: const Text('Count how many are left')),
            const SizedBox(height: 10),
            FilledButton(style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)), onPressed: save, child: Text(widget.old == null ? 'Add' : 'Save')),
            if (widget.old != null) TextButton.icon(onPressed: () => Navigator.pop<Object>(context, 'remove'), icon: const Icon(Icons.delete_outline), label: const Text('Take it off the list')),
          ]),
        ),
      );
}
