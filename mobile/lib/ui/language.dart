import 'package:provider/provider.dart';

import '../state/app_state.dart';
import 'common.dart';
import 'ui.dart';

/// Changes the language and redraws every open page where it is, so nothing typed is lost.
Future<void> _use(BuildContext context, AppLang l) {
  final saved = context.read<AppState>().setLang(l);
  void redraw(Element e) {
    e.markNeedsBuild();
    e.visitChildren(redraw);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(redraw);
  return saved;
}

/// Asks for the language. Each one is written in its own letters.
Future<void> chooseLanguage(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final l in AppLang.values)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
              title: Text(l.label, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
              trailing: l == appLang ? const Icon(Icons.check_circle, color: brandSecondary) : null,
              onTap: () {
                Navigator.pop(sheet);
                _use(context, l);
              },
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 20),
            child: Text('Bills you send to customers stay in English.', style: TextStyle(color: Colors.grey.shade700)),
          ),
        ]),
      ),
    );

/// The three languages side by side, for the first page.
class LanguageBar extends StatelessWidget {
  const LanguageBar({super.key});
  @override
  Widget build(BuildContext context) => Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
        for (final l in AppLang.values)
          Material(
            color: l == appLang ? Colors.white : Colors.white.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => _use(context, l),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                child: Text(l.label, style: TextStyle(color: l == appLang ? brandPrimary : Colors.white, fontWeight: FontWeight.w600)),
              ),
            ),
          ),
      ]);
}
