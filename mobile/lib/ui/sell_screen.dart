import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../data/repo.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'photos.dart';
import 'pay_screen.dart';
import 'receipt.dart';
import 'products_screen.dart';
import 'scan_actions.dart';
import 'shift_screen.dart';

class SellScreen extends StatefulWidget {
  const SellScreen({super.key});
  @override
  State<SellScreen> createState() => _SellScreenState();
}

class _SellScreenState extends State<SellScreen> {
  final search = TextEditingController();
  final searchFocus = FocusNode();
  List<Product> products = [];
  Map<String, Uint8List> photos = {};
  List<Category> cats = [];
  String? cat;
  int openCount = 0;
  int loadedRev = -1;

  Future<void> load(AppState app) async {
    loadedRev = app.rev;
    final p = (await app.repo.products(includeHidden: false)).where((x) => !x.isMaterial).toList();
    final ph = await app.repo.productPhotos();
    final c = await app.repo.categories();
    final o = await app.repo.openOrders();
    if (!mounted) return;
    setState(() {
      products = p;
      photos = ph;
      cats = c;
      openCount = o.length;
    });
  }

  Cart get cart => context.read<AppState>().cart;

  Future<void> add(Product p) async {
    if (await addToCart(context, context.read<AppState>(), p)) search.clear();
  }

  Future<void> lookup(String code) async {
    final c = code.trim();
    if (c.isEmpty) return;
    final app = context.read<AppState>();
    final byCode = await app.repo.productByBarcode(c);
    if (byCode != null && byCode.active) return add(byCode);
    final r = results(c);
    if (r.length == 1) return add(r.first);
    if (r.isEmpty && mounted) toast(context, 'Nothing found for "$c"', error: true);
  }

  List<Product> results(String q) {
    final s = q.trim().toLowerCase();
    if (s.isEmpty) return [];
    return products.where((p) => p.name.toLowerCase().contains(s) || p.nameLocal.contains(q.trim()) || (p.barcode.isNotEmpty && p.barcode.startsWith(s))).take(30).toList();
  }

  Future<void> scan() => scanToBill(context, context.read<AppState>());

