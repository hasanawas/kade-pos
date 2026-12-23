import 'ui.dart';
import 'package:provider/provider.dart';

import '../data/industries.dart';
import '../data/models.dart';
import '../data/repo.dart';
import '../state/app_state.dart';
import 'accounts_screen.dart';
import 'bills_screen.dart';
import 'businesses_screen.dart';
import 'common.dart';
import 'customers_screen.dart';
import 'dashboard.dart';
import 'expenses_screen.dart';
import 'monthly_costs.dart';
import 'invoice_settings.dart';
import 'invoices_screen.dart';
import 'language.dart';
import 'portal_switch.dart';
import 'products_screen.dart';
import 'sell_screen.dart';
import 'send.dart';
import 'settings_screen.dart';
import 'setup_screen.dart';
import 'starter_list.dart';
import 'stats_screen.dart';
import 'stock_screen.dart';

typedef _Home = ({
  Accounts today,
  Accounts month,
  ({int products, int sales, int docs, int lowStock, int expenses}) counts,
  ({int total, int cash, int other, int unpaid}) split,
  List<(DateTime, int)> week,
  List<Invoice> orders,
  List<RecentBill> bills,
  List<StockAlert> left,
  List<Product> fresh,
  int billsToday,
  int owing,
  bool typedToday,
  bool typedMonth,
});

