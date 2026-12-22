import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../state/app_state.dart';
import 'accounts_screen.dart';
import 'bills_screen.dart';
import 'charts.dart';
import 'businesses_screen.dart';
import 'common.dart';
import 'customers_screen.dart';
import 'expenses_screen.dart';
import 'invoice_settings.dart';
import 'invoices_screen.dart';
import 'portal_switch.dart';
import 'production_screen.dart';
import 'products_screen.dart';
import 'purchases_screen.dart';
import 'settings_screen.dart';
import 'send.dart';
import 'setup_screen.dart';
import 'stock_screen.dart';

/// The first tab: today's numbers, big shortcut buttons and a getting-started guide.
class HomeScreen extends StatelessWidget {
  final VoidCallback onSell;
  const HomeScreen({super.key, required this.onSell});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final cfg = app.config!;
    final f = app.features;
    void open(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    final now = DateTime.now();
    final hour = now.hour;
    final greeting = hour < 12 ? 'Good morning' : (hour < 17 ? 'Good afternoon' : 'Good evening');
    final name = cfg.ownerName.trim().isNotEmpty ? cfg.ownerName.trim().split(' ').first : (app.staff?.name ?? '');

    // The supplier portal and the shop portal each get their own shortcuts and dashboard.
    final supplier = app.portal == Portal.supplier;
    final shop = !supplier;
    final actions = <_Action>[
      if (supplier && f.orders && f.invoices) _Action('New order', Icons.assignment, brandSecondary, () => open(const InvoiceEditor(kind: InvoiceKind.salesOrder))),
      if (shop && f.retail) _Action('New sale', Icons.point_of_sale, brandSecondary, onSell),
      if (supplier && f.production && app.isManager) _Action('Production', Icons.precision_manufacturing, const Color(0xFF9333EA), () => open(const ProduceScreen())),
      if (f.invoices && cfg.docKinds.contains(InvoiceKind.invoice))
        _Action('Invoice', Icons.description, brandAccent, () => open(const InvoiceEditor(kind: InvoiceKind.invoice))),
      if (f.invoices) _Action('All bill types', Icons.note_add, const Color(0xFF0D9488), () => startNewDoc(context, app)),
      if (shop && f.invoices && cfg.docKinds.contains(InvoiceKind.receipt))
        _Action('Cash receipt', Icons.receipt, const Color(0xFF16A34A), () => open(const InvoiceEditor(kind: InvoiceKind.receipt))),
      if (f.invoices && cfg.docKinds.contains(InvoiceKind.quotation))
        _Action('Quotation', Icons.request_quote, const Color(0xFF7C3AED), () => open(const InvoiceEditor(kind: InvoiceKind.quotation))),
      if (app.isManager && f.suppliers) _Action(supplier && f.production ? 'Buy materials' : 'Buy stock', Icons.shopping_cart_checkout, const Color(0xFFEA580C), () => open(const PurchaseEditor())),
      if (shop && app.isManager && f.suppliers) _Action("Supplier's Mudalali bill", Icons.file_open, const Color(0xFF0EA5E9), () => importKadeInvoice(context, app)),
      if (app.isManager && f.expenses) _Action('Expense', Icons.account_balance_wallet, const Color(0xFFDC2626), () => addExpense(context, app)),
      if (supplier) _Action('Shops', Icons.storefront, brandPrimary, () => open(const CustomersScreen())),
      if (shop && f.credit) _Action('Customers', Icons.people, brandPrimary, () => open(const CustomersScreen())),
      if (app.isManager) _Action(cfg.type == BusinessType.restaurant && shop ? 'Menu' : 'Items', Icons.inventory_2, brandPrimary, () => open(const ProductsScreen())),
      if (app.isManager && f.stock) _Action('Stock', Icons.warehouse, brandPrimary, () => open(const StockScreen())),
      if (shop && f.retail) _Action('Bills', Icons.receipt_long, brandPrimary, () => open(const BillsScreen())),
      if (supplier && f.production && app.isManager) _Action('Made so far', Icons.history, brandPrimary, () => open(const ProductionScreen())),
      if (app.isManager) _Action('Accounts', Icons.insights, brandPrimary, () => open(const AccountsScreen())),
      if (app.isManager) _Action("Today's summary", Icons.summarize, const Color(0xFF7C3AED), () => shareDaySummary(context, app)),
      if (app.isManager && f.suppliers) _Action('Purchases', Icons.local_shipping, brandPrimary, () => open(const PurchasesScreen())),
    ];

    final today = Period.today.range;
    final month = Period.thisMonth.range;
    return Scaffold(
      body: FutureBuilder(
        key: ValueKey(app.rev),
        future: () async {
          return (
            await app.repo.accounts(today.$1, today.$2),
            await app.repo.accounts(month.$1, month.$2),
            await app.repo.dashboardCounts(),
            (
              days: await app.repo.dailySales(14),
              top: await app.repo.topProducts(month.$1, month.$2),
              debtors: supplier || f.credit ? await app.repo.topDebtors() : const <(String, int)>[],
              ageing: supplier ? await app.repo.receivablesAgeing() : const <String, int>{},
              orders: f.orders ? await app.repo.ordersToDeliver() : const <Invoice>[],
              made: f.production ? await app.repo.productionRuns(from: month.$1, to: month.$2) : const <ProductionRun>[],
            ),
          );
        }(),
        builder: (context, snap) {
          // Keep the last numbers on screen while new ones load, so Home never blinks empty.
          final d = _keepLast(app.business?.id, snap.data);
          return CustomScrollView(slivers: [
            SliverToBoxAdapter(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: brandGradient,
                  borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
                ),
                padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 14, 8, 24),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    BrandAvatar(logo: app.logo, type: cfg.type, size: 48),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(cfg.shopName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                        Text('${name.isEmpty ? greeting : '$greeting, $name'} · ${DateFormat('EEE d MMM').format(now)}',
                            style: const TextStyle(color: Colors.white70, fontSize: 13)),
                      ]),
                    ),
                    IconButton(
                      tooltip: 'Switch business',
                      color: Colors.white,
                      onPressed: () => open(BusinessesScreen(manage: app.isOwner)),
                      icon: const Icon(Icons.swap_horiz),
                    ),
                  ]),
                  if (cfg.role == BusinessRole.both) const Padding(padding: EdgeInsets.only(top: 14), child: PortalSwitch(onDark: true)),
                  const SizedBox(height: 20),
                  Text("Today's sales", style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 13.5, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(d == null ? '…' : app.money(d.$1.income + d.$1.vat),
                      style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w800)),
                  if (d != null && app.isManager)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Wrap(spacing: 8, runSpacing: 6, children: [
                        _Pill(Icons.south_west, 'In ${app.money(d.$1.inTotal)}', brandSecondary),
                        _Pill(Icons.north_east, 'Out ${app.money(d.$1.outTotal)}', const Color(0xFFFCA5A5)),
                      ]),
                    ),
                ]),
              ),
            ),
            if (d != null && app.isManager && supplier)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(10, 14, 10, 0),
                sliver: SliverGrid.count(
                  crossAxisCount: 2,
                  childAspectRatio: 1.75,
                  children: [
                    _Stat(dark: true, 'Orders to deliver', '${d.$4.orders.length} · ${app.money(d.$4.orders.fold(0, (s, o) => s + o.totalCents))}', Icons.assignment, brandAccent,
                        () => open(const InvoicesScreen(initialKind: InvoiceKind.salesOrder))),
                    _Stat(dark: false, 'Shops owe you', app.money(d.$2.toCollect), Icons.call_received, const Color(0xFFEA580C), () => open(const InvoicesScreen())),
                    _Stat(dark: false, 'Profit this month', app.money(d.$2.netProfit), Icons.trending_up,
                        d.$2.netProfit >= 0 ? const Color(0xFF16A34A) : Colors.red.shade700, () => open(const AccountsScreen())),
                    _Stat(dark: true, 'Made this month', '${d.$4.made.length} runs · ${app.money(d.$4.made.fold(0, (s, r) => s + r.materialCostCents + r.extraCostCents))}',
                        Icons.precision_manufacturing, const Color(0xFF9333EA), f.production ? () => open(const ProductionScreen()) : null),
                  ],
                ),
              ),
            if (d != null && app.isManager && !supplier)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(10, 14, 10, 0),
                sliver: SliverGrid.count(
                  crossAxisCount: 2,
                  childAspectRatio: 1.75,
                  children: [
                    _Stat(dark: true, 'Profit this month', app.money(d.$2.netProfit), Icons.trending_up,
                        d.$2.netProfit >= 0 ? const Color(0xFF16A34A) : Colors.red.shade700, () => open(const AccountsScreen())),
                    _Stat(dark: false, 'Sales this month', app.money(d.$2.income + d.$2.vat), Icons.calendar_month, brandAccent, () => open(const AccountsScreen())),
                    _Stat(dark: false, 'Customers owe you', app.money(d.$2.toCollect), Icons.call_received, const Color(0xFFEA580C),
                        f.invoices ? () => open(const InvoicesScreen()) : (f.credit ? () => open(const CustomersScreen()) : null)),
                    _Stat(dark: true, 'You owe suppliers', app.money(d.$2.toPay), Icons.call_made, Colors.red.shade700,
                        f.suppliers ? () => open(const PurchasesScreen()) : null),
                  ],
                ),
              ),
            if (d != null && app.isManager)
              SliverToBoxAdapter(
                child: Panel(
                  gradient: navyCardGradient,
                  margin: const EdgeInsets.fromLTRB(14, 10, 14, 4),
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
                  onTap: () => open(const AccountsScreen()),
                  child: SalesArea(d.$4.days, money: app.money),
                ),
              ),
            if (d != null && f.stock && d.$3.lowStock > 0 && app.isManager)
              SliverToBoxAdapter(
                child: Card(
                  margin: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                  color: const Color(0xFFFFF7E8),
                  elevation: 0,
                  child: ListTile(
                    leading: const CircleAvatar(backgroundColor: Color(0xFFFFE3B0), child: Icon(Icons.inventory_2, color: Color(0xFFB45309))),
                    title: Text('${d.$3.lowStock} ${d.$3.lowStock == 1 ? 'item is' : 'items are'} running low'),
                    subtitle: const Text('Tap to see what to buy'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => open(const StockScreen()),
                  ),
                ),
              ),
            if (d != null && app.isOwner && !cfg.hideGuide) SliverToBoxAdapter(child: _Guide(counts: d.$3, onSell: onSell)),
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(18, 18, 16, 6),
                child: Text('What would you like to do?', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: brandText)),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
              sliver: SliverGrid.count(
                crossAxisCount: 3,
                childAspectRatio: 1.0,
                children: [for (final a in actions) _ActionTile(a)],
              ),
            ),
            if (d != null && app.isManager) ...[
              if (supplier)
                SliverToBoxAdapter(
                  child: ChartCard(
                    'Money owed by shops, by age',
                    LabelBars(d.$4.ageing.entries.map((e) => (e.key, e.value)).toList(), money: app.money,
                        colors: const [Color(0xFF16A34A), Color(0xFFF59E0B), Color(0xFFEA580C), Color(0xFFDC2626)], empty: 'Nobody owes you money'),
                    onMore: () => open(const InvoicesScreen()),
                  ),
                ),
              if (d.$4.debtors.isNotEmpty)
                SliverToBoxAdapter(
                  child: ChartCard(supplier ? 'Shops that owe the most' : 'Customers who owe the most', LabelBars(d.$4.debtors, money: app.money,
                      colors: const [Color(0xFFEA580C)]), onMore: () => open(const CustomersScreen())),
                ),
              SliverToBoxAdapter(
                child: ChartCard('Best sellers this month', LabelBars(d.$4.top, money: app.money, empty: 'No sales this month yet')),
              ),
            ],
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ]);
        },
      ),
    );
  }
}