  Future<void> addItem() => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProductForm()));

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    if (loadedRev != app.rev) load(app);
    final f = app.features;
    final c = app.cart;

    if (f.shifts && app.shift == null) {
      return Scaffold(appBar: AppBar(title: const Text('Sell')), body: const OpenShiftPanel());
    }

    final title = c.tableName.isNotEmpty ? c.tableName : (f.tables ? 'Takeaway' : 'New bill');
    final searching = search.text.trim().isNotEmpty;
    final showGrid = f.menuGrid && !searching;

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          if (f.barcode) IconButton(tooltip: 'Scan barcode', onPressed: scan, icon: const Icon(Icons.qr_code_scanner)),
          if (f.tables)
            TextButton.icon(onPressed: () => openTables(app), icon: const Icon(Icons.table_restaurant), label: Text('Tables${openCount > 0 ? ' ($openCount)' : ''}'))
          else
            IconButton(tooltip: 'Bills on hold', onPressed: openCount == 0 ? null : () => openHeld(app), icon: Badge(isLabelVisible: openCount > 0, label: Text('$openCount'), child: const Icon(Icons.pause_circle_outline))),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: TextField(
            controller: search,
            focusNode: searchFocus,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: f.barcode ? 'Scan or type item name' : 'Search items',
              suffixIcon: searching ? IconButton(onPressed: () => setState(search.clear), icon: const Icon(Icons.close)) : null,
            ),
            onChanged: (_) => setState(() {}),
            onSubmitted: (v) {
              lookup(v);
              searchFocus.requestFocus();
            },
          ),
        ),
        if (showGrid && cats.isNotEmpty)
          SizedBox(
            height: 48,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8), children: [
              Padding(padding: const EdgeInsets.all(4), child: ChoiceChip(label: const Text('All'), selected: cat == null, onSelected: (_) => setState(() => cat = null))),
              for (final k in cats)
                Padding(padding: const EdgeInsets.all(4), child: ChoiceChip(label: Text(k.name), selected: cat == k.id, onSelected: (_) => setState(() => cat = k.id))),
            ]),
          ),
        Expanded(
          child: searching
              ? _results(app)
              : showGrid
                  ? _grid(app)
                  : _cartList(app),
        ),
        _bottomBar(app, showCartButton: showGrid || searching),
      ]),
    );
  }

  Widget _results(AppState app) {
    final r = results(search.text);
    if (r.isEmpty) return const EmptyState(Icons.search_off, 'No items match');
    return ListView.separated(
      itemCount: r.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (_, i) => ListTile(
        leading: photos[r[i].id] == null ? null : ProductThumb(photos[r[i].id], size: 40),
        title: Text(r[i].name),
        subtitle: r[i].nameLocal.isEmpty ? null : Text(r[i].nameLocal),
        trailing: Text('${app.money(r[i].priceCents)}${r[i].soldByWeight ? ' /kg' : ''}'),
        onTap: () => add(r[i]),
      ),
    );
  }

  Widget _grid(AppState app) {
    final shown = products.where((p) => cat == null || p.categoryId == cat).toList();
    if (products.isEmpty) return _noItems(app);
    if (shown.isEmpty) return const EmptyState(Icons.inventory_2, 'Nothing in this group yet.');
    final inCart = {for (final l in app.cart.lines) l.productId: (app.cart.lines.where((x) => x.productId == l.productId).fold(0.0, (s, x) => s + x.qty))};
    return GridView.builder(
      padding: const EdgeInsets.all(8),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 170, mainAxisExtent: 92, crossAxisSpacing: 8, mainAxisSpacing: 8),
      itemCount: shown.length,
      itemBuilder: (_, i) {
        final p = shown[i];
        final n = inCart[p.id];
        return Material(
          color: n != null ? brandPrimary.withValues(alpha: 0.12) : Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => add(p),
            onLongPress: () => setState(() => app.cart.lines.removeWhere((l) => l.productId == p.id)),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (photos[p.id] == null)
                  Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600))
                else
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    ProductThumb(photos[p.id], size: 38),
                    const SizedBox(width: 8),
                    Expanded(child: Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
                  ]),
                const Spacer(),
                Row(children: [
                  Expanded(child: Text(app.money(p.priceCents), style: const TextStyle(color: brandPrimary, fontWeight: FontWeight.w600))),
                  if (n != null) CircleAvatar(radius: 12, backgroundColor: brandPrimary, child: Text(qtyText(n, 'each'), style: const TextStyle(fontSize: 11, color: Colors.white))),
                ]),
              ]),
            ),
          ),
        );
      },
    );
  }

  Widget _cartList(AppState app) {
    if (!app.cart.isEmpty) return CartLinesView(onChanged: () => app.cartChanged());
    final scanner = app.features.barcode;
    if (products.isEmpty) return _noItems(app);
    // An empty bill shows the ways to start one: scan, or tap an item.
    return ListView(padding: const EdgeInsets.only(bottom: 12), children: [
      if (scanner)
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(64), backgroundColor: brandSecondary, foregroundColor: brandPrimary),
            onPressed: scan,
            icon: const Icon(Icons.qr_code_scanner, size: 28),
            label: const Text('Scan items', style: TextStyle(fontSize: 18)),
          ),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Text(scanner ? 'Or tap an item to sell it' : 'Tap an item to sell it', style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      for (final p in products.take(60))
        ListTile(
          leading: ProductThumb(photos[p.id]),
          title: Text(p.name),
          subtitle: Text('${app.money(p.priceCents)}${p.soldByWeight ? ' per ${p.unit}' : ''}'),
          trailing: const Icon(Icons.add_circle_outline, size: 28),
          onTap: () => add(p),
        ),
    ]);
  }

  Widget _noItems(AppState app) => EmptyState(
        Icons.inventory_2,
        app.isManager ? 'Add what you sell first. Then you can sell it from here.' : 'No items yet. Ask the owner to add them.',
        action: app.isManager ? 'Add your first item' : null,
        onAction: addItem,
      );

  Widget _bottomBar(AppState app, {required bool showCartButton}) {
    final c = app.cart;
    final f = app.features;
    final total = c.totalCents(app.config!.servicePct);
    return Material(
      elevation: 3,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.black26,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              if (f.credit) Expanded(child: _customerChip(app)) else const Spacer(),
              if (f.discounts && !c.isEmpty)
                TextButton.icon(onPressed: () => billDiscount(app), icon: const Icon(Icons.percent, size: 18), label: Text(c.billDiscountCents > 0 ? '-${amount(c.billDiscountCents)}' : 'Discount')),
              if (!c.isEmpty)
                IconButton(
                  tooltip: f.tables ? 'Save order' : 'Hold bill',
                  onPressed: () => holdOrSave(app),
                  icon: Icon(f.tables ? Icons.save : Icons.pause),
                ),
              if (!c.isEmpty)
                IconButton(tooltip: 'Clear', onPressed: () => clear(app), icon: const Icon(Icons.delete_outline)),
            ]),
            Row(children: [
              if (showCartButton && !c.isEmpty)
                OutlinedButton(
                  onPressed: () => showModalBottomSheet(context: context, isScrollControlled: true, showDragHandle: true, builder: (_) => const CartSheet()),
                  child: Text('${qtyText(c.itemCount, 'each')} items'),
                ),
              if (f.kitchenTickets && !c.isEmpty) ...[
                const SizedBox(width: 8),
                IconButton.outlined(tooltip: 'Send to kitchen', onPressed: () => sendToKitchen(app), icon: const Icon(Icons.soup_kitchen)),
              ],
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                  onPressed: c.isEmpty ? null : () => pay(app),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('Pay  ${app.money(total)}', maxLines: 1, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                  ),
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _customerChip(AppState app) {
    return FutureBuilder<List<Customer>>(
      future: app.repo.customers(),
      builder: (_, snap) {
        final name = snap.data?.where((x) => x.id == app.cart.customerId).firstOrNull?.name;
        return Align(
          alignment: Alignment.centerLeft,
          child: ActionChip(
            avatar: const Icon(Icons.person, size: 18),
            label: Text(name ?? 'Add customer', overflow: TextOverflow.ellipsis),
            onPressed: () async {
              final picked = await pickCustomer(context, app, snap.data ?? []);
              if (picked == null) return;
              app.cart.customerId = picked.isEmpty ? null : picked;
              app.cartChanged();
            },
          ),
        );
      },
    );
  }

  Future<void> billDiscount(AppState app) async {
    final c = app.cart;
    final base = c.subtotalCents - c.lineDiscountCents;
    final cents = await discountDialog(context, app, 'Bill discount', base);
    if (cents == null) return;
    if (!mounted) return;
    if (!await discountAllowed(context, app, cents, base)) return;
    c.billDiscountCents = cents;
    app.cartChanged();
  }

  Future<void> holdOrSave(AppState app) async {
    final c = app.cart;
    String? label;
    if (!app.features.tables) {
      final now = TimeOfDay.now().format(context);
      label = await askText(context, 'Hold this bill', label: 'Name (optional)', hint: 'e.g. lady in blue');
      if (label == null) return;
      if (label.trim().isEmpty) label = 'Held $now';
    }
    await app.repo.saveOpenOrder(c, label: label);
    app.setCart(Cart());
    app.changed();
    if (mounted) toast(context, app.features.tables ? 'Order saved' : 'Bill on hold');
  }

  Future<void> clear(AppState app) async {
    if (!await confirm(context, 'Clear this bill?', 'All items will be removed.', ok: 'Clear', danger: true)) return;
    if (app.cart.openOrderId != null) await app.repo.deleteOpenOrder(app.cart.openOrderId!);
    app.setCart(Cart());
    app.changed();
  }

  Future<void> sendToKitchen(AppState app) async {
    final c = app.cart;
    final fresh = c.lines.where((l) => l.qty > l.sentQty).map((l) => (l, l.qty - l.sentQty)).toList();
    if (fresh.isEmpty) return toast(context, 'Everything on this order is already in the kitchen');
    await shareKitchenTicket(context, app, c.tableName.isEmpty ? 'Takeaway' : c.tableName, fresh);
    for (final (l, _) in fresh) {
      l.sentQty = l.qty;
    }
    c.openOrderId = await app.repo.saveOpenOrder(c);
    app.changed();
  }

  Future<void> pay(AppState app) async {
    final sale = await Navigator.push<Sale>(context, MaterialPageRoute(builder: (_) => const PayScreen()));
    if (sale == null || !mounted) return;
    app.setCart(Cart());
    app.changed();
    await Navigator.push(context, MaterialPageRoute(builder: (_) => ReceiptScreen(saleId: sale.id, justPaid: true)));
  }

  Future<void> openHeld(AppState app) async {
    final orders = await app.repo.openOrders();
    if (!mounted) return;
    final id = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => ListView(shrinkWrap: true, children: [
        const ListTile(title: Text('Bills on hold', style: TextStyle(fontWeight: FontWeight.bold))),
        for (final o in orders)
          ListTile(
            title: Text(o['label'] as String),
            subtitle: Text(app.money(Cart.decode(o['cart_json'] as String).totalCents(app.config!.servicePct))),
            trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () async {
              await app.repo.deleteOpenOrder(o['id'] as String);
              app.changed();
              if (c.mounted) Navigator.pop(c);
            }),
            onTap: () => Navigator.pop(c, o['id'] as String),
          ),
      ]),
    );
    if (id == null) return;
    if (!app.cart.isEmpty) await app.repo.saveOpenOrder(app.cart, label: 'Held ${DateTime.now().hour}:${DateTime.now().minute.toString().padLeft(2, '0')}');
    final o = orders.firstWhere((x) => x['id'] == id);
    await app.repo.deleteOpenOrder(id);
    app.setCart(Cart.decode(o['cart_json'] as String));
    app.changed();
  }

  Future<void> openTables(AppState app) async {
    final picked = await Navigator.push<Cart>(context, MaterialPageRoute(builder: (_) => const TablesScreen()));
    if (picked == null) return;
    // Keep what was on screen: save it as an order first.
    if (!app.cart.isEmpty) await app.repo.saveOpenOrder(app.cart, label: app.cart.tableName.isEmpty ? 'Takeaway' : null);
    app.setCart(picked);
    app.changed();
  }
}

