import 'look.dart';
import 'ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../state/app_state.dart';
import 'portal_switch.dart';
import 'bills_screen.dart';
import 'common.dart';
import 'scan_actions.dart';
import 'businesses_screen.dart';
import 'expenses_screen.dart';
import 'invoices_screen.dart';
import 'suppliers_screen.dart';
import 'customers_screen.dart';
import 'design_screen.dart';
import 'dashboard.dart';
import 'invoice_settings.dart';
import 'send.dart';
import 'stats_screen.dart';
import 'products_screen.dart';
import 'accounts_screen.dart';
import 'home_screen.dart';
import 'production_screen.dart';
import 'purchases_screen.dart';
import 'sell_screen.dart';
import 'settings_screen.dart';
import 'shift_screen.dart';
import 'stock_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int tab = 0;
  Portal? _portal;
  String _label = 'Home';
  final _opened = <String>{};

  /// The big button sits in the middle, after the first two tabs. It opens a page and is never the current tab.
  static const _middle = 2;
  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    // Save to Google as the app goes to the background, so nothing waits on the timer.
    _life = AppLifecycleListener(onHide: () => context.read<AppState>().syncNow());
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  void openSell() => Navigator.push(context, MaterialPageRoute(builder: (_) => const SellScreen()));

  /// What the big button does for this business.
  (IconData, String, VoidCallback) action(AppState app) {
    final f = app.features;
    if (f.barcode) return (Icons.qr_code_scanner, 'Scan', () => scanAnything(context, app, openSell: openSell));
    if (app.portal == Portal.shop && f.retail) return (Icons.add, 'New bill', openSell);
    final kind = f.orders ? InvoiceKind.salesOrder : InvoiceKind.invoice;
    return (Icons.add, f.orders ? 'New order' : 'New invoice', () => Navigator.push(context, MaterialPageRoute(builder: (_) => InvoiceEditor(kind: kind))));
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final f = app.features;
    final portal = app.portal;
    // Home, the lists used every day, and More. New bill and New order open from Home.
    // The big button in the middle scans, or starts a new bill or order where nothing has a barcode.
    final pages = <(String, IconData, Widget)>[
      ('Home', Icons.home, const HomeScreen()),
      if (portal != Portal.shop && f.orders)
        ('Orders', portal == Portal.home ? Icons.event_note : Icons.receipt_long, const InvoicesScreen(key: ValueKey('orders'), initialKind: InvoiceKind.salesOrder, kindLocked: true))
      else
        ('Bills', Icons.receipt_long, const BillsHub(key: ValueKey('bills'))),
      if (portal != Portal.shop)
        (portal == Portal.home ? 'Customers' : 'Shops', portal == Portal.home ? Icons.people : Icons.storefront, const CustomersScreen())
      else if (f.credit)
        ('Credit', Icons.menu_book, const CustomersScreen(owing: true)),
      ('More', Icons.menu, const MoreScreen()),
    ];
    if (portal != _portal) {
      // Switching between the supplier and shop portals keeps you on the same page (More stays More);
      // a page the other portal doesn't have (Credit, Orders) opens its Home.
      final keep = _portal == null ? -1 : pages.indexWhere((p) => p.$1 == _label);
      _portal = portal;
      tab = keep < 0 ? 0 : keep;
      _opened.clear();
    }
    if (tab >= pages.length) tab = 0;
    final (icon, name, go) = action(app);
    _label = pages[tab].$1;
    _opened.add(pages[tab].$1);
    return Scaffold(
      // A tab is built the first time it is opened, not at start-up, so the app opens faster.
      body: IndexedStack(key: ValueKey(portal), index: tab, children: [
        for (var i = 0; i < pages.length; i++) (i == tab || _opened.contains(pages[i].$1)) ? pages[i].$3 : const SizedBox.shrink(),
      ]),
      bottomNavigationBar: NavigationBar(
        height: 84,
        selectedIndex: tab >= _middle ? tab + 1 : tab,
        onDestinationSelected: (i) {
          if (i == _middle) {
            go();
          } else {
            setState(() => tab = i > _middle ? i - 1 : i);
          }
        },
        destinations: [
          for (var i = 0; i < pages.length; i++) ...[
            if (i == _middle) NavigationDestination(icon: _BigIcon(icon), label: tr(name)),
            NavigationDestination(icon: Icon(pages[i].$2), label: tr(pages[i].$1)),
          ],
        ],
      ),
    );
  }
}