class _Action {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  _Action(this.label, this.icon, this.color, this.onTap);
}

class _ActionTile extends StatelessWidget {
  final _Action a;
  const _ActionTile(this.a);
  @override
  Widget build(BuildContext context) => Panel(
        margin: const EdgeInsets.all(5),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        radius: 18,
        onTap: a.onTap,
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [a.color.withValues(alpha: 0.2), a.color.withValues(alpha: 0.08)]),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(a.icon, color: a.color, size: 24),
          ),
          const SizedBox(height: 8),
          Text(a.label, textAlign: TextAlign.center, maxLines: 2, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: brandText)),
        ]),
      );
}

/// A small rounded label on the dark header.
class _Pill extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  const _Pill(this.icon, this.text, this.color);
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(text, style: TextStyle(color: color, fontSize: 12.5, fontWeight: FontWeight.w700)),
        ]),
      );
}

/// A number tile in navy or teal, as on the dashboard: label on top, big value below.
class _Stat extends StatelessWidget {
  final String label, value;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  final bool dark;
  const _Stat(this.label, this.value, this.icon, this.color, this.onTap, {this.dark = true});
  @override
  Widget build(BuildContext context) => Panel(
        gradient: dark ? navyCardGradient : tealCardGradient,
        margin: const EdgeInsets.all(5),
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        radius: 18,
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Row(children: [
            Expanded(
              child: Text(label, maxLines: 2, style: TextStyle(fontSize: 12.5, letterSpacing: 0.2, fontWeight: FontWeight.w700, color: Colors.white.withValues(alpha: 0.75))),
            ),
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, size: 16, color: color == Colors.red.shade700 ? const Color(0xFFFCA5A5) : Colors.white),
            ),
          ]),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white)),
          ),
        ]),
      );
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