/// Puts an item on the current bill, asking for the weight if it is sold loose. Returns false if cancelled.
Future<bool> addToCart(BuildContext context, AppState app, Product p) async {
  var q = 1.0;
  if (p.soldByWeight) {
    final w = await weighDialog(context, p, app);
    if (w == null) return false;
    q = w;
  }
  final cart = app.cart;
  final same = cart.lines.where((l) => l.productId == p.id && !l.soldByWeight && l.discountCents == 0 && l.note.isEmpty).firstOrNull;
  if (same != null && !p.soldByWeight) {
    same.qty += q;
  } else {
    cart.lines.add(CartLine(key: newId(), productId: p.id, name: p.name, nameLocal: p.nameLocal, unit: p.unit, soldByWeight: p.soldByWeight, qty: q, unitPriceCents: p.priceCents, costCents: p.costCents));
  }
  app.cartChanged();
  return true;
}

/// The lines of the current bill, with tap-to-edit.
class CartLinesView extends StatelessWidget {
  final VoidCallback onChanged;
  const CartLinesView({super.key, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = app.cart;
    return ListView.separated(
      itemCount: c.lines.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final l = c.lines[c.lines.length - 1 - i]; // newest on top
        return ListTile(
          title: Text(l.name),
          subtitle: Text([
            '${qtyText(l.qty, l.unit)} × ${amount(l.unitPriceCents)}',
            if (l.discountCents > 0) 'discount -${amount(l.discountCents)}',
            if (l.note.isNotEmpty) l.note,
            if (l.sentQty > 0 && l.sentQty >= l.qty) 'in kitchen',
          ].join(' · ')),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            if (!l.soldByWeight)
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () {
                  if (l.qty <= 1) {
                    c.lines.remove(l);
                  } else {
                    l.qty -= 1;
                  }
                  onChanged();
                },
                icon: const Icon(Icons.remove_circle_outline),
              ),
            if (!l.soldByWeight)
              IconButton(visualDensity: VisualDensity.compact, onPressed: () {
                l.qty += 1;
                onChanged();
              }, icon: const Icon(Icons.add_circle_outline)),
            SizedBox(width: 84, child: Text(amount(l.totalCents), textAlign: TextAlign.right, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
          ]),
          onTap: () => editLine(context, app, l, onChanged),
        );
      },
    );
  }
}

