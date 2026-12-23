
import 'package:flutter/services.dart';
import 'ui.dart';
import 'package:provider/provider.dart';

import '../data/industries.dart';
import '../data/models.dart';
import '../data/repo.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'detail_fields.dart';
import 'dashboard.dart';
import 'photos.dart';
import 'pay_screen.dart';
import 'receipt.dart';
import 'products_screen.dart';
import 'scan_actions.dart';
import 'shift_screen.dart';
import 'starter_list.dart';
import '../data/pictures.dart';

class SellScreen extends StatefulWidget {
  const SellScreen({super.key});
  @override
  State<SellScreen> createState() => _SellScreenState();
}

/// The items to choose from, or what is on the bill so far.
enum _View { items, bill }

class _SellScreenState extends State<SellScreen> {
  _View view = _View.items;
  bool busy = false;
  final search = TextEditingController();
  final searchFocus = FocusNode();
  List<Product> products = [];
  Map<String, Uint8List> photos = {};
  Map<String, double> left = {};
  List<Category> cats = [];
  String? cat;

  /// Bills on standby, and table orders.
  List<Map<String, Object?>> open = [];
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
      open = o;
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
              label: Text('Tables${open.isNotEmpty ? ' (${open.length})' : ''}'),
            ),
          PopupMenuButton<String>(
            tooltip: tr('More choices'),
            icon: const Icon(Icons.more_vert),
            onSelected: (v) => switch (v) { 'hold' => saveTable(app), 'name' => nameBill(app), 'pay' => pay(app), _ => clear(app) },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'pay', enabled: !c.isEmpty, child: const Text('Card, cheque or work out change')),
              if (f.tables) PopupMenuItem(value: 'hold', enabled: !c.isEmpty, child: const Text('Save order')) else const PopupMenuItem(value: 'name', child: Text('Name this bill')),
              PopupMenuItem(value: 'clear', enabled: !c.isEmpty, child: const Text('Clear this bill')),
            ],
          ),
        ],
      ),
      body: Focus(
        autofocus: true,
        onKeyEvent: (_, e) => _hardKey(e),
        child: Column(children: [
        if (!f.tables) _bills(app),
        _views(app),
        if (view == _View.bill) ...[
          Expanded(child: _lines(app)),
          if (f.discounts && !c.isEmpty) _discountRow(app),
        ] else ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: TextField(
              controller: search,
              focusNode: searchFocus,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: tr('Search items'),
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
        if (MediaQuery.viewInsetsOf(context).bottom == 0) ...[
          if (!c.isEmpty && app.config!.line.bill.isNotEmpty) BillDetailsRow(fields: app.config!.line.bill, values: c.details, onChanged: app.cartChanged),
          _bottomBar(app),
        ],
      ])),
    );
  }

  // ---------------- Many bills at a time ----------------

  /// The name of the bill on screen: its own, or the first free number.
  String _billName(Cart c) {
    if (c.name.isNotEmpty) return c.name;
    final used = {for (final o in _others(c)) o['label']};
    var n = 1;
    while (used.contains('Bill $n')) {
      n++;
    }
    return 'Bill $n';
  }

  List<Map<String, Object?>> _others(Cart c) => open.where((o) => o['id'] != c.openOrderId).toList();

  /// Every open bill in a row. Tap one to go on with it; the one on screen waits on standby.
  Widget _bills(AppState app) {
    final c = app.cart;
    final service = app.config!.servicePct;
    Widget chip(String name, int total, bool on, VoidCallback? onTap) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: ChoiceChip(
            showCheckmark: false,
            avatar: Icon(on ? Icons.receipt_long : Icons.pause_circle_outline, size: 18, color: on ? inkAccent : inkSoft),
            label: Text(total > 0 ? '$name · ${app.money(total)}' : name),
            selected: on,
            onSelected: (_) => onTap?.call(),
          ),
        );
    return SizedBox(
      height: 52,
      child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(12, 8, 12, 0), children: [
        chip(_billName(c), c.totalCents(service), true, null),
        for (final o in _others(c)) chip(o['label'] as String, Cart.decode(o['cart_json'] as String).totalCents(service), false, () => switchBill(app, o)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: ActionChip(avatar: Icon(Icons.add, size: 18, color: inkAccent), label: const Text('Another bill'), onPressed: c.isEmpty ? null : () => switchBill(app, null)),
        ),
      ]),
    );
  }

  /// Puts the bill on screen on standby and opens [order], or a new bill.
  Future<void> switchBill(AppState app, Map<String, Object?>? order) async {
    if (busy) return;
    busy = true;
    try {
      final c = app.cart;
      if (c.isEmpty) {
        if (c.openOrderId != null) await app.repo.deleteOpenOrder(c.openOrderId!);
      } else {
        c.name = _billName(c);
        c.openOrderId = await app.repo.saveOpenOrder(c, label: c.name);
      }
      final o = await app.repo.openOrders();
      if (!mounted) return;
      open = o;
      view = order == null ? _View.items : _View.bill;
      app.setCart(order == null ? Cart() : (Cart.decode(order['cart_json'] as String, openOrderId: order['id'] as String)..name = order['label'] as String));
      app.changed();
    } finally {
      busy = false;
    }
  }

  Future<void> nameBill(AppState app) async {
    final v = await askText(context, 'Name this bill', label: 'Name', initial: app.cart.name, hint: 'e.g. lady in blue');
    if (v == null || v.trim().isEmpty) return;
    app.cart.name = v.trim();
    app.cartChanged();
  }

  Widget _views(AppState app) {
    final n = app.cart.itemCount;
    Widget part(IconData icon, String label, bool on, VoidCallback onTap) => Expanded(
          child: Material(
            color: on ? cardBg : Colors.transparent,
            elevation: on ? 1 : 0,
            shadowColor: brandPrimary.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(9),
            child: InkWell(
              borderRadius: BorderRadius.circular(9),
              onTap: onTap,
              child: SizedBox(
                height: 44,
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(icon, size: 19, color: on ? inkAccent : inkSoft),
                  const SizedBox(width: 6),
                  Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: on ? inkNavy : inkSoft)))),
                ]),
              ),
            ),
          ),
        );
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: wellBg, borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        part(Icons.inventory_2_outlined, app.config!.itemsWord, view == _View.items, () => setState(() => view = _View.items)),
        part(Icons.receipt_long, n == 0 ? 'This bill' : 'This bill (${numText(n)})', view == _View.bill, () => setState(() => view = _View.bill)),
        if (app.features.barcode) part(Icons.qr_code_scanner, 'Scan', false, scan),
      ]),
    );
  }

  /// A Bluetooth or USB scanner types the barcode and presses Enter.
  String _keys = '';
  KeyEventResult _hardKey(KeyEvent e) {
    if (e is! KeyDownEvent || searchFocus.hasFocus) return KeyEventResult.ignored;
    if (e.logicalKey == LogicalKeyboardKey.enter || e.logicalKey == LogicalKeyboardKey.numpadEnter) {
      final code = _keys;
      _keys = '';
      if (code.length < 4) return KeyEventResult.ignored;
      lookup(code);
      return KeyEventResult.handled;
    }
    final ch = e.character ?? '';
    if (!RegExp(r'^[0-9A-Za-z-]$').hasMatch(ch)) return KeyEventResult.ignored;
    _keys += ch;
    return KeyEventResult.handled;
  }

  /// Something that is not in the items: its price, how many, and a name if they want one.
  Future<void> addOther(AppState app) async {
    final v = await showDialog<({String name, int cents, double qty})>(context: context, builder: (_) => const _OtherItem());
    if (v == null || !mounted) return;
    final id = newId();
    app.cart.lines.add(CartLine(key: id, productId: '$typedPrefix$id', name: v.name.isEmpty ? 'Other item' : v.name, unit: 'each', qty: v.qty, unitPriceCents: v.cents));
    app.cartChanged();
  }

  Widget _lines(AppState app) {
    if (!app.cart.isEmpty) {
      return FlatCard(child: CartLinesView(onChanged: app.cartChanged));
    }
    return EmptyState(Icons.receipt_long, 'Nothing on this bill yet.', action: 'Choose items', onAction: () => setState(() => view = _View.items));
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
        leading: ProductThumb(photos[r[i].id], name: r[i].name, size: 40),
        title: Text(r[i].name),
        subtitle: r[i].nameLocal.isEmpty ? null : Text(r[i].nameLocal),
        trailing: Text('${app.money(r[i].priceCents)}${perUnit(r[i].unit)}'),
        onTap: () => add(r[i]),
      ),
    );
  }

  Widget _grid(AppState app) {
    final shown = products.where((p) => cat == null || p.categoryId == cat).toList();
    if (products.isEmpty) return _noItems(app);
    final inCart = {for (final l in app.cart.lines) l.productId: (app.cart.lines.where((x) => x.productId == l.productId).fold(0.0, (s, x) => s + x.qty))};
    return GridView.builder(
      padding: const EdgeInsets.all(8),
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 170, mainAxisExtent: app.features.stock ? 140 : 122, crossAxisSpacing: 8, mainAxisSpacing: 8),
      itemCount: shown.length + 1,
      itemBuilder: (_, i) {
        if (i == shown.length) return _otherTile(app);
        final p = shown[i];
        final n = inCart[p.id];
        return Material(
          color: n != null ? inkNavy.withValues(alpha: 0.12) : (appDark ? cardBg : Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5)),
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => add(p),
            onLongPress: () => setState(() => app.cart.lines.removeWhere((l) => l.productId == p.id)),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (photos[p.id] == null && pictureFor(p.name) == null)
                  Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600))
                else
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    ProductThumb(photos[p.id], name: p.name, size: 38),
                    const SizedBox(width: 8),
                    Expanded(child: Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
                  ]),
                const Spacer(),
                if (app.features.stock && p.trackStock) _leftNote(p),
                Text('${app.money(p.priceCents)}${perUnit(p.unit)}', maxLines: 1, style: TextStyle(color: inkNavy, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                _PlusMinus(count: n == null ? null : leftText(n, p.unit), onPlus: () => add(p), onMinus: () => takeOne(app, p)),
              ]),
            ),
          ),
        );
      },
    );
  }

  /// One less of [p]. Weighed items go off one weighing at a time.
  void takeOne(AppState app, Product p) {
    final l = app.cart.lines.where((l) => l.productId == p.id).lastOrNull;
    if (l == null) return;
    if (l.soldByWeight || l.qty <= 1) {
      app.cart.lines.remove(l);
    } else {
      l.qty = round3(l.qty - 1);
    }
    app.cartChanged();
  }

  Widget _otherTile(AppState app) => Material(
        color: tint,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => addOther(app),
          child: Padding(
            padding: EdgeInsets.all(10),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.edit_note, color: inkAccent, size: 30),
              SizedBox(height: 6),
              Text('Something not in the list', textAlign: TextAlign.center, style: TextStyle(color: inkAccent, fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
      );

  Widget _leftNote(Product p) {
    final n = left[p.id] ?? 0;
    return Text(n <= 0 ? 'None left' : '${leftText(n, p.unit)} left', style: TextStyle(fontSize: 12.5, color: n <= p.reorderLevel ? inkRed : inkSoft));
  }

  Widget _noItems(AppState app) => ListView(children: [
        EmptyState(
          Icons.inventory_2,
          app.isManager ? 'Add what you sell first. Then you can sell it from here.' : 'No items yet. Ask the owner to add them.',
          action: app.isManager ? (hasStarterList(app.config!) ? 'Choose from a ready list' : 'Add your first item') : null,
          onAction: hasStarterList(app.config!) ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StarterList())) : addItem,
        ),
        Center(child: TextButton.icon(style: TextButton.styleFrom(foregroundColor: inkAccent), onPressed: () => addOther(app), icon: const Icon(Icons.edit_note), label: const Text('Or just type a price'))),
      ]);

  Widget _bottomBar(AppState app) {
    final c = app.cart;
    final f = app.features;
    final total = c.totalCents(app.config!.servicePct);
    final ready = !busy && !c.isEmpty;
    return Material(
      color: cardBg,
      child: SafeArea(
        top: false,
        child: Container(
          decoration: BoxDecoration(border: Border(top: BorderSide(color: hairline))),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              if (!c.isEmpty) ...[
                if (f.kitchenTickets) IconButton.outlined(tooltip: tr('Send to kitchen'), onPressed: () => sendToKitchen(app), icon: const Icon(Icons.soup_kitchen)),
                if (f.discounts && view == _View.items) TextButton(onPressed: () => billDiscount(app), child: Text(c.billDiscountCents > 0 ? '-${amount(c.billDiscountCents)}' : 'Discount', style: TextStyle(color: inkAccent, fontWeight: FontWeight.w700))),
              ],
              if (view == _View.bill || c.isEmpty) Text(c.discountCents > 0 ? 'Total after ${amount(c.discountCents)} off' : 'Total', style: TextStyle(color: inkSoft, fontSize: 15)),
              const SizedBox(width: 8),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(app.money(total), style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: ink)),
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
                  label: const FittedBox(fit: BoxFit.scaleDown, child: Text('Paid cash', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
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

          if (name == null) return IconButton(tooltip: tr('Add customer'), onPressed: choose, icon: const Icon(Icons.person_add));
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
    setState(() => view = _View.items);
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

  Future<void> saveTable(AppState app) async {
    await app.repo.saveOpenOrder(app.cart);
    app.setCart(Cart());
    app.changed();
    if (mounted) toast(context, 'Order saved');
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
    await _done(app, sale);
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
    billDetailsFrom(app.config!.line, p.details).forEach((k, v) => cart.details.putIfAbsent(k, () => v));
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
          Expanded(child: Text('Discount', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: ink))),
          Text(cents == 0 ? '${context.watch<AppState>().config!.currency} or %' : '-${amount(cents)}${pct > 0 ? '  (${numText(pct)}%)' : ''}',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: cents == 0 ? inkAccent : inkRed)),
          const SizedBox(width: 4),
          Icon(Icons.chevron_right, size: 20, color: inkSoft),
        ]),
      );
}

