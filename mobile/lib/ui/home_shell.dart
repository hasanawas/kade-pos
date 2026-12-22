import 'package:material_ui/material_ui.dart';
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
import 'setup_screen.dart';
import 'suppliers_screen.dart';
import 'customers_screen.dart';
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

  /// Scan sits in the middle, after the first two tabs. It opens the camera and is never the current tab.
  static const _scanAt = 2;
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

  /// On the Sell tab every scan goes on the bill. Anywhere else, scan an item and choose what to do.
  void scan(AppState app) {
    if (_label == 'Sell') {
      scanToBill(context, app);
    } else {
      scanAnything(context, app, openSell: () => setState(() => tab = 1));
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final f = app.features;
    final portal = app.portal;
    // Each portal has its own tabs. The supplier portal works from orders and invoices;
    // the shop portal from the sale counter.
    final pages = <(String, IconData, Widget)>[
      ('Home', Icons.home, HomeScreen(onSell: () => setState(() => tab = 1))),
      if (portal == Portal.shop && f.retail) ('Sell', Icons.point_of_sale, const SellScreen()),
      if (portal == Portal.supplier && f.orders && f.invoices)
        ('Orders', Icons.assignment, const InvoicesScreen(key: ValueKey('orders'), initialKind: InvoiceKind.salesOrder, kindLocked: true)),
      if (f.invoices) ('Invoices', Icons.description, const InvoicesScreen(key: ValueKey('invoices'))) else ('Bills', Icons.receipt_long, const BillsScreen()),
      // Scan takes the middle of the bar, so Accounts moves to Home and More.
      if (app.isManager && !f.barcode) ('Accounts', Icons.insights, const AccountsScreen()),
      ('More', Icons.menu, const MoreScreen()),
    ];
    if (portal != _portal) {
      // Switching between the supplier and shop portals keeps you on the same page (More stays More);
      // a page the other portal doesn't have (Sell, Orders) opens its Home.
      final keep = _portal == null ? -1 : pages.indexWhere((p) => p.$1 == _label);
      _portal = portal;
      tab = keep < 0 ? 0 : keep;
      _opened.clear();
    }
    if (tab >= pages.length) tab = 0;
    _label = pages[tab].$1;
    _opened.add(pages[tab].$1);
    return Scaffold(
      // A tab is built the first time it is opened, not at start-up, so the app opens faster.
      body: IndexedStack(key: ValueKey(portal), index: tab, children: [
        for (var i = 0; i < pages.length; i++) (i == tab || _opened.contains(pages[i].$1)) ? pages[i].$3 : const SizedBox.shrink(),
      ]),
      bottomNavigationBar: NavigationBar(
        height: 84,
        selectedIndex: f.barcode && tab >= _scanAt ? tab + 1 : tab,
        onDestinationSelected: (i) {
          if (f.barcode && i == _scanAt) {
            scan(app);
          } else {
            setState(() => tab = f.barcode && i > _scanAt ? i - 1 : i);
          }
        },
        destinations: [
          for (var i = 0; i < pages.length; i++) ...[
            if (f.barcode && i == _scanAt) const NavigationDestination(icon: _ScanIcon(), label: 'Scan'),
            NavigationDestination(icon: Icon(pages[i].$2), label: pages[i].$1),
          ],
        ],
      ),
    );
  }
}

