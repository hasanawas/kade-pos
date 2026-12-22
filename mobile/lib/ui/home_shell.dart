import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../state/app_state.dart';
import 'portal_switch.dart';
import 'bills_screen.dart';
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
      if (app.isManager) ('Accounts', Icons.insights, const AccountsScreen()),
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
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: [for (final p in pages) NavigationDestination(icon: Icon(p.$2), label: p.$1)],
      ),
    );
  }
}

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final f = app.features;
    final shop = app.portal == Portal.shop;
    void open(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));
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
        const Divider(),
        if (shop && f.retail) ListTile(leading: const Icon(Icons.receipt_long), title: const Text('Bills and returns'), onTap: () => open(const BillsScreen())),
        if (app.isManager) ListTile(leading: const Icon(Icons.inventory_2), title: Text(shop ? (app.config!.type.name == 'restaurant' ? 'Menu items' : 'Products') : 'Products and raw materials'), onTap: () => open(const ProductsScreen())),
        if (app.isManager && f.stock) ListTile(leading: const Icon(Icons.warehouse), title: const Text('Stock'), onTap: () => open(const StockScreen())),
        if (!shop) ListTile(leading: const Icon(Icons.storefront), title: const Text('Shops and customers'), onTap: () => open(const CustomersScreen())),
        if (shop && f.credit) ListTile(leading: const Icon(Icons.people), title: const Text('Customers and credit book'), onTap: () => open(const CustomersScreen())),
        if (app.isManager && f.production && !shop)
          ListTile(leading: const Icon(Icons.precision_manufacturing), title: const Text('Production and recipes'), onTap: () => open(const ProductionScreen())),
        if (app.isManager && f.expenses) ListTile(leading: const Icon(Icons.account_balance_wallet), title: const Text('Expenses'), onTap: () => open(const ExpensesScreen())),
        if (app.isManager && f.suppliers) ListTile(leading: const Icon(Icons.shopping_cart_checkout), title: Text(shop ? 'Purchases (stock bought)' : 'Purchases (materials bought)'), onTap: () => open(const PurchasesScreen())),
        if (app.isManager && f.suppliers) ListTile(leading: const Icon(Icons.local_shipping), title: const Text('Suppliers'), onTap: () => open(const SuppliersScreen())),
        if (app.isManager) ListTile(leading: const Icon(Icons.insights), title: const Text('Accounts and reports'), onTap: () => open(const AccountsScreen())),
        if (f.shifts && shop) ListTile(leading: const Icon(Icons.schedule), title: const Text('Shift and cash'), onTap: () => open(const ShiftScreen())),
        ListTile(leading: const Icon(Icons.settings), title: const Text('Settings'), onTap: () => open(const SettingsScreen())),
      ]),
    );
  }
}

bool _backupDue(String last) {
  if (last.isEmpty) return true;
  return DateTime.now().difference(DateTime.parse(last)).inDays >= 7;
}

