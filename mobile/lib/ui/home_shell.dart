import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../state/app_state.dart';
import 'bills_screen.dart';
import 'customers_screen.dart';
import 'products_screen.dart';
import 'reports_screen.dart';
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

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final pages = <(String, IconData, Widget)>[
      ('Sell', Icons.point_of_sale, const SellScreen()),
      ('Bills', Icons.receipt_long, const BillsScreen()),
      if (app.isManager) ('Reports', Icons.bar_chart, const ReportsScreen()),
      ('More', Icons.menu, const MoreScreen()),
    ];
    if (tab >= pages.length) tab = 0;
    return Scaffold(
      body: IndexedStack(index: tab, children: [for (final p in pages) p.$3]),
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
    void open(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    return Scaffold(
      appBar: AppBar(title: Text(app.config!.shopName)),
      body: ListView(children: [
        ListTile(
          leading: const CircleAvatar(child: Icon(Icons.person)),
          title: Text(app.staff!.name),
          subtitle: Text(app.staff!.role.label),
          trailing: TextButton.icon(onPressed: app.logout, icon: const Icon(Icons.lock), label: const Text('Lock')),
        ),
        const Divider(),
        if (app.isManager) ListTile(leading: const Icon(Icons.inventory_2), title: Text(app.config!.type.name == 'restaurant' ? 'Menu items' : 'Products'), onTap: () => open(const ProductsScreen())),
        if (app.isManager && f.stock) ListTile(leading: const Icon(Icons.warehouse), title: const Text('Stock'), onTap: () => open(const StockScreen())),
        if (f.credit) ListTile(leading: const Icon(Icons.people), title: const Text('Customers and credit book'), onTap: () => open(const CustomersScreen())),
        if (f.shifts) ListTile(leading: const Icon(Icons.schedule), title: const Text('Shift and cash'), onTap: () => open(const ShiftScreen())),
        ListTile(leading: const Icon(Icons.settings), title: const Text('Settings'), onTap: () => open(const SettingsScreen())),
      ]),
    );
  }
}