/// The big teal Scan button in the middle of the bottom bar.
class _ScanIcon extends StatelessWidget {
  const _ScanIcon();
  @override
  Widget build(BuildContext context) => Container(
        width: 52,
        height: 42,
        decoration: BoxDecoration(color: brandSecondary, borderRadius: BorderRadius.circular(17), boxShadow: softShadow),
        child: const Icon(Icons.qr_code_scanner, color: brandPrimary, size: 27),
      );
}

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final f = app.features;
    final shop = app.portal == Portal.shop;
    void open(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    Widget head(String t) => Padding(padding: const EdgeInsets.fromLTRB(16, 18, 16, 4), child: Text(t, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)));
    Widget row(IconData icon, String title, String hint, Widget page) => ListTile(
          leading: CircleAvatar(backgroundColor: brandSecondary.withValues(alpha: 0.14), child: Icon(icon, color: brandPrimary)),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(hint),
          trailing: const Icon(Icons.chevron_right, color: Colors.black38),
          onTap: () => open(page),
        );
    return Scaffold(
      appBar: AppBar(title: Text(app.config!.shopName)),
      body: ListView(children: [
        ListTile(
          leading: BrandAvatar(logo: app.logo, type: app.config!.type),
          title: Text(app.config!.shopName, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(app.config!.pinLock ? '${app.staff!.name} · ${app.staff!.role.label}' : app.config!.type.label),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(tooltip: 'Switch business', onPressed: () => open(BusinessesScreen(manage: app.isOwner)), icon: const Icon(Icons.swap_horiz)),
            if (app.config!.pinLock) IconButton(tooltip: 'Lock', onPressed: app.logout, icon: const Icon(Icons.lock)),
          ]),
        ),
        if (app.isOwner && app.cloudEmail == null && _backupDue(app.config!.lastBackupAt))
          Card(
            color: Colors.amber.shade50,
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: ListTile(
              leading: const Icon(Icons.backup, color: Colors.orange),
              title: Text(app.config!.lastBackupAt.isEmpty ? 'No backup yet' : 'Last backup was over a week ago'),
              subtitle: const Text('Save a copy to Google Drive or iCloud in case the phone is lost'),
              onTap: () => open(const BackupSettings()),
            ),
          ),
        if (app.config!.role == BusinessRole.both)
          const Padding(padding: EdgeInsets.fromLTRB(16, 4, 16, 8), child: PortalSwitch()),
        head('Every day'),
        if (app.isManager) row(Icons.inventory_2, shop && app.config!.type == BusinessType.restaurant ? 'Menu items' : 'Items', shop ? 'What you sell, with prices' : 'What you sell and what you make it from', const ProductsScreen()),
        if (app.isManager && f.stock) row(Icons.warehouse, 'Stock', 'How much is left and what to buy', const StockScreen()),
        if (shop && f.retail) row(Icons.receipt_long, 'Bills and returns', 'Find an old bill or take goods back', const BillsScreen()),
        if (!shop) row(Icons.storefront, 'Shops and customers', 'Who you sell to and what they owe', const CustomersScreen()),
        if (shop && f.credit) row(Icons.people, 'Customers and credit book', 'Who owes you money', const CustomersScreen()),
        if (app.isManager && f.production && !shop) row(Icons.precision_manufacturing, 'Production and recipes', 'What you made and what it used', const ProductionScreen()),
        if (f.shifts && shop) row(Icons.schedule, 'Shift and cash', 'Open and close the cash drawer', const ShiftScreen()),
        if (app.isManager) ...[
          head('Money'),
          row(Icons.insights, 'Accounts and reports', 'Your profit, and money in and out', const AccountsScreen()),
          if (f.suppliers) row(Icons.shopping_cart_checkout, shop ? 'Stock you bought' : 'Materials you bought', 'Bills from suppliers and what you still owe', const PurchasesScreen()),
          if (f.expenses) row(Icons.account_balance_wallet, 'Expenses', 'Rent, electricity, wages', const ExpensesScreen()),
          if (f.suppliers) row(Icons.local_shipping, 'Suppliers', 'Who you buy from', const SuppliersScreen()),
        ],
        head('Set up'),
        row(Icons.settings, 'Settings', 'Your details, bill design, backup', const SettingsScreen()),
        const SizedBox(height: 16),
      ]),
    );
  }
}

bool _backupDue(String last) {
  if (last.isEmpty) return true;
  return DateTime.now().difference(DateTime.parse(last)).inDays >= 7;
}

