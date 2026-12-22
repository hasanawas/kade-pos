
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../data/repo.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'dashboard.dart';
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

/// Three ways to fill a bill: type a price like on a calculator, tap items, or scan.
enum _Way { type, pick }

class _SellScreenState extends State<SellScreen> {
  /// A calculator first. Places with a menu start on their menu.
  late _Way way = context.read<AppState>().features.menuGrid ? _Way.pick : _Way.type;
  String typed = '';
  bool busy = false;
  final search = TextEditingController();
  final searchFocus = FocusNode();
  List<Product> products = [];
  Map<String, Uint8List> photos = {};
  Map<String, double> left = {};
  List<Category> cats = [];
  String? cat;
  int openCount = 0;
  int loadedRev = -1;

  Future<void> load(AppState app) async {
    loadedRev = app.rev;
    final p = (await app.repo.products(includeHidden: false)).where((x) => !x.isMaterial).toList();
    final ph = await app.repo.productPhotos();
    final l = app.features.stock ? await app.repo.stockLevels() : <String, double>{};
    final c = await app.repo.categories();
    final o = await app.repo.openOrders();
    if (!mounted) return;
    setState(() {
      products = p;
      photos = ph;
      left = l;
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

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          if (f.credit) _customer(app),
          if (f.tables)
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              onPressed: () => openTables(app),
              icon: const Icon(Icons.table_restaurant),
              label: Text('Tables${openCount > 0 ? ' ($openCount)' : ''}'),
            ),
          PopupMenuButton<String>(
            tooltip: 'More choices',
            icon: Badge(isLabelVisible: !f.tables && openCount > 0, label: Text('$openCount'), child: const Icon(Icons.more_vert)),
            onSelected: (v) => switch (v) { 'hold' => holdOrSave(app), 'held' => openHeld(app), 'pay' => pay(app), _ => clear(app) },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'pay', enabled: !c.isEmpty, child: const Text('Card, cheque or work out change')),
              PopupMenuItem(value: 'hold', enabled: !c.isEmpty, child: Text(f.tables ? 'Save order' : 'Keep this bill for later')),
              if (!f.tables) PopupMenuItem(value: 'held', enabled: openCount > 0, child: Text('Bills kept for later${openCount > 0 ? ' ($openCount)' : ''}')),
              PopupMenuItem(value: 'clear', enabled: !c.isEmpty, child: const Text('Clear this bill')),
            ],
          ),
        ],
      ),
      body: Column(children: [
        _ways(app),
        if (way == _Way.type)
          Expanded(
            child: Focus(
              autofocus: true,
              onKeyEvent: (_, e) => _hardKey(app, e),
              child: Column(children: [
                Expanded(child: _lines(app)),
                if (f.discounts && !c.isEmpty) _discountRow(app),
                _Keypad(typed: typed, currency: app.config!.currency, onKey: (k) => press(app, k)),
              ]),
            ),
          )
        else ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: TextField(
              controller: search,
              focusNode: searchFocus,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: 'Search items',
                suffixIcon: searching ? IconButton(onPressed: () => setState(search.clear), icon: const Icon(Icons.close)) : null,
              ),
              onChanged: (_) => setState(() {}),
              onSubmitted: (v) {
                lookup(v);
                searchFocus.requestFocus();
              },
            ),
          ),
          if (!searching && cats.length > 1)
            SizedBox(
              height: 48,
              child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
                Padding(padding: const EdgeInsets.all(4), child: ChoiceChip(label: const Text('All'), selected: cat == null, onSelected: (_) => setState(() => cat = null))),
                for (final k in cats)
                  Padding(padding: const EdgeInsets.all(4), child: ChoiceChip(label: Text(k.name), selected: cat == k.id, onSelected: (_) => setState(() => cat = k.id))),
              ]),
            ),
          Expanded(child: searching ? _results(app) : _grid(app)),
        ],
        if (MediaQuery.viewInsetsOf(context).bottom == 0) _bottomBar(app),
      ]),
    );
  }

  Widget _ways(AppState app) {
    Widget part(IconData icon, String label, bool on, VoidCallback onTap) => Expanded(
          child: Material(
            color: on ? Colors.white : Colors.transparent,
            elevation: on ? 1 : 0,
            shadowColor: brandPrimary.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(9),
            child: InkWell(
              borderRadius: BorderRadius.circular(9),
              onTap: onTap,
              child: SizedBox(
                height: 44,
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(icon, size: 19, color: on ? inkTeal : inkSoft),
                  const SizedBox(width: 6),
                  Text(label, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: on ? brandPrimary : const Color(0xFF55677B))),
                ]),
              ),
            ),
          ),
        );
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: const Color(0xFFE6ECF2), borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        part(Icons.dialpad, 'Type price', way == _Way.type, () => setState(() => way = _Way.type)),
        part(Icons.touch_app, 'Pick items', way == _Way.pick, () => setState(() => way = _Way.pick)),
        if (app.features.barcode) part(Icons.qr_code_scanner, 'Scan', false, scan),
      ]),
    );
  }

  // ---------------- Typing a price ----------------

  /// "120" is a price, "120×3" is three of them.
  (int, double)? get _typedValue {
    final parts = typed.split('×');
    final cents = toCents(parts.first);
    final n = parts.length == 1 || parts[1].isEmpty ? 1.0 : (double.tryParse(parts[1]) ?? 0);
    return cents <= 0 || n <= 0 ? null : (cents, round3(n));
  }

  void press(AppState app, String k) {
    if (k == 'add') {
      if (!addTyped(app)) toast(context, 'Type a price first', error: true);
      return;
    }
    setState(() {
      final part = typed.split('×').last;
      if (k == 'back') {
        if (typed.isNotEmpty) typed = typed.substring(0, typed.length - 1);
      } else if (k == '×') {
        if (part.isNotEmpty && !typed.contains('×')) typed += k;
      } else if (k == '.') {
        if (!part.contains('.')) typed += part.isEmpty ? '0.' : '.';
      } else {
        if (part.contains('.') && part.length - part.indexOf('.') + k.length > 3) return; // two decimals
        if (part.length + k.length > 9) return;
        if (part == '0' || (part.isEmpty && k == '00')) {
          if (part == '0') typed = typed.substring(0, typed.length - 1);
          typed += k == '00' ? '0' : k;
        } else {
          typed += k;
        }
      }
    });
  }

  /// A Bluetooth scanner or a real keyboard: long numbers ending in Enter are barcodes, short ones are prices.
  String _keys = '';
  KeyEventResult _hardKey(AppState app, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    if (e.logicalKey == LogicalKeyboardKey.enter || e.logicalKey == LogicalKeyboardKey.numpadEnter) {
      final code = _keys;
      _keys = '';
      if (code.length >= 6 && !code.contains('.')) {
        setState(() => typed = '');
        lookup(code);
      } else if (code.isNotEmpty) {
        press(app, 'add');
      } else {
        return KeyEventResult.ignored;
      }
      return KeyEventResult.handled;
    }
    if (e.logicalKey == LogicalKeyboardKey.backspace) {
      if (_keys.isNotEmpty) _keys = _keys.substring(0, _keys.length - 1);
      press(app, 'back');
      return KeyEventResult.handled;
    }
    final ch = e.character ?? '';
    if (!RegExp(r'^[0-9.]$').hasMatch(ch)) return KeyEventResult.ignored;
    _keys += ch;
    press(app, ch);
    return KeyEventResult.handled;
  }

  /// Puts the typed price on the bill. Returns false when there is nothing to add.
  bool addTyped(AppState app) {
    final v = _typedValue;
    if (v == null) return false;
    final id = newId();
    app.cart.lines.add(CartLine(key: id, productId: '$typedPrefix$id', name: 'Typed price', unit: 'each', qty: v.$2, unitPriceCents: v.$1));
    setState(() => typed = '');
    app.cartChanged();
    return true;
  }

  Widget _lines(AppState app) {
    if (!app.cart.isEmpty) {
      return FlatCard(child: CartLinesView(onChanged: app.cartChanged));
    }
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Type the price of each thing', textAlign: TextAlign.center, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: brandText)),
          const SizedBox(height: 4),
          Text('Tap Add after each one. For three of the same, type 120 × 3.', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey.shade700, fontSize: 14)),
        ]),
      ),
    );
  }

  Widget _discountRow(AppState app) => DiscountRow(
        cents: app.cart.billDiscountCents,
        pct: app.cart.billDiscountPct,
        onTap: () => billDiscount(app),
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      );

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
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 170, mainAxisExtent: app.features.stock ? 106 : 92, crossAxisSpacing: 8, mainAxisSpacing: 8),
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
                if (app.features.stock && p.trackStock) _leftNote(p),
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

  Widget _leftNote(Product p) {
    final n = left[p.id] ?? 0;
    return Text(n <= 0 ? 'None left' : '${leftText(n, p.unit)} left', style: TextStyle(fontSize: 12.5, color: n <= p.reorderLevel ? inkRed : inkSoft));
  }

  Widget _noItems(AppState app) => EmptyState(
        Icons.inventory_2,
        app.isManager ? 'Add what you sell first. Then you can sell it from here.' : 'No items yet. Ask the owner to add them.',
        action: app.isManager ? 'Add your first item' : null,
        onAction: addItem,
      );

  Widget _bottomBar(AppState app) {
    final c = app.cart;
    final f = app.features;
    final pending = _typedValue;
    final extra = pending == null ? 0 : (pending.$1 * pending.$2).round();
    // The total counts the price being typed too, so nothing is missed.
    final service = app.config!.servicePct;
    final total = c.totalCents(service) + (extra * (1 - c.billDiscountPct / 100) * (1 + service / 100)).round();
    final ready = !busy && (!c.isEmpty || extra > 0);
    return Material(
      color: Colors.white,
      child: SafeArea(
        top: false,
        child: Container(
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: hairline))),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              if (way == _Way.pick && !c.isEmpty) ...[
                OutlinedButton(
                  onPressed: () => showModalBottomSheet(context: context, isScrollControlled: true, showDragHandle: true, builder: (_) => const CartSheet()),
                  child: Text('${qtyText(c.itemCount, 'each')} ${c.itemCount == 1 ? 'item' : 'items'}'),
                ),
                const SizedBox(width: 8),
                if (f.kitchenTickets) IconButton.outlined(tooltip: 'Send to kitchen', onPressed: () => sendToKitchen(app), icon: const Icon(Icons.soup_kitchen)),
                if (f.discounts) TextButton(onPressed: () => billDiscount(app), child: Text(c.billDiscountCents > 0 ? '-${amount(c.billDiscountCents)}' : 'Discount', style: const TextStyle(color: inkTeal, fontWeight: FontWeight.w700))),
              ],
              if (way == _Way.type || c.isEmpty) Text(c.discountCents > 0 ? 'Total after ${amount(c.discountCents)} off' : 'Total', style: const TextStyle(color: inkSoft, fontSize: 15)),
              const SizedBox(width: 8),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(app.money(total), style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: brandText)),
                ),
              ),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              if (f.credit) ...[
                Expanded(
                  flex: 2,
                  child: OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(54)), onPressed: ready ? () => quickPay(app, 'credit') : null, child: const Text('On credit', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
                ),
                const SizedBox(width: 10),
              ] else ...[
                Expanded(
                  flex: 2,
                  child: OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(54)), onPressed: ready ? () => pay(app) : null, child: const Text('Card or other', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                flex: 3,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54), backgroundColor: brandSecondary, foregroundColor: brandPrimary),
                  onPressed: ready ? () => quickPay(app, 'cash') : null,
                  icon: const Icon(Icons.payments),
                  label: const Text('Paid cash', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }

  /// The customer on this bill, or a button to add one.
  Widget _customer(AppState app) => FutureBuilder<List<Customer>>(
        future: app.repo.customers(),
        builder: (_, snap) {
          final name = snap.data?.where((x) => x.id == app.cart.customerId).firstOrNull?.name;
          Future<void> choose() async {
            final picked = await pickCustomer(context, app, snap.data ?? []);
            if (picked == null) return;
            app.cart.customerId = picked.isEmpty ? null : picked;
            app.cartChanged();
          }

          if (name == null) return IconButton(tooltip: 'Add customer', onPressed: choose, icon: const Icon(Icons.person_add));
          return TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            onPressed: choose,
            icon: const Icon(Icons.person, size: 18),
            label: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 110), child: Text(name, overflow: TextOverflow.ellipsis)),
          );
        },
      );

  /// One tap to finish: all of it in cash, or all of it in the credit book.
  Future<void> quickPay(AppState app, String method) async {
    if (busy) return;
    addTyped(app);
    final c = app.cart;
    final total = c.totalCents(app.config!.servicePct);
    if (method == 'credit') {
      if (c.customerId == null) {
        final all = await app.repo.customers();
        if (!mounted) return;
        final id = await pickCustomer(context, app, all, title: 'Who will pay later?', walkIn: false);
        if (id == null || id.isEmpty) return;
        c.customerId = id;
        app.cartChanged();
      }
      final who = (await app.repo.customers()).where((x) => x.id == c.customerId).firstOrNull;
      final owes = await app.repo.customerBalance(c.customerId!);
      if (!mounted) return;
      if (who != null && who.creditLimitCents > 0 && owes + total > who.creditLimitCents) {
        return toast(context, '${who.name} would owe ${app.money(owes + total)}, above the limit of ${app.money(who.creditLimitCents)}', error: true);
      }
    }
    setState(() => busy = true);
    try {
      final sale = await app.repo.completeSale(c, [PaymentInput(method, total)], staffId: app.staff!.id, shiftId: app.shift?.id, servicePct: app.config!.servicePct);
      if (mounted) await _done(app, sale);
    } catch (e) {
      if (mounted) toast(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _done(AppState app, Sale sale) async {
    app.setCart(Cart());
    app.changed();
    await Navigator.push(context, MaterialPageRoute(builder: (_) => ReceiptScreen(saleId: sale.id, justPaid: true)));
  }

  Future<void> billDiscount(AppState app) async {
    final c = app.cart;
    final base = c.discountBaseCents;
    final d = await discountDialog(context, app, 'whole bill', base, cents: c.billDiscountCents, pct: c.billDiscountPct);
    if (d == null) return;
    if (!mounted) return;
    if (!await discountAllowed(context, app, d.cents, base)) return;
    c.billDiscountCents = d.cents;
    c.billDiscountPct = d.pct;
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
    addTyped(app);
    final sale = await Navigator.push<Sale>(context, MaterialPageRoute(builder: (_) => const PayScreen()));
    if (sale == null || !mounted) return;
    await _done(app, sale);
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

/// The discount on a bill, always in sight: tap to give one as an amount or a percentage.
class DiscountRow extends StatelessWidget {
  final int cents;
  final double pct;
  final VoidCallback onTap;
  final EdgeInsetsGeometry margin;
  const DiscountRow({super.key, required this.cents, required this.pct, required this.onTap, this.margin = EdgeInsets.zero});
  @override
  Widget build(BuildContext context) => FlatCard(
        margin: margin,
        padding: const EdgeInsets.fromLTRB(14, 11, 12, 11),
        onTap: onTap,
        child: Row(children: [
          const Expanded(child: Text('Discount', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: brandText))),
          Text(cents == 0 ? '${context.watch<AppState>().config!.currency} or %' : '-${amount(cents)}${pct > 0 ? '  (${numText(pct)}%)' : ''}',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: cents == 0 ? inkTeal : inkRed)),
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right, size: 20, color: inkSoft),
        ]),
      );
}

/// The calculator: big keys, with the price being typed above them.
class _Keypad extends StatelessWidget {
  final String typed, currency;
  final void Function(String key) onKey;
  const _Keypad({required this.typed, required this.currency, required this.onKey});

  @override
  Widget build(BuildContext context) {
    // Smaller keys on short phones, so the bill stays in sight.
    final h = MediaQuery.sizeOf(context).height < 720 ? 42.0 : 50.0;
    Widget key(String k, {Widget? face, bool side = false, double? height, String? name}) => Padding(
          padding: const EdgeInsets.all(4),
          child: Semantics(
            label: name,
            button: true,
            child: Material(
              color: side ? mint : Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: side ? const Color(0xFFCFE6E3) : hairline)),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => onKey(k),
                child: SizedBox(height: height ?? h, child: Center(child: face ?? Text(k, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: side ? inkTeal : brandText)))),
              ),
            ),
          ),
        );
    Widget col(List<Widget> c) => Expanded(child: Column(children: c));
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
      child: Column(children: [
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          height: 50,
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: brandSecondary, width: 2)),
          child: Row(children: [
            Text(typed.isEmpty ? 'Type a price' : currency, style: const TextStyle(color: inkSoft, fontSize: 15)),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(typed.isEmpty ? '0' : typed.replaceAll('×', ' × '), key: const ValueKey('typed'), style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: typed.isEmpty ? Colors.black26 : brandText)),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 4),
        Row(children: [
          col([key('1'), key('4'), key('7'), key('00')]),
          col([key('2'), key('5'), key('8'), key('0')]),
          col([key('3'), key('6'), key('9'), key('.')]),
          col([
            key('back', side: true, name: 'Delete', face: const Icon(Icons.backspace_outlined, color: inkTeal, size: 22)),
            key('×', side: true, name: 'Times'),
            key('add', side: true, height: h * 2 + 8, face: const Text('Add', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: inkTeal))),
          ]),
        ]),
      ]),
    );
  }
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
              final v = await askText(c, l.soldByWeight ? 'Weight (${l.unit})' : 'How many', initial: qtyText(l.qty, 'each'), number: true);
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
                final cents = (await discountDialog(c, app, l.name, l.grossCents, cents: l.discountCents))?.cents;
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