/// The first page: sales on top, the four things done most, the main numbers, one small chart and the latest bills.
/// Shops, suppliers and home businesses each get their own.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  Future<_Home> _load(AppState app) async {
    final repo = app.repo;
    final today = Period.today.range, month = Period.thisMonth.range;
    final shop = app.portal == Portal.shop;
    final span = shop ? today : month;
    final credit = await repo.customerBalances();
    final unpaid = await repo.invoices(kind: InvoiceKind.invoice);
    final services = app.config!.type == BusinessType.services;
    return (
      today: await repo.accounts(today.$1, today.$2),
      month: await repo.accounts(month.$1, month.$2),
      counts: await repo.dashboardCounts(),
      split: await repo.salesSplit(span.$1, span.$2),
      week: await repo.dailySales(7),
      orders: app.features.orders ? (await repo.ordersToDeliver()..sort((a, b) => (a.dueDate ?? a.issueDate).compareTo(b.dueDate ?? b.issueDate))) : const <Invoice>[],
      bills: shop ? await repo.recentBills() : const <RecentBill>[],
      left: shop && app.features.stock ? await repo.itemsLeft(app.config) : const <StockAlert>[],
      fresh: app.config!.line.freshDays > 0 && app.features.stock ? await repo.goingOutOfDate(app.config!.line.freshDays) : const <Product>[],
      billsToday: shop ? await repo.countBills(today.$1, today.$2) : 0,
      owing: {
        for (final e in credit.entries) if (e.value > 0) e.key,
        for (final i in unpaid) if (!i.cancelled && i.balanceCents > 0) i.customerId ?? i.customerName,
      }.length,
      typedToday: await repo.hasUnknownCosts(today.$1, today.$2, services: services),
      typedMonth: await repo.hasUnknownCosts(month.$1, month.$2, services: services),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final cfg = app.config!;
    final f = app.features;
    final portal = app.portal;
    void open(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));

    void newOrder() => open(const InvoiceEditor(kind: InvoiceKind.salesOrder));
    void orders() => open(const InvoicesScreen(initialKind: InvoiceKind.salesOrder, kindLocked: true));
    void sell() => open(const SellScreen());
    final menu = cfg.type == BusinessType.restaurant;
    // A tailor or a garage: a shop that also takes work to be ready on a day.
    final shopOrders = f.orders && f.role == BusinessRole.shop;
    // Most used first. The first four that are switched on show here, and everything is in More.
    final quick = <Shortcut>[
      if (portal != Portal.shop && f.orders) Shortcut(portal == Portal.home ? Icons.edit_note : Icons.add_shopping_cart, 'New order', newOrder),
      if (portal == Portal.home && f.orders) Shortcut(Icons.event_note, 'Orders', orders),
      if (portal == Portal.supplier && f.orders) Shortcut(Icons.local_shipping, 'Deliver', orders),
      if (portal == Portal.supplier) Shortcut(Icons.payments, 'Collect', () => open(const InvoicesScreen(initialKind: InvoiceKind.invoice, initialStatus: 'owing'))),
      if (portal == Portal.shop && f.retail) Shortcut(Icons.point_of_sale, 'New bill', sell),
      if (portal != Portal.supplier && app.isManager) Shortcut(portal == Portal.home ? Icons.cake : Icons.inventory_2, cfg.itemsWord, () => open(const ProductsScreen())),
      if (portal == Portal.shop && shopOrders) Shortcut(Icons.event_note, 'Orders', orders),
      Shortcut(Icons.send, 'Send bill', () => chooseBillToSend(context, app)),
      if (portal == Portal.shop && f.credit) Shortcut(Icons.menu_book, 'Credit book', () => open(const CustomersScreen(owing: true))),
      if (portal == Portal.shop && f.retail) Shortcut(Icons.receipt_long, 'Old bills', () => open(const BillsScreen())),
      if (portal != Portal.shop) Shortcut(Icons.people, 'Customers', () => open(const CustomersScreen())),
      if (app.isManager && f.expenses) Shortcut(Icons.account_balance_wallet, 'Expense', () => addExpense(context, app)),
    ];

    return Scaffold(
      body: FutureBuilder<_Home>(
        key: ValueKey(app.rev),
        future: _load(app),
        builder: (context, snap) {
          // Keep the last numbers on screen while new ones load, so Home never blinks empty.
          final d = _keepLast('${app.business?.id}-${portal.name}', snap.data);
          final fresh = d != null && d.counts.sales + d.counts.docs == 0;
          return ListView(padding: EdgeInsets.zero, children: [
            _header(context, app, d),
            const SizedBox(height: 12),
            ShortcutGrid(quick.take(4).toList(), strongFirst: true, iconSize: 54),
            if (d != null && !fresh && app.isManager) _MoneyCard(d, open: open),
            // A new business sees the steps to start, not a page of zeros. Later only the next step shows.
            if (d != null && app.isOwner && !cfg.hideGuide) _Guide(counts: d.counts, full: fresh, onSell: portal == Portal.shop && f.retail ? sell : (f.orders ? newOrder : () => open(const InvoiceEditor(kind: InvoiceKind.invoice)))),
            if (d != null && !fresh) ...[
              if (portal == Portal.shop && (f.stock || menu)) _LeftCard(d.left, open: open),
              if (d.fresh.isNotEmpty) ...[
                SectionHead('Sell these first', link: app.isManager ? 'See all' : null, onTap: () => open(const ProductsScreen())),
                FlatCard(
                  child: Column(children: [
                    for (final p in d.fresh.take(3))
                      LineRow(first: p == d.fresh.first, title: p.name, sub: freshText(p)!, value: '', status: p.daysFresh! < 0 ? 'Out of date' : (p.daysFresh == 0 ? 'Today' : (p.daysFresh == 1 ? '1 day' : '${p.daysFresh} days')), statusColor: p.daysFresh! < 1 ? inkRed : inkAmber, onTap: app.isManager ? () => open(ProductForm(product: p)) : null),
                  ]),
                ),
              ],
              if (portal == Portal.shop && d.bills.isNotEmpty) ...[
                SectionHead('Latest bills', link: 'See all', onTap: () => open(const BillsHub())),
                FlatCard(
                  child: Column(children: [
                    for (final b in d.bills.take(3))
                      LineRow(
                        first: b == d.bills.first,
                        title: b.party,
                        sub: '${b.till ? 'Bill ' : ''}${b.number} · ${friendlyDay(b.at) == 'Today' ? uiDate('h:mm a').format(b.at) : friendlyDay(b.at)}',
                        value: app.money(b.totalCents),
                        status: b.status,
                        statusColor: billStatusColor(b.status),
                        onTap: () => open(b.till ? BillDetailScreen(saleId: b.id) : InvoiceDetail(id: b.id)),
                      ),
                  ]),
                ),
              ],
              if (app.isManager) StatGrid(_boxes(app, d, open, orders)),
              if (app.isManager) ...[
                SectionHead('Sales this week', link: 'See stats', onTap: () => open(const StatsScreen())),
                FlatCard(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                  onTap: () => open(const StatsScreen()),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Padding(
                      padding: const EdgeInsets.only(left: 4, bottom: 10),
                      child: Text(app.money(d.week.fold(0, (s, x) => s + x.$2)), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: brandText)),
                    ),
                    ColumnBars([for (final x in d.week) (uiDate('EEE').format(x.$1), x.$2)], strong: (i) => i == d.week.length - 1),
                  ]),
                ),
              ],
              if ((portal != Portal.shop || shopOrders) && d.orders.isNotEmpty) ...[
                SectionHead(portal != Portal.supplier ? 'Coming orders' : 'Orders to deliver', link: 'See all', onTap: orders),
                FlatCard(
                  child: Column(children: [
                    for (final o in d.orders.take(5))
                      LineRow(
                        first: o == d.orders.first,
                        title: o.customerName,
                        sub: '${o.number} · ${o.dueDate == null ? 'no date' : friendlyDay(o.dueDate!)}',
                        value: app.money(o.totalCents),
                        status: portal != Portal.supplier || o.paidCents > 0 ? o.payStatus : (o.late ? 'Late' : 'To deliver'),
                        statusColor: o.late ? inkRed : (portal != Portal.supplier || o.paidCents > 0 ? billStatusColor(o.payStatus) : inkAmber),
                        onTap: () => open(InvoiceDetail(id: o.id)),
                      ),
                  ]),
                ),
              ],
            ],
            const SizedBox(height: 24),
          ]);
        },
      ),
    );
  }

  Widget _header(BuildContext context, AppState app, _Home? d) {
    final cfg = app.config!;
    final portal = app.portal;
    final s = d?.split;
    Widget part(String label, int cents) => Text.rich(TextSpan(text: '$label ', style: TextStyle(color: Colors.white.withValues(alpha: 0.8)), children: [
          TextSpan(text: app.money(cents), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
        ]));
    return Container(
      decoration: const BoxDecoration(gradient: brandGradient, borderRadius: BorderRadius.vertical(bottom: Radius.circular(22))),
      padding: EdgeInsets.fromLTRB(18, MediaQuery.paddingOf(context).top + 14, 8, 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          BrandAvatar(logo: app.logo, config: cfg, size: 42),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(cfg.shopName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w700)),
              Text(uiDate('EEEE, d MMMM').format(DateTime.now()), style: TextStyle(color: Colors.white.withValues(alpha: 0.78), fontSize: 13.5)),
            ]),
          ),
          IconButton(tooltip: tr('Language'), color: Colors.white, onPressed: () => chooseLanguage(context), icon: const Icon(Icons.translate)),
          IconButton(
            tooltip: tr('Switch business'),
            color: Colors.white,
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BusinessesScreen(manage: app.isOwner))),
            icon: const Icon(Icons.swap_horiz),
          ),
        ]),
        if (cfg.role == BusinessRole.both) const Padding(padding: EdgeInsets.only(top: 12), child: PortalSwitch(onDark: true)),
        const SizedBox(height: 14),
        Text(portal == Portal.shop ? 'Sales today${d == null ? '' : ' · ${d.billsToday} ${d.billsToday == 1 ? 'bill' : 'bills'}'}' : 'Sales this month', style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 14)),
        FittedBox(fit: BoxFit.scaleDown, child: Text(s == null ? '…' : app.money(s.total), style: const TextStyle(color: Colors.white, fontSize: 31, fontWeight: FontWeight.w700, height: 1.25))),
        const SizedBox(height: 4),
        if (s != null)
          Wrap(spacing: 20, runSpacing: 4, children: [
            if (portal == Portal.shop) ...[
              part('Cash', s.cash),
              if (s.other > 0) part('Card and bank', s.other),
              part('On credit', s.unpaid),
            ] else ...[
              part('Paid', s.cash + s.other),
              part('Not paid yet', s.unpaid),
            ],
          ]),
      ]),
    );
  }

  /// What suppliers and home businesses need next to the money: the work waiting and the stock.
  List<StatBox> _boxes(AppState app, _Home d, void Function(Widget) open, VoidCallback orders) {
    final f = app.features;
    final portal = app.portal;
    final low = d.counts.lowStock;
    final stock = StatBox(portal == Portal.home ? 'Items you have' : 'Products', Icons.inventory_2, '${d.counts.products} ${d.counts.products == 1 ? 'item' : 'items'}',
        low == 0 ? 'Nothing is low' : '$low running low', noteColor: low == 0 ? null : inkRed, onTap: () => open(f.stock ? const StockScreen() : const ProductsScreen()));
    return switch (portal) {
      Portal.shop => const [],
      Portal.supplier => [
          if (f.orders)
            StatBox('To deliver', Icons.local_shipping, '${d.orders.length} ${d.orders.length == 1 ? 'order' : 'orders'}', app.money(d.orders.fold(0, (s, o) => s + o.totalCents)), onTap: orders),
          stock,
        ],
      Portal.home => [
          StatBox('Next order', Icons.event_note, d.orders.isEmpty ? 'None' : (d.orders.first.dueDate == null ? 'No date' : friendlyDay(d.orders.first.dueDate!)), d.orders.isEmpty ? 'No orders waiting' : 'For ${d.orders.first.customerName}', onTap: orders),
          stock,
        ],
    };
  }
}