/// Minus, how many, plus. Only a wide plus while there are none on the bill.
class _PlusMinus extends StatelessWidget {
  final String? count;
  final VoidCallback onPlus, onMinus;
  const _PlusMinus({required this.count, required this.onPlus, required this.onMinus});
  @override
  Widget build(BuildContext context) {
    Widget button(IconData icon, String name, VoidCallback onTap, {bool strong = false}) => Semantics(
          button: true,
          label: tr(name),
          child: Material(
            color: strong ? brandSecondary : cardBg,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9), side: BorderSide(color: strong ? brandSecondary : edge)),
            child: InkWell(borderRadius: BorderRadius.circular(9), onTap: onTap, child: SizedBox(height: 34, width: 38, child: Icon(icon, size: 20, color: strong ? brandPrimary : inkNavy))),
          ),
        );
    if (count == null) return Row(children: [Expanded(child: button(Icons.add, 'Add one', onPlus))]);
    return Row(children: [
      button(Icons.remove, 'Take one off', onMinus),
      Expanded(child: FittedBox(fit: BoxFit.scaleDown, child: Text(' $count ', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: ink)))),
      button(Icons.add, 'Add one', onPlus, strong: true),
    ]);
  }
}

/// Asks for the price of something that is not saved as an item, with the phone's own keyboard.
class _OtherItem extends StatefulWidget {
  const _OtherItem();
  @override
  State<_OtherItem> createState() => _OtherItemState();
}