/// Five steps that get a new owner from "just installed" to "running the business".
class _Guide extends StatelessWidget {
  final ({int products, int sales, int docs, int lowStock}) counts;
  final VoidCallback onSell;
  const _Guide({required this.counts, required this.onSell});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final cfg = app.config!;
    void open(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    final steps = <(String, String, bool, VoidCallback)>[
      ('Add your logo', 'It appears on every invoice and receipt', app.logo != null, () => open(const BusinessSettings())),
      ('Add what you sell', 'Products or services with their prices', counts.products > 0, () => open(const ProductsScreen())),
      ('Make your first sale or invoice', 'Tap New sale, or create an invoice', counts.sales + counts.docs > 0, onSell),
      if (app.features.invoices)
        ('Add bank details for invoices', 'So customers know where to pay', cfg.bankDetails.trim().isNotEmpty, () => open(const InvoiceSettings())),
      ('Back up to Google Drive or iCloud', 'Keeps your data safe if the phone is lost', cfg.lastBackupAt.isNotEmpty || app.cloudEmail != null, () => open(const BackupSettings())),
    ];
    final done = steps.where((s) => s.$3).length;
    if (done == steps.length) return const SizedBox.shrink();
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 4, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(child: Text('Get started', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: brandPrimary))),
            Text('$done of ${steps.length} done', style: const TextStyle(color: Colors.black54, fontSize: 12)),
            IconButton(
              tooltip: 'Hide this guide',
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