class CartSheet extends StatelessWidget {
  const CartSheet({super.key});
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = app.cart;
    final svc = app.config!.servicePct;
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.7,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            Text(c.tableName.isEmpty ? 'This bill' : c.tableName, style: Theme.of(context).textTheme.titleMedium),
            const Spacer(),
            Text(app.money(c.totalCents(svc)), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          ]),
        ),
        if (svc > 0) Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Align(alignment: Alignment.centerRight, child: Text('includes service charge $svc%: ${amount(c.serviceCents(svc))}'))),
        const Divider(),
        Expanded(child: c.isEmpty ? const EmptyState(Icons.shopping_basket, 'Empty') : CartLinesView(onChanged: app.cartChanged)),
      ]),
    );
  }
}

Future<void> editLine(BuildContext context, AppState app, CartLine l, VoidCallback onChanged) async {
  await showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) => Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.of(c).viewInsets.bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(l.name, style: Theme.of(c).textTheme.titleLarge),
        Text('${qtyText(l.qty, l.unit)} × ${app.money(l.unitPriceCents)} = ${app.money(l.totalCents)}'),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton.icon(
            icon: const Icon(Icons.edit),
            label: Text(l.soldByWeight ? 'Change weight' : 'Set quantity'),
            onPressed: () async {
              final v = await askText(c, l.soldByWeight ? 'Weight (${l.unit})' : 'Quantity', initial: qtyText(l.qty, 'each'), number: true);
              final q = double.tryParse(v ?? '');
              if (q != null && q > 0) {
                l.qty = round3(q);
                onChanged();
                if (c.mounted) Navigator.pop(c);
              }
            },
          ),
          if (app.features.discounts)
            OutlinedButton.icon(
              icon: const Icon(Icons.percent),
              label: const Text('Discount'),
              onPressed: () async {
                final cents = await discountDialog(c, app, l.name, l.grossCents);
                if (cents == null || !c.mounted) return;
                if (!await discountAllowed(c, app, cents, l.grossCents)) return;
                l.discountCents = cents;
                onChanged();
                if (c.mounted) Navigator.pop(c);
              },
            ),
          OutlinedButton.icon(
            icon: const Icon(Icons.notes),
            label: const Text('Note'),
            onPressed: () async {
              final v = await askText(c, 'Note for this item', initial: l.note, hint: 'e.g. less spicy, no sugar');
              if (v != null) {
                l.note = v.trim();
                onChanged();
                if (c.mounted) Navigator.pop(c);
              }
            },
          ),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: Colors.red.shade700),
            icon: const Icon(Icons.delete_outline),
            label: const Text('Remove'),
            onPressed: () {
              app.cart.lines.remove(l);
              onChanged();
              Navigator.pop(c);
            },
          ),
        ]),
      ]),
    ),
  );
}

