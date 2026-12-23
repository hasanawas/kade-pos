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

/// Where people choose normal or dark, and the colours. A tap changes the whole app at once, so they see it before going back.
class ColoursScreen extends StatelessWidget {
  const ColoursScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    Widget head(String s) => Padding(padding: const EdgeInsets.fromLTRB(2, 0, 2, 10), child: Text(s, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: ink)));
    return Scaffold(
      appBar: AppBar(title: const Text('Colours')),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 18, 16, 24 + MediaQuery.paddingOf(context).bottom), children: [
        head('Normal or dark'),
        Row(children: [
          for (final l in AppLook.values) ...[
            if (l.index > 0) const SizedBox(width: 10),
            Expanded(child: _Choice(selected: l == appLook, label: l.label, onTap: () => _use(context, l), child: Padding(padding: const EdgeInsets.only(top: 14), child: Icon(l.icon, size: 28, color: inkAccent)))),
          ],
        ]),
        const SizedBox(height: 24),
        head('Choose your colours'),
        LayoutBuilder(builder: (context, box) {
          final n = (box.maxWidth / 180).floor().clamp(2, 4);
          final w = (box.maxWidth - 12 * (n - 1)) / n;
          return Wrap(spacing: 12, runSpacing: 12, children: [
            for (final t in AppTheme.values)
              SizedBox(
                width: w,
                child: _Choice(
                  selected: t == appTheme,
                  label: t.label,
                  onTap: () {
                    app.setTheme(t);
                    redrawApp();
                  },
                  child: _Sketch(t),
                ),
              ),
          ]);
        }),
        const SizedBox(height: 16),
        Text('Only the app changes. Your bills and invoices keep their own design.', textAlign: TextAlign.center, style: TextStyle(color: inkSoft)),
      ]),
    );
  }
}

/// A picture with its name below, and a tick when it is the one in use.
class _Choice extends StatelessWidget {
  final bool selected;
  final String label;
  final VoidCallback onTap;
  final Widget child;
  const _Choice({required this.selected, required this.label, required this.onTap, required this.child});
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected ? tint : cardBg,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: selected ? inkAccent : hairline, width: selected ? 2 : 1)),
          child: InkWell(
            onTap: onTap,
            child: Column(children: [
              child,
              Container(
                constraints: const BoxConstraints(minHeight: 46),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                alignment: Alignment.center,
                child: Text(label, textAlign: TextAlign.center, maxLines: 2, style: TextStyle(fontSize: 13.5, height: 1.2, fontWeight: selected ? FontWeight.w700 : FontWeight.w600, color: ink)),
              ),
            ]),
          ),
        ),
      );
}

/// The first page in small, in the colours of [theme].
class _Sketch extends StatelessWidget {
  final AppTheme theme;
  const _Sketch(this.theme);
  @override
  Widget build(BuildContext context) {
    Widget bar(double w, double h, Color c) => Container(width: w, height: h, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(h / 2)));
    return Container(
      height: 104,
      color: pageBg,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          height: 50,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [theme.deep, theme.primary, theme.ocean]),
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(10)),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            bar(34, 5, Colors.white.withValues(alpha: 0.6)),
            const SizedBox(height: 6),
            bar(72, 9, Colors.white),
          ]),
        ),
        Expanded(
          child: Center(
            child: FittedBox(fit: BoxFit.scaleDown, child: Row(children: [
              for (var i = 0; i < 4; i++)
                Container(
                  width: 24,
                  height: 24,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: i == 0 ? theme.accent : Color.lerp(cardBg, theme.accent, appDark ? 0.2 : 0.18), borderRadius: BorderRadius.circular(7)),
                  child: bar(10, 4, i == 0 ? theme.primary : (appDark ? theme.inkDark : theme.inkLight)),
                ),
            ])),
          ),
        ),
      ]),
    );
  }
}
