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
      if (shop && f.invoices && cfg.docKinds.contains(InvoiceKind.receipt))
        _Action('Cash receipt', Icons.receipt, const Color(0xFF16A34A), () => open(const InvoiceEditor(kind: InvoiceKind.receipt))),
      if (f.invoices && cfg.docKinds.contains(InvoiceKind.quotation))
        _Action('Quotation', Icons.request_quote, const Color(0xFF7C3AED), () => open(const InvoiceEditor(kind: InvoiceKind.quotation))),
      if (app.isManager && f.suppliers) _Action(supplier && f.production ? 'Buy materials' : 'Buy stock', Icons.shopping_cart_checkout, const Color(0xFFEA580C), () => open(const PurchaseEditor())),
      if (shop && app.isManager && f.suppliers) _Action("Supplier's Kadé bill", Icons.file_open, const Color(0xFF0EA5E9), () => importKadeInvoice(context, app)),
      if (app.isManager && f.expenses) _Action('Expense', Icons.account_balance_wallet, const Color(0xFFDC2626), () => addExpense(context, app)),
      if (supplier) _Action('Shops', Icons.storefront, brandPrimary, () => open(const CustomersScreen())),
      if (shop && f.credit) _Action('Customers', Icons.people, brandPrimary, () => open(const CustomersScreen())),
      if (app.isManager) _Action(cfg.type == BusinessType.restaurant && shop ? 'Menu' : 'Items', Icons.inventory_2, brandPrimary, () => open(const ProductsScreen())),
      if (app.isManager && f.stock) _Action('Stock', Icons.warehouse, brandPrimary, () => open(const StockScreen())),
      if (shop && f.retail) _Action('Bills', Icons.receipt_long, brandPrimary, () => open(const BillsScreen())),
      if (supplier && f.production && app.isManager) _Action('Made so far', Icons.history, brandPrimary, () => open(const ProductionScreen())),
      if (app.isManager) _Action('Accounts', Icons.insights, brandPrimary, () => open(const AccountsScreen())),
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
          final d = snap.data;
          return CustomScrollView(slivers: [
            SliverToBoxAdapter(
              child: Container(
                color: brandPrimary,
                padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 14, 8, 20),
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
                  const SizedBox(height: 18),
                  Text("Today's sales", style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 13)),
                  const SizedBox(height: 2),
                  Text(d == null ? '…' : app.money(d.$1.income + d.$1.vat),
                      style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.bold)),
                  if (d != null && app.isManager)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text('Money in today ${app.money(d.$1.inTotal)} · out ${app.money(d.$1.outTotal)}',
                          style: const TextStyle(color: brandSecondary, fontSize: 13, fontWeight: FontWeight.w600)),
                    ),
                ]),
              ),
            ),
            if (d != null && app.isManager && supplier)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(8, 10, 8, 0),
                sliver: SliverGrid.count(
                  crossAxisCount: 2,
                  childAspectRatio: 2.3,
                  children: [
                    _Stat('Orders to deliver', '${d.$4.orders.length} · ${app.money(d.$4.orders.fold(0, (s, o) => s + o.totalCents))}', Icons.assignment, brandAccent,
                        () => open(const InvoicesScreen(initialKind: InvoiceKind.salesOrder))),
                    _Stat('Shops owe you', app.money(d.$2.toCollect), Icons.call_received, const Color(0xFFEA580C), () => open(const InvoicesScreen())),
                    _Stat('Profit this month', app.money(d.$2.netProfit), Icons.trending_up,
                        d.$2.netProfit >= 0 ? const Color(0xFF16A34A) : Colors.red.shade700, () => open(const AccountsScreen())),
                    _Stat('Made this month', '${d.$4.made.length} runs · ${app.money(d.$4.made.fold(0, (s, r) => s + r.materialCostCents + r.extraCostCents))}',
                        Icons.precision_manufacturing, const Color(0xFF9333EA), f.production ? () => open(const ProductionScreen()) : null),
                  ],
                ),
              ),
            if (d != null && app.isManager && !supplier)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(8, 10, 8, 0),
                sliver: SliverGrid.count(
                  crossAxisCount: 2,
                  childAspectRatio: 2.3,
                  children: [
                    _Stat('Profit this month', app.money(d.$2.netProfit), Icons.trending_up,
                        d.$2.netProfit >= 0 ? const Color(0xFF16A34A) : Colors.red.shade700, () => open(const AccountsScreen())),
                    _Stat('Sales this month', app.money(d.$2.income + d.$2.vat), Icons.calendar_month, brandAccent, () => open(const AccountsScreen())),
                    _Stat('Customers owe you', app.money(d.$2.toCollect), Icons.call_received, const Color(0xFFEA580C),
                        f.invoices ? () => open(const InvoicesScreen()) : (f.credit ? () => open(const CustomersScreen()) : null)),
                    _Stat('You owe suppliers', app.money(d.$2.toPay), Icons.call_made, Colors.red.shade700,
                        f.suppliers ? () => open(const PurchasesScreen()) : null),
                  ],
                ),
              ),
            if (d != null && f.stock && d.$3.lowStock > 0 && app.isManager)
              SliverToBoxAdapter(
                child: Card(
                  margin: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                  color: Colors.orange.shade50,
                  child: ListTile(
                    leading: const Icon(Icons.warning_amber, color: Colors.orange),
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
                padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Text('What would you like to do?', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: brandText)),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
              sliver: SliverGrid.count(
                crossAxisCount: 3,
                childAspectRatio: 1.05,
                children: [for (final a in actions) _ActionTile(a)],
              ),
            ),
            if (d != null && app.isManager) ...[
              SliverToBoxAdapter(
                child: ChartCard('Sales, last 14 days', DailyBars(d.$4.days, money: app.money), onMore: () => open(const AccountsScreen())),
              ),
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
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.all(4),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: a.onTap,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            CircleAvatar(radius: 22, backgroundColor: a.color.withValues(alpha: 0.12), child: Icon(a.icon, color: a.color)),
            const SizedBox(height: 8),
            Text(a.label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          ]),
        ),
      );
}

class _Stat extends StatelessWidget {
  final String label, value;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  const _Stat(this.label, this.value, this.icon, this.color, this.onTap);
  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.all(4),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Colors.black54)),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: brandText)),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      );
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
