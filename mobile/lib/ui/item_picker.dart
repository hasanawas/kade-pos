import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'photos.dart';
import 'products_screen.dart';

/// Minus, the number, plus. Tap the number to type a big quantity.
class QtyStepper extends StatelessWidget {
  final double qty;
  final String unit;
  final ValueChanged<double> onChanged;
  const QtyStepper({super.key, required this.qty, required this.unit, required this.onChanged});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(tooltip: 'Less', onPressed: () => onChanged(qty <= 1 ? 0 : qty - 1), icon: const Icon(Icons.remove_circle_outline, size: 28)),
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () async {
            final n = await askQty(context, unit, initial: qty);
            if (n != null) onChanged(n);
          },
          child: Container(
            constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
            alignment: Alignment.center,
            child: Text(qtyText(qty, unit), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          ),
        ),
        IconButton(tooltip: 'More', onPressed: () => onChanged(qty + 1), icon: const Icon(Icons.add_circle, size: 28, color: brandSecondary)),
      ]);
}

/// Asks "How many?". Returns null if cancelled or not a number.
Future<double?> askQty(BuildContext context, String unit, {double? initial}) async {
  final v = await askText(context, 'How many?', label: unit == 'each' ? 'How many' : 'How much ($unit)', initial: initial == null ? '' : numText(initial), number: true);
  final n = double.tryParse((v ?? '').trim());
  return n == null || n < 0 ? null : n;
}

/// A page to pick several items at once: tap an item to add one, then Done.
/// Returns the items with their quantities.
class ItemPicker extends StatefulWidget {
  final int Function(Product) price;
  final bool materials;
  const ItemPicker({super.key, required this.price, this.materials = false});
  @override
  State<ItemPicker> createState() => _ItemPickerState();
}

class _ItemPickerState extends State<ItemPicker> {
  List<Product>? products;
  Map<String, Uint8List> photos = {};
  final picked = <String, double>{};
  String q = '';

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final repo = context.read<AppState>().repo;
    final ps = await repo.products();
    final ph = await repo.productPhotos();
    if (!mounted) return;
    setState(() {
      products = ps.where((p) => widget.materials || !p.isMaterial).toList();
      photos = ph;
    });
  }

  Future<void> addNew() async {
    final p = await Navigator.push<Product>(context, MaterialPageRoute(builder: (_) => ProductForm(name: q.trim())));
    if (p == null) return;
    picked[p.id] = 1;
    await load();
  }

  Future<void> tap(Product p) async {
    // Loose items need a weight, not a count.
    final n = p.soldByWeight ? await askQty(context, p.unit, initial: picked[p.id]) : (picked[p.id] ?? 0) + 1;
    if (n != null && mounted) set(p, n);
  }

  void set(Product p, double n) => setState(() => n <= 0 ? picked.remove(p.id) : picked[p.id] = n);

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final all = products;
    final s = q.trim().toLowerCase();
    final shown = (all ?? <Product>[]).where((p) => s.isEmpty || p.name.toLowerCase().contains(s) || p.nameLocal.contains(q.trim()) || p.barcode == s).toList();
    final chosen = (all ?? <Product>[]).where((p) => picked.containsKey(p.id)).toList();
    final total = chosen.fold<int>(0, (t, p) => t + (widget.price(p) * picked[p.id]!).round());
    return Scaffold(
      appBar: AppBar(title: const Text('Choose items')),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
            onPressed: chosen.isEmpty ? null : () => Navigator.pop(context, [for (final p in chosen) (p, picked[p.id]!)]),
            child: Text(chosen.isEmpty ? 'Tap the items you want' : 'Done: ${chosen.length} ${chosen.length == 1 ? 'item' : 'items'}  ·  ${app.money(total)}', style: const TextStyle(fontSize: 16)),
          ),
        ),
      ),
      body: all == null
          ? const Center(child: CircularProgressIndicator())
          : Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                child: TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search items'), onChanged: (v) => setState(() => q = v)),
              ),
              Expanded(
                child: ListView(children: [
                  for (final p in shown)
                    ListTile(
                      selected: picked.containsKey(p.id),
                      selectedTileColor: brandSecondary.withValues(alpha: 0.1),
                      selectedColor: brandText,
                      leading: ProductThumb(photos[p.id]),
                      title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text('${app.money(widget.price(p))}${p.unit == 'each' ? '' : ' per ${p.unit}'}'),
                      trailing: picked.containsKey(p.id)
                          ? QtyStepper(qty: picked[p.id]!, unit: p.unit, onChanged: (n) => set(p, n))
                          : const Icon(Icons.add_circle_outline, size: 28),
                      onTap: () => tap(p),
                    ),
                  if (shown.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(all.isEmpty ? 'You have no items yet. Add your first one.' : 'No item called "${q.trim()}".', textAlign: TextAlign.center, style: const TextStyle(fontSize: 16)),
                    ),
                  if (app.isManager)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                        onPressed: addNew,
                        icon: const Icon(Icons.add),
                        label: Text(shown.isEmpty && q.trim().isNotEmpty ? 'Add "${q.trim()}" as a new item' : 'Add a new item'),
                      ),
                    ),
                ]),
              ),
            ]),
    );
  }
}