Future<double?> weighDialog(BuildContext context, Product p, AppState app) {
  final ctl = TextEditingController();
  var byAmount = false;
  return showDialog<double>(
    context: context,
    builder: (c) => StatefulBuilder(builder: (c, set) {
      final v = double.tryParse(ctl.text) ?? 0;
      final perKg = p.unit == 'g' ? 1000 : 1;
      final qty = byAmount ? (p.priceCents == 0 ? 0.0 : toCents(ctl.text) / p.priceCents) : v / perKg;
      final ok = qty > 0;
      return AlertDialog(
        title: Text(p.name),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('${app.money(p.priceCents)} per ${p.unit == 'g' ? 'kg' : p.unit}'),
          const SizedBox(height: 8),
          SegmentedButton<bool>(
            segments: const [ButtonSegment(value: false, label: Text('Weight')), ButtonSegment(value: true, label: Text('Amount'))],
            selected: {byAmount},
            onSelectionChanged: (s) => set(() {
              byAmount = s.first;
              ctl.clear();
            }),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: ctl,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: byAmount ? 'Amount (${app.config!.currency})' : 'Weight (${p.unit == 'g' ? 'grams' : p.unit})'),
            onChanged: (_) => set(() {}),
          ),
          if (!byAmount)
            Wrap(spacing: 6, children: [
              for (final w in [0.25, 0.5, 1.0, 2.0, 5.0]) ActionChip(label: Text('$w kg'), onPressed: () => set(() => ctl.text = '${w * perKg}')),
            ]),
          const SizedBox(height: 8),
          Text(ok ? '${qtyText(qty, 'kg')} = ${app.money((p.priceCents * qty).round())}' : ' ', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(onPressed: ok ? () => Navigator.pop(c, round3(qty)) : null, child: const Text('Add')),
        ],
      );
    }),
  );
}

Future<int?> discountDialog(BuildContext context, AppState app, String label, int baseCents) {
  final ctl = TextEditingController();
  var pct = false;
  return showDialog<int>(
    context: context,
    builder: (c) => StatefulBuilder(builder: (c, set) {
      final cents = pct ? ((baseCents * (double.tryParse(ctl.text) ?? 0)) / 100).round() : toCents(ctl.text);
      final ok = cents >= 0 && cents <= baseCents;
      return AlertDialog(
        title: Text('Discount: $label'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Before discount: ${app.money(baseCents)}'),
          const SizedBox(height: 8),
          SegmentedButton<bool>(
            segments: [ButtonSegment(value: false, label: Text(app.config!.currency)), const ButtonSegment(value: true, label: Text('%'))],
            selected: {pct},
            onSelectionChanged: (s) => set(() => pct = s.first),
          ),
          const SizedBox(height: 12),
          TextField(controller: ctl, autofocus: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), onChanged: (_) => set(() {})),
          const SizedBox(height: 8),
          Text(ok ? 'New price ${app.money(baseCents - cents)}' : 'Too much', style: const TextStyle(fontWeight: FontWeight.bold)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, 0), child: const Text('Remove discount')),
          FilledButton(onPressed: ok ? () => Navigator.pop(c, cents) : null, child: const Text('Apply')),
        ],
      );
    }),
  );
}

