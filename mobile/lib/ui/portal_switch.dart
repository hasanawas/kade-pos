import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../state/app_state.dart';
import 'common.dart';

/// Switches between the supplier portal and the shop portal, for a business that does both.
class PortalSwitch extends StatelessWidget {
  final bool onDark;
  const PortalSwitch({super.key, this.onDark = false});
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fg = onDark ? Colors.white : brandPrimary;
    return SegmentedButton<Portal>(
      showSelectedIcon: false,
      style: SegmentedButton.styleFrom(
        foregroundColor: fg,
        selectedForegroundColor: onDark ? brandPrimary : Colors.white,
        selectedBackgroundColor: onDark ? Colors.white : brandPrimary,
        side: BorderSide(color: fg.withValues(alpha: 0.6)),
        visualDensity: VisualDensity.compact,
      ),
      segments: const [
        ButtonSegment(value: Portal.supplier, icon: Icon(Icons.local_shipping, size: 18), label: Text('Supplier')),
        ButtonSegment(value: Portal.shop, icon: Icon(Icons.storefront, size: 18), label: Text('My shop')),
      ],
      selected: {app.portal},
      onSelectionChanged: (s) => app.switchPortal(s.first),
    );
  }
}