/// The big teal button in the middle of the bottom bar.
class _BigIcon extends StatelessWidget {
  final IconData icon;
  const _BigIcon(this.icon);
  @override
  Widget build(BuildContext context) => Container(
        width: 52,
        height: 42,
        decoration: BoxDecoration(color: brandSecondary, borderRadius: BorderRadius.circular(17), boxShadow: softShadow),
        child: Icon(icon, color: brandPrimary, size: 28),
      );
}

/// Everything the app can do, in four groups, with a search.
class MoreScreen extends StatefulWidget {
  const MoreScreen({super.key});
  @override
  State<MoreScreen> createState() => _MoreScreenState();
}

class _MoreScreenState extends State<MoreScreen> {
  String q = '';

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final f = app.features;
    final cfg = app.config!;
    final shop = app.portal == Portal.shop;
    final manager = app.isManager;
    void open(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    Shortcut go(IconData icon, String label, Widget page, [String hint = '']) => Shortcut(icon, label, () => open(page), hint: hint);
    Shortcut docs(InvoiceKind k, String label, [String hint = '']) => Shortcut(docIcon(k), label, () => open(InvoicesScreen(initialKind: k)), hint: hint);

    final groups = <(String, List<Shortcut>)>[
      ('Sell', [
        if (f.retail && (shop || app.portal == Portal.home)) go(Icons.point_of_sale, 'New bill', const SellScreen(), 'sell sale till'),
        if (f.invoices) docs(InvoiceKind.invoice, 'Invoices', 'bill unpaid'),
        if (f.orders) go(Icons.assignment, 'Orders', const InvoicesScreen(initialKind: InvoiceKind.salesOrder, kindLocked: true), 'deliver'),
        if (f.invoices && cfg.docKinds.contains(InvoiceKind.quotation)) docs(InvoiceKind.quotation, 'Quotations', 'price offer estimate'),
        if (f.invoices && cfg.docKinds.contains(InvoiceKind.receipt)) docs(InvoiceKind.receipt, 'Receipts', 'cash paid'),
        if (f.invoices) Shortcut(Icons.note_add, 'All bill types', () => startNewDoc(context, app), hint: 'proforma delivery note credit note purchase order'),
        if (f.retail && shop) go(Icons.undo, 'Old bills, returns', const BillsScreen(), 'refund void cancel find'),
        go(Icons.people, shop ? 'Customers' : 'Customers, shops', const CustomersScreen(), 'credit book owe phone'),
        if (f.shifts && shop) go(Icons.schedule, 'Cash drawer', const ShiftScreen(), 'shift float count close day'),
      ]),
      if (manager) ('Your items', [
        go(Icons.inventory_2, cfg.itemsWord, const ProductsScreen(), 'products prices barcode photo'),
        if (f.stock) go(Icons.warehouse, 'Items left', const StockScreen(), 'stock levels low count waste how much left'),
        if (f.suppliers) go(Icons.shopping_cart_checkout, 'Add goods you bought', const PurchaseEditor(), 'buy stock purchase materials'),
        if (f.suppliers) go(Icons.receipt, 'Goods you bought', const PurchasesScreen(), 'purchases supplier bills owe'),
        if (f.suppliers) go(Icons.local_shipping, 'Suppliers', const SuppliersScreen(), 'who you buy from'),
        if (f.suppliers && shop) Shortcut(Icons.file_open, "Supplier's bill file", () => importKadeInvoice(context, app), hint: 'mudalali import'),
        if (f.production && !shop) go(Icons.precision_manufacturing, 'Make products', const ProductionScreen(), 'production recipes materials cost'),
      ]),
      if (manager) ('Money', [
        go(Icons.bar_chart, 'Business stats', const StatsScreen(), 'graphs charts best sellers busy'),
        go(Icons.insights, 'Money report', const AccountsScreen(), 'accounts profit loss money in out sales report staff'),
        if (f.expenses) go(Icons.account_balance_wallet, 'Expenses', const ExpensesScreen(), 'rent electricity wages monthly costs'),
        go(Icons.fact_check, 'Cheques', const AccountsScreen(initialTab: 3), 'bank cleared bounced'),
        go(Icons.call_made, 'Owed', const AccountsScreen(initialTab: 2), 'you owe suppliers owe you collect'),
        Shortcut(Icons.summarize, "Today's summary", () => shareDaySummary(context, app), hint: 'send whatsapp report'),
      ]),
      ('Business', [
        if (app.isOwner) ...[
          go(Icons.store, 'Your details', const BusinessSettings(), 'logo address phone name currency'),
          go(Icons.palette, 'Bill design', DesignScreen(invoices: !f.retail), 'template look style colour receipt picture'),
          go(Icons.description, 'Invoice details', const InvoiceSettings(), 'template paper bank vat numbers terms'),
          go(Icons.toggle_on, 'Features', const FeatureSettings(), 'turn on off tables kitchen weight production barcode'),
          go(Icons.backup, 'Backup', const BackupSettings(), 'google drive restore save'),
          go(Icons.badge, 'Staff and PIN', const StaffSettings(), 'cashier manager lock password'),
        ],
        go(Icons.color_lens, 'Colours', const ColoursScreen(), 'theme dark normal light mode color blue green pink'),
        go(Icons.storefront, 'Businesses', BusinessesScreen(manage: app.isOwner), 'switch add another shop'),
        go(Icons.settings, 'Settings', const SettingsScreen(), 'about stock alerts history'),
      ]),
    ];
    final words = q.toLowerCase().split(' ').where((w) => w.isNotEmpty);
    bool match(Shortcut s) => words.every((w) => '${s.label} ${tr(s.label)} ${s.hint}'.toLowerCase().contains(w));
    final shown = [for (final (t, l) in groups) (t, l.where(match).toList())].where((g) => g.$2.isNotEmpty).toList();

    return Scaffold(
      appBar: AppBar(title: Text(cfg.shopName), actions: [
        IconButton(tooltip: tr('Switch business'), onPressed: () => open(BusinessesScreen(manage: app.isOwner)), icon: const Icon(Icons.swap_horiz)),
        if (cfg.pinLock) IconButton(tooltip: tr('Lock'), onPressed: app.logout, icon: const Icon(Icons.lock)),
      ]),
      body: ListView(padding: const EdgeInsets.only(top: 12, bottom: 24), children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(decoration: InputDecoration(prefixIcon: Icon(Icons.search), hintText: tr('Find anything')), onChanged: (v) => setState(() => q = v.trim())),
        ),
        if (cfg.role == BusinessRole.both) const Padding(padding: EdgeInsets.fromLTRB(16, 12, 16, 0), child: PortalSwitch()),
        if (app.isOwner && app.cloudEmail == null && _backupDue(cfg.lastBackupAt) && q.isEmpty)
          FlatCard(
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            color: tintAmber,
            border: amberEdge,
            child: ListTile(
              leading: Icon(Icons.backup, color: inkAmber),
              title: Text(cfg.lastBackupAt.isEmpty ? 'No backup yet' : 'Last backup was over a week ago', style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: const Text('Save a copy in case the phone is lost'),
              onTap: () => open(const BackupSettings()),
            ),
          ),
        for (final (title, items) in shown) ...[SectionHead(title), ShortcutGrid(items)],
        if (shown.isEmpty)
          EmptyState(Icons.search_off, 'Nothing called "$q" is switched on.', action: app.isOwner ? 'See all features' : null, onAction: () => open(const FeatureSettings())),
      ]),
    );
  }
}

bool _backupDue(String last) {
  if (last.isEmpty) return true;
  return DateTime.now().difference(DateTime.parse(last)).inDays >= 7;
}