/// Discounts above the cashier's own limit need a manager.
Future<bool> discountAllowed(BuildContext context, AppState app, int cents, int base) async {
  if (base <= 0 || cents == 0) return true;
  if (cents / base * 100 <= app.staff!.maxDiscountPct + 1e-9) return true;
  final m = await managerApproval(context, 'A discount of ${app.money(cents)} is above ${app.staff!.name}\'s limit of ${app.staff!.maxDiscountPct}%.');
  return m != null;
}

/// Returns a customer id, '' for walk-in, or null if cancelled.
Future<String?> pickCustomer(BuildContext context, AppState app, List<Customer> customers) {
  return showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) {
      var q = '';
      return StatefulBuilder(builder: (c, set) {
        final shown = customers.where((x) => q.isEmpty || x.name.toLowerCase().contains(q.toLowerCase()) || x.phone.contains(q)).toList();
        return SizedBox(
          height: MediaQuery.of(c).size.height * 0.7,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Name or phone'), onChanged: (v) => set(() => q = v)),
            ),
            ListTile(leading: const Icon(Icons.person_outline), title: const Text('Walk-in customer'), onTap: () => Navigator.pop(c, '')),
            ListTile(
              leading: const Icon(Icons.person_add),
              title: const Text('New customer'),
              onTap: () async {
                final name = await askText(c, 'New customer', label: 'Name', initial: q);
                if (name == null || name.trim().isEmpty) return;
                final cust = await app.repo.saveCustomer(name: name.trim());
                if (c.mounted) Navigator.pop(c, cust.id);
              },
            ),
            const Divider(),
            Expanded(
              child: ListView(children: [
                for (final x in shown) ListTile(title: Text(x.name), subtitle: x.phone.isEmpty ? null : Text(x.phone), onTap: () => Navigator.pop(c, x.id)),
              ]),
            ),
          ]),
        );
      });
    },
  );
}

/// All tables with their open orders. Returns the cart to work on.
class TablesScreen extends StatefulWidget {
  const TablesScreen({super.key});
  @override
  State<TablesScreen> createState() => _TablesScreenState();
}

class _TablesScreenState extends State<TablesScreen> {
  List<Map<String, Object?>> orders = [];

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final o = await context.read<AppState>().repo.openOrders();
    if (mounted) setState(() => orders = o);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final names = [for (var i = 1; i <= app.config!.tableCount; i++) 'Table $i'];
    final other = orders.where((o) => !names.contains(o['table_name'])).toList();
    Widget tile(String label, Map<String, Object?>? order, VoidCallback onTap) {
      final busy = order != null;
      final total = busy ? Cart.decode(order['cart_json'] as String).totalCents(app.config!.servicePct) : 0;
      return Material(
        color: busy ? Colors.orange.shade100 : brandSecondary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const Spacer(),
              Text(busy ? app.money(total) : 'Free', style: TextStyle(color: busy ? Colors.orange.shade900 : const Color(0xFF0F766E))),
            ]),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Tables and orders')),
      body: GridView(
        padding: const EdgeInsets.all(12),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 140, mainAxisExtent: 84, crossAxisSpacing: 10, mainAxisSpacing: 10),
        children: [
          tile('Takeaway', null, () => Navigator.pop(context, Cart())),
          for (final n in names)
            Builder(builder: (_) {
              final o = orders.where((x) => x['table_name'] == n).firstOrNull;
              return tile(n, o, () => Navigator.pop(context, o == null ? Cart(tableName: n) : Cart.decode(o['cart_json'] as String, openOrderId: o['id'] as String)));
            }),
          for (final o in other)
            tile(o['label'] as String, o, () => Navigator.pop(context, Cart.decode(o['cart_json'] as String, openOrderId: o['id'] as String))),
        ],
      ),
    );
  }
}