/// The money, today or this month: what was sold, what it cost, and what is left. The lines add up to the profit.
/// Under them, the money that came in and what is owed both ways.
class _MoneyCard extends StatefulWidget {
  final _Home d;
  final void Function(Widget) open;
  const _MoneyCard(this.d, {required this.open});
  @override
  State<_MoneyCard> createState() => _MoneyCardState();
}

class _MoneyCardState extends State<_MoneyCard> {
  /// Kept while the app is open. Shops start with today, the others with the month, as at the top of the page.
  static final _month = <String, bool>{};

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final d = widget.d, open = widget.open, f = app.features, portal = app.portal;
    final key = '${app.business?.id}-${portal.name}';
    final month = _month[key] ?? portal != Portal.shop;
    final a = month ? d.month : d.today;
    final profit = a.netProfit;
    final toCollect = a.toCollect + (portal == Portal.home ? d.orders.fold<int>(0, (s, o) => s + o.balanceCents) : 0);

    Widget line(String label, int cents, {bool minus = false, VoidCallback? onTap}) => InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(children: [
              Expanded(child: Text(label, style: const TextStyle(fontSize: 15, color: brandText))),
              const SizedBox(width: 10),
              Text('${minus && cents > 0 ? '− ' : ''}${app.money(cents)}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: brandText)),
            ]),
          ),
        );
    Widget box(String label, int cents, VoidCallback onTap, {Color? color}) => Expanded(
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text(label, maxLines: 3, style: const TextStyle(fontSize: 13, height: 1.2, color: inkSoft)),
                const SizedBox(height: 4),
                FittedBox(fit: BoxFit.scaleDown, child: Text(app.money(cents), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: color ?? brandText))),
              ]),
            ),
          ),
        );
    const rule = VerticalDivider(width: 1, thickness: 1, color: hairline);
    return Column(children: [
      SectionHead('Your money', link: 'See all', onTap: () => open(const AccountsScreen())),
      FlatCard(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [ButtonSegment(value: false, label: Text('Today')), ButtonSegment(value: true, label: Text('This month'))],
                selected: {month},
                onSelectionChanged: (v) => setState(() => _month[key] = v.first),
              ),
            ),
          ),
          line('Sales', a.income + a.vat, onTap: () => open(const StatsScreen())),
          if (a.vat != 0) line('VAT to pay', a.vat, minus: true),
          if (a.cogs != 0) line('Cost of what you sold', a.cogs, minus: true),
          if (f.expenses || a.expenseTotal != 0) line('Expenses', a.expenseTotal, minus: true, onTap: () => open(const ExpensesScreen())),
          Container(
            color: profit < 0 ? const Color(0xFFFDECEA) : mint,
            margin: const EdgeInsets.only(top: 6),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(profit < 0 ? 'Loss' : 'Profit', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: brandText)),
                  if (month ? d.typedMonth : d.typedToday) const Text('Some costs not known', style: TextStyle(fontSize: 13, color: inkAmber)),
                ]),
              ),
              const SizedBox(width: 10),
              ConstrainedBox(constraints: const BoxConstraints(maxWidth: 200), child: FittedBox(fit: BoxFit.scaleDown, child: Text(app.money(profit.abs()), style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: profit < 0 ? inkRed : inkTeal)))),
            ]),
          ),
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              box('Money received', a.inTotal, () => open(const AccountsScreen(initialTab: 1))),
              if (f.credit || f.invoices || toCollect > 0) ...[
                rule,
                box(switch (portal) { Portal.shop => 'Customers owe you', Portal.supplier => 'Shops owe you', Portal.home => 'Still to collect' }, toCollect,
                    () => open(portal == Portal.home ? const InvoicesScreen(initialKind: InvoiceKind.invoice, initialStatus: 'owing') : const CustomersScreen(owing: true)), color: toCollect > 0 ? inkAmber : null),
              ],
              if (f.suppliers || a.toPay > 0) ...[
                rule,
                box('You owe suppliers', a.toPay, () => open(const AccountsScreen(initialTab: 2)), color: a.toPay > 0 ? inkRed : null),
              ],
            ]),
          ),
        ]),
      ),
    ]);
  }
}

