import 'package:provider/provider.dart';

import '../state/app_state.dart';
import 'ui.dart';

/// Redraws every open page where it is, so nothing typed is lost.
void redrawApp() {
  void redraw(Element e) {
    e.markNeedsBuild();
    e.visitChildren(redraw);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(redraw);
}

Future<void> _use(BuildContext context, AppLook l) {
  final saved = context.read<AppState>().setLook(l);
  redrawApp();
  return saved;
}

/// One tap between normal and dark.
class LookButton extends StatelessWidget {
  final Color? color;
  const LookButton({super.key, this.color});
  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: tr(appDark ? 'Normal mode' : 'Dark mode'),
        color: color,
        visualDensity: VisualDensity.compact,
        onPressed: () => _use(context, appDark ? AppLook.normal : AppLook.dark),
        icon: Icon(appDark ? Icons.light_mode : Icons.dark_mode),
      );
}

/// Normal, dark, or whatever the phone is using.
Future<void> chooseLook(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final l in AppLook.values)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
              leading: Icon(l.icon),
              title: Text(l.label, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
              trailing: l == appLook ? const Icon(Icons.check_circle, color: brandSecondary) : null,
              onTap: () {
                Navigator.pop(sheet);
                _use(context, l);
              },
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 20),
            child: Text('Bills and invoices always stay white.', style: TextStyle(color: inkSoft)),
          ),
        ]),
      ),
    );