/// Asks for a discount as an amount or a percentage. [pct] is 0 when an amount was chosen. Returns null if cancelled.
Future<({int cents, double pct})?> discountDialog(BuildContext context, AppState app, String label, int baseCents, {int cents = 0, double pct = 0}) {
  final ctl = TextEditingController(text: pct > 0 ? numText(pct) : (cents > 0 ? fromCents(cents) : ''));
  final now = pct;
  return _discountDialog(context, app, label, baseCents, ctl, now > 0);
}

Future<({int cents, double pct})?> _discountDialog(BuildContext context, AppState app, String label, int baseCents, TextEditingController ctl, bool pct) {
  return showDialog<({int cents, double pct})>(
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
          TextButton(onPressed: () => Navigator.pop(c, (cents: 0, pct: 0.0)), child: const Text('No discount')),
          FilledButton(onPressed: ok ? () => Navigator.pop(c, (cents: cents, pct: pct ? double.tryParse(ctl.text) ?? 0.0 : 0.0)) : null, child: const Text('Apply')),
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
Future<String?> pickCustomer(BuildContext context, AppState app, List<Customer> customers, {String? title, bool walkIn = true}) {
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
            if (title != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Name or phone'), onChanged: (v) => set(() => q = v)),
            ),
            if (walkIn) ListTile(leading: const Icon(Icons.person_outline), title: const Text('Walk-in customer'), onTap: () => Navigator.pop(c, '')),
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