/// How many of each thing the shop has: the count, then what is about to finish.
class _LeftCard extends StatelessWidget {
  final List<StockAlert> items;
  final void Function(Widget) open;
  const _LeftCard(this.items, {required this.open});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final out = items.where((a) => a.status == StockStatus.out).length;
    final low = items.where((a) => a.status == StockStatus.low || a.status == StockStatus.soon).length;
    Widget number(int n, String label, Color color) => Expanded(
          child: Column(children: [
            Text('$n', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: color)),
            Text(label, style: const TextStyle(fontSize: 13, color: inkSoft)),
          ]),
        );
    if (items.isEmpty) {
      final hotel = app.config!.type == BusinessType.restaurant;
      return Column(children: [
        const SectionHead('Items you have'),
        FlatCard(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
          child: ListTile(
            leading: const IconBox(Icons.inventory_2),
            title: Text(hotel ? 'Count your drinks and packets' : 'Count your items', style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: const Text('Type how many you have. The app takes them off when you sell.'),
            trailing: const Icon(Icons.chevron_right),
            onTap: !app.isManager
                ? null
                : () async {
                    if (!app.features.stock) await app.saveConfig(app.config!..features.stock = true);
                    open(const ProductsScreen());
                  },
          ),
        ),
      ]);
    }
    return Column(children: [
      SectionHead('Items you have', link: app.isManager ? 'See all' : null, onTap: () => open(const StockScreen())),
      FlatCard(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(children: [
              number(items.length, items.length == 1 ? 'item' : 'items', brandText),
              number(low, 'running low', low > 0 ? inkAmber : brandText),
              number(out, 'finished', out > 0 ? inkRed : brandText),
            ]),
          ),
          for (final a in items.take(3))
            LineRow(
              title: a.product.name,
              sub: switch (a.status) { StockStatus.out => 'Buy more', StockStatus.low => 'Running low', StockStatus.soon => a.label, StockStatus.ok => 'Enough for now' },
              value: a.level <= 0 ? 'None left' : '${leftText(a.level, a.product.unit)} left',
              onTap: app.isManager ? () => changeLeft(context, app, a.product, a.level) : null,
            ),
        ]),
      ),
    ]);
  }
}