class _OtherItemState extends State<_OtherItem> {
  final name = TextEditingController(), price = TextEditingController(), qty = TextEditingController(text: '1');

  @override
  void dispose() {
    name.dispose();
    price.dispose();
    qty.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cents = toCents(price.text), n = double.tryParse(qty.text.trim()) ?? 0;
    final ok = cents > 0 && n > 0;
    void done() => Navigator.pop(context, (name: name.text.trim(), cents: cents, qty: round3(n)));
    const number = TextInputType.numberWithOptions(decimal: true);
    return AlertDialog(
      title: const Text('Something not in the list'),
      scrollable: true,
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        const SizedBox(height: 6),
        TextField(controller: name, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(labelText: tr('What is it? (optional)'))),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            flex: 3,
            child: TextField(
              controller: price,
              autofocus: true,
              keyboardType: number,
              inputFormatters: moneyInput,
              decoration: InputDecoration(labelText: tr('Price'), prefixText: '${context.read<AppState>().config!.currency} '),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => ok ? done() : null,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(flex: 2, child: TextField(controller: qty, keyboardType: number, decoration: InputDecoration(labelText: tr('How many')), onChanged: (_) => setState(() {}), onSubmitted: (_) => ok ? done() : null)),
        ]),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: ok ? done : null, child: const Text('Add')),
      ],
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
            label: Text(l.soldByWeight && {'kg', 'g'}.contains(l.unit) ? 'Change weight' : 'Set quantity'),
            onPressed: () async {
              final v = await askText(c, l.soldByWeight ? ({'kg', 'g'}.contains(l.unit) ? 'Weight (${l.unit})' : 'How much (${l.unit})') : 'How many', initial: qtyText(l.qty, 'each'), number: true);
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
            style: OutlinedButton.styleFrom(foregroundColor: inkRed),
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
      final unit = p.unit == 'g' ? 'kg' : p.unit, loose = unit == 'kg';
      final qty = byAmount ? (p.priceCents == 0 ? 0.0 : toCents(ctl.text) / p.priceCents) : v / perKg;
      final ok = qty > 0;
      return AlertDialog(
        title: Text(p.name),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('${app.money(p.priceCents)} per ${p.unit == 'g' ? 'kg' : p.unit}'),
          const SizedBox(height: 8),
          SegmentedButton<bool>(
            segments: [ButtonSegment(value: false, label: Text(loose ? 'Weight' : 'How much')), const ButtonSegment(value: true, label: Text('Amount'))],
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
            decoration: InputDecoration(labelText: tr(byAmount ? 'Amount (${app.config!.currency})' : '${loose ? 'Weight' : 'How much'} (${p.unit == 'g' ? 'grams' : p.unit})')),
            onChanged: (_) => set(() {}),
          ),
          if (!byAmount)
            Wrap(spacing: 6, children: [
              for (final w in [0.25, 0.5, 1.0, 2.0, 5.0]) ActionChip(label: Text('$w $unit'), onPressed: () => set(() => ctl.text = '${w * perKg}')),
            ]),
          const SizedBox(height: 8),
          Text(ok ? '${qtyText(qty, unit)} = ${app.money((p.priceCents * qty).round())}' : ' ', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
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
              child: TextField(decoration: InputDecoration(prefixIcon: Icon(Icons.search), hintText: tr('Name or phone')), onChanged: (v) => set(() => q = v)),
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
        color: busy ? tintAmber : brandSecondary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const Spacer(),
              Text(busy ? app.money(total) : 'Free', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: busy ? inkAmber : inkAccent)),
            ]),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Tables and orders')),
      body: GridView(
        padding: const EdgeInsets.all(12),
        // Grows with the phone's letter size, so large letters are not cut.
        gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 140, mainAxisExtent: 34 + MediaQuery.textScalerOf(context).scale(50), crossAxisSpacing: 10, mainAxisSpacing: 10),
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
