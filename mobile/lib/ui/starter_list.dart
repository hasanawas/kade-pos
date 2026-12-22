import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../data/repo.dart';
import '../data/industries.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'dashboard.dart';
import 'ui.dart';

bool hasStarterList(ShopConfig c) => c.line.items.isNotEmpty;

List<(String, List<ReadyItem>)> _groups(ShopConfig c) => c.line.readyList(materials: c.features.production || c.type == BusinessType.home);

/// A ready list of common things. The owner types a price next to what they sell and saves them all at once.
class StarterList extends StatefulWidget {
  const StarterList({super.key});
  @override
  State<StarterList> createState() => _StarterListState();
}

class _StarterListState extends State<StarterList> {
  final prices = <String, TextEditingController>{};
  final counts = <String, TextEditingController>{};
  Set<String> have = {};
  bool busy = false;

  @override
  void initState() {
    super.initState();
    context.read<AppState>().repo.products().then((l) {
      if (mounted) setState(() => have = {for (final p in l) p.name});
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

  Future<void> save(AppState app) async {
    setState(() => busy = true);
    final repo = app.repo;
    try {
      final groups = {for (final c in await repo.categories()) c.name: c.id};
      for (final (group, lines) in _groups(app.config!)) {
        for (final i in lines) {
          final price = _price(i);
          if (price <= 0 || have.contains(i.name)) continue;
          final cat = i.material ? null : groups[group] ??= (await repo.saveCategory(name: group)).id;
          await repo.saveProduct(
            Product(
              id: newId(), name: i.name, nameLocal: i.local, categoryId: cat, unit: i.unit, soldByWeight: measuredUnits.contains(i.unit),
              priceCents: i.material ? 0 : price, costCents: i.material ? price : 0, isMaterial: i.material, active: !i.material,
              trackStock: i.counted, reorderLevel: i.counted ? app.config!.lowStockDefault : 0, createdAt: nowIso(),
            ),
            openingStock: i.counted ? double.tryParse(counts[_key(i)]?.text.trim() ?? '') ?? 0 : 0,
          );
          have = {...have, i.name};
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

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final groups = _groups(app.config!);
    final n = [for (final (_, l) in groups) for (final i in l) if (!have.contains(i.name) && _price(i) > 0) i].length;
    Widget box(TextEditingController c, String hint, double width) => SizedBox(
          width: width,
          child: TextField(
            controller: c,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
            textAlign: TextAlign.right,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(hintText: tr(hint), contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11)),
            onChanged: (_) => setState(() {}),
          ),
        );
    return Scaffold(
      appBar: AppBar(title: Text(app.config!.itemsWord)),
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
          for (final (group, lines) in groups) ...[
            Padding(padding: const EdgeInsets.fromLTRB(2, 18, 2, 8), child: Text(group, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
            FlatCard(
              margin: EdgeInsets.zero,
              child: Column(children: [
                for (final i in lines)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 7, 10, 7),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(i.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                          if (i.local.isNotEmpty) Text(i.local, style: const TextStyle(color: inkSoft, fontSize: 12.5)),
                        ]),
                      ),
                      if (have.contains(i.name))
                        const Text('Already added', style: TextStyle(color: inkTeal))
                      else ...[
                        if (i.counted && app.features.stock) ...[box(_ctl(counts, _key(i)), i.unit == 'each' ? 'Count' : '${unitWord(2, i.unit)} left', 100), const SizedBox(width: 6)],
                        box(_ctl(prices, _key(i)), i.unit == 'each' ? (i.material ? 'Cost' : 'Price') : 'Per ${i.unit}', 100),
                      ],
                    ]),
                  ),
              ]),
            ),
          ],
          const SizedBox(height: 14),
          const Text('You can add your own later with Add item.', style: TextStyle(color: inkSoft)),
        ]),
      ),
    );
  }
}
