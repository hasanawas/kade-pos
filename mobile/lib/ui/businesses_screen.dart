import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/businesses.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'setup_screen.dart';

/// All businesses on this phone. Each one has its own items, bills, staff and PINs.
class BusinessesScreen extends StatelessWidget {
  /// Owners may delete businesses; from the lock screen you can only switch or add.
  final bool manage;
  const BusinessesScreen({super.key, this.manage = false});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    Future<void> open(BusinessEntry b) async {
      Navigator.popUntil(context, (r) => r.isFirst);
      if (b.id != app.business?.id) await app.openBusiness(b);
    }

    Future<void> delete(BusinessEntry b) async {
      final typed = await askText(context, 'Delete ${b.name}?',
          hint: 'Type the business name to confirm', message: 'All of its items, bills, invoices and staff will be deleted from this phone. Make a backup first.');
      if (typed == null) return;
      if (typed.trim().toLowerCase() != b.name.trim().toLowerCase()) {
        if (context.mounted) toast(context, 'The name did not match, nothing was deleted', error: true);
        return;
      }
      final current = b.id == app.business?.id;
      if (current && context.mounted) Navigator.popUntil(context, (r) => r.isFirst);
      await app.deleteBusiness(b);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Your businesses')),
      body: ListView(children: [
        for (final b in app.businesses)
          ListTile(
            leading: CircleAvatar(
              backgroundColor: brandPrimary.withValues(alpha: 0.1),
              child: Icon(businessIcon(b.type), color: brandPrimary),
            ),
            title: Text(b.name, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(b.type.label),
            selected: b.id == app.business?.id,
            onTap: () => open(b),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              if (b.id == app.business?.id) const Chip(label: Text('Open now'), visualDensity: VisualDensity.compact),
              if (manage)
                IconButton(tooltip: 'Delete', icon: const Icon(Icons.delete_outline), onPressed: () => delete(b)),
            ]),
          ),
        const Divider(),
        ListTile(
          leading: const CircleAvatar(child: Icon(Icons.add)),
          title: const Text('Add a business'),
          subtitle: const Text('Another shop, branch or a different kind of business'),
          onTap: () {
            Navigator.popUntil(context, (r) => r.isFirst);
            app.startAddingBusiness(true);
          },
        ),
      ]),
    );
  }
}
