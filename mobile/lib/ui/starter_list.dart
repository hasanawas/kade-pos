import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../data/repo.dart';
import '../data/industries.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'dashboard.dart';
import 'ui.dart';

/// Things most small businesses of a kind sell: name, Sinhala name, and whether it is counted.
/// A name in [_byKg] is weighed, with a price for one kg.
typedef _Line = (String, String, bool);

const _byKg = {'Chicken', 'Fish', 'Dried fish', 'Big onions', 'Potatoes', 'Tomatoes', 'Carrots', 'Rice', 'Sugar', 'Dhal', 'Bananas', 'Papaya'};

const _lists = <BusinessType, List<(String, List<_Line>)>>{
  BusinessType.restaurant: [
    ('Rice & curry', [
      ('Rice & curry (veg)', 'එළවළු බත්', false),
      ('Rice & curry (fish)', 'මාළු බත්', false),
      ('Rice & curry (chicken)', 'කුකුල් මස් බත්', false),
      ('Rice & curry (egg)', 'බිත්තර බත්', false),
      ('Fried rice', 'ෆ්‍රයිඩ් රයිස්', false),
    ]),
    ('Kottu & roti', [
      ('Egg kottu', 'බිත්තර කොත්තු', false),
      ('Chicken kottu', 'චිකන් කොත්තු', false),
      ('Parata', 'පරාටා', false),
      ('Pol roti', 'පොල් රොටි', false),
      ('Plain hopper', 'ආප්ප', false),
      ('Egg hopper', 'බිත්තර ආප්ප', false),
      ('String hoppers', 'ඉඳිආප්ප', false),
    ]),
    ('Short eats', [
      ('Fish bun', 'මාළු පාන්', false),
      ('Vegetable roti', 'එළවළු රොටි', false),
      ('Chicken roll', 'චිකන් රෝල්', false),
      ('Vadai', 'වඩේ', false),
    ]),
    ('Drinks', [
      ('Plain tea', 'ප්ලේන්ටි', false),
      ('Milk tea', 'කිරි තේ', false),
      ('Coffee', 'කෝපි', false),
      ('Water bottle', 'වතුර බෝතලය', true),
      ('Soft drink (bottle)', 'බීම බෝතලය', true),
    ]),
  ],
  BusinessType.grocery: [
    ('Eggs, meat & fish', [
      ('Eggs', 'බිත්තර', true),
      ('Chicken', 'කුකුල් මස්', true),
      ('Fish', 'මාළු', true),
      ('Dried fish', 'කරවල', true),
      ('Sausages (packet)', 'සොසේජස්', true),
    ]),
    ('Vegetables & fruit', [
      ('Big onions', 'ලොකු ලූනු', true),
      ('Potatoes', 'අල', true),
      ('Tomatoes', 'තක්කාලි', true),
      ('Carrots', 'කැරට්', true),
      ('Bananas', 'කෙසෙල්', true),
      ('Papaya', 'පැපොල්', true),
      ('Coconut', 'පොල්', true),
    ]),
    ('Every day', [
      ('Bread', 'පාන්', true),
      ('Milk (packet)', 'කිරි', true),
      ('Rice', 'හාල්', true),
      ('Sugar', 'සීනි', true),
      ('Dhal', 'පරිප්පු', true),
      ('Water bottle', 'වතුර බෝතලය', true),
      ('Soft drink (bottle)', 'බීම බෝතලය', true),
    ]),
  ],
  BusinessType.services: [
    ('Hair', [
      ('Haircut (men)', 'කොණ්ඩය කැපීම (පිරිමි)', false),
      ('Haircut (ladies)', 'කොණ්ඩය කැපීම (කාන්තා)', false),
      ('Haircut (child)', 'කොණ්ඩය කැපීම (ළමා)', false),
      ('Beard trim', 'රැවුල කැපීම', false),
      ('Shave', 'රැවුල බෑම', false),
      ('Hair wash', 'කොණ්ඩය සේදීම', false),
      ('Hair colour', 'කොණ්ඩයට පාට කිරීම', false),
      ('Hair straightening', 'කොණ්ඩය කෙළින් කිරීම', false),
    ]),
    ('Beauty', [
      ('Facial', 'ෆේෂල්', false),
      ('Cleanup', 'ක්ලීන්අප්', false),
      ('Threading', 'ත්‍රෙඩින්', false),
      ('Waxing', 'වැක්සින්', false),
      ('Manicure', 'මැනිකියුර්', false),
      ('Pedicure', 'පෙඩිකියුර්', false),
      ('Party make-up', 'පාටි මේකප්', false),
      ('Bridal dressing', 'මනාලියන් සැරසීම', false),
    ]),
  ],
};

bool hasStarterList(ShopConfig c) => c.line.readyList && _lists.containsKey(c.type);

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
  int _price(String name) => toCents(prices[name]?.text ?? '');

  bool _kg(AppState app, String name) => app.config!.type == BusinessType.grocery && _byKg.contains(name);

  Future<void> save(AppState app) async {
    setState(() => busy = true);
    final repo = app.repo;
    try {
      final groups = {for (final c in await repo.categories()) c.name: c.id};
      for (final (group, lines) in _lists[app.config!.type]!) {
        for (final (name, local, counted) in lines) {
          final price = _price(name);
          if (price <= 0 || have.contains(name)) continue;
          final kg = _kg(app, name);
          final cat = groups[group] ??= (await repo.saveCategory(name: group)).id;
          await repo.saveProduct(
            Product(id: newId(), name: name, nameLocal: local, categoryId: cat, priceCents: price, soldByWeight: kg, unit: kg ? 'kg' : 'each', trackStock: counted, reorderLevel: counted ? app.config!.lowStockDefault : 0, createdAt: nowIso()),
            openingStock: counted ? double.tryParse(counts[name]?.text.trim() ?? '') ?? 0 : 0,
          );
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
    final groups = _lists[app.config!.type]!;
    final n = [for (final (_, l) in groups) for (final (name, _, _) in l) if (!have.contains(name) && _price(name) > 0) name].length;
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
                for (final (name, local, counted) in lines)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 7, 10, 7),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                          Text(local, style: const TextStyle(color: inkSoft, fontSize: 12.5)),
                        ]),
                      ),
                      if (have.contains(name))
                        const Text('Already added', style: TextStyle(color: inkTeal))
                      else ...[
                        if (counted && app.features.stock) ...[box(_ctl(counts, name), _kg(app, name) ? 'kg left' : 'Count', 96), const SizedBox(width: 6)],
                        box(_ctl(prices, name), _kg(app, name) ? 'Per kg' : 'Price', 96),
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