final _lastDashboard = <String?, Object?>{};

/// Returns [fresh] once it has loaded (and remembers it), otherwise the last value for this business.
T? _keepLast<T>(String? business, T? fresh) {
  if (fresh != null) {
    _lastDashboard[business] = fresh;
    return fresh;
  }
  final old = _lastDashboard[business];
  return old is T ? old : null;
}

/// The steps that get a new owner from "just installed" to "running the business".
class _Guide extends StatelessWidget {
  final ({int products, int sales, int docs, int lowStock, int expenses}) counts;
  final VoidCallback onSell;

  /// All the steps, or only the next one.
  final bool full;
  const _Guide({required this.counts, required this.onSell, this.full = true});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final cfg = app.config!;
    void open(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    final steps = <(String, String, bool, VoidCallback)>[
      app.portal == Portal.shop
          ? ('Make your first bill', 'Choose items and tap Paid cash', counts.sales + counts.docs > 0, onSell)
          : ('Add your first order', 'Who it is for, what they want and when', counts.sales + counts.docs > 0, onSell),
      ('Add what you sell', 'Names and prices, so a bill takes a few taps', counts.products > 0, () => open(hasStarterList(cfg) ? const StarterList() : const ProductsScreen())),
      if (app.features.expenses) ('Add your monthly costs', [for (final n in cfg.costNames.take(3)) tr(n)].join(', '), counts.expenses > 0, () => open(MonthlyCostsScreen(month: DateTime(DateTime.now().year, DateTime.now().month)))),
      ('Add your logo, phone and address', 'For a detailed bill or receipt', app.logo != null || cfg.phone.isNotEmpty, () => open(const BusinessSettings())),
      if (app.features.invoices)
        ('Add bank details for invoices', 'So customers know where to pay', cfg.bankDetails.trim().isNotEmpty, () => open(const InvoiceSettings())),
      ('Back up to Google Drive or iCloud', 'Keeps your data safe if the phone is lost', cfg.lastBackupAt.isNotEmpty || app.cloudEmail != null, () => open(const BackupSettings())),
    ];
    final done = steps.where((s) => s.$3).length;
    if (done == steps.length) return const SizedBox.shrink();
    if (!full) {
      final next = steps.firstWhere((s) => !s.$3);
      return FlatCard(
        margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        color: mint,
        border: const Color(0xFFCFE6E3),
        padding: const EdgeInsets.fromLTRB(14, 8, 2, 8),
        onTap: next.$4,
        child: Row(children: [
          const Icon(Icons.lightbulb_outline, color: inkTeal),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Next: ${next.$1.toLowerCase().replaceAll('google drive or icloud', 'Google Drive or iCloud')}', style: const TextStyle(fontWeight: FontWeight.w700, color: brandText, fontSize: 14.5)),
              Text(next.$2, style: const TextStyle(color: inkSoft, fontSize: 13)),
            ]),
          ),
          IconButton(tooltip: tr('Hide this guide'), icon: const Icon(Icons.close, size: 18, color: inkSoft), onPressed: () => app.saveConfig(cfg..hideGuide = true)),
        ]),
      );
    }
    return FlatCard(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 4, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(child: Text('Get started', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: brandPrimary))),
            Text('$done of ${steps.length} done', style: const TextStyle(color: Colors.black54, fontSize: 12)),
            IconButton(
              tooltip: tr('Hide this guide'),
              icon: const Icon(Icons.close, size: 18),
              onPressed: () => app.saveConfig(cfg..hideGuide = true),
            ),
          ]),
          Padding(
            padding: const EdgeInsets.only(right: 12, bottom: 4),
            child: LinearProgressIndicator(value: done / steps.length, color: brandSecondary, backgroundColor: brandBackground, minHeight: 6, borderRadius: BorderRadius.circular(3)),
          ),
          for (final s in steps)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(s.$3 ? Icons.check_circle : Icons.radio_button_unchecked, color: s.$3 ? brandSecondary : Colors.grey),
              title: Text(s.$1, style: TextStyle(decoration: s.$3 ? TextDecoration.lineThrough : null, color: s.$3 ? Colors.black45 : brandText)),
              subtitle: s.$3 ? null : Text(s.$2),
              trailing: s.$3 ? null : const Icon(Icons.chevron_right),
              onTap: s.$3 ? null : s.$4,
            ),
        ]),
      ),
    );
  }
}
