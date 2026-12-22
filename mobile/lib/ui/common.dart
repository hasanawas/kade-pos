import 'ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../data/industries.dart';
import '../data/models.dart';
import '../state/app_state.dart';

// Brand colours chosen by Hasan: navy, teal and white.
const brandPrimary = Color(0xFF15304B); // navy
const brandSecondary = Color(0xFF14B8A6); // teal
const brandBackground = Color(0xFFF5F7FA);
const brandText = Color(0xFF172033);
const brandAccent = Color(0xFF3B82F6); // blue

// Gradients for the dashboard look: deep navy into ocean teal.
const brandDeep = Color(0xFF0F2438);
const brandOcean = Color(0xFF1B5E70);
const brandGradient = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [brandDeep, brandPrimary, brandOcean]);
const navyCardGradient = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF1A3A5A), brandPrimary]);
const tealCardGradient = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF1E7D86), Color(0xFF2A9D9B)]);

/// The soft shadow under white cards.
final softShadow = [BoxShadow(color: brandPrimary.withValues(alpha: 0.08), blurRadius: 18, offset: const Offset(0, 6))];

/// A rounded panel: white with a soft shadow, or filled with a gradient.
class Panel extends StatelessWidget {
  final Widget child;
  final Gradient? gradient;
  final EdgeInsetsGeometry padding, margin;
  final VoidCallback? onTap;
  final double radius;
  const Panel({super.key, required this.child, this.gradient, this.padding = const EdgeInsets.all(16), this.margin = EdgeInsets.zero, this.onTap, this.radius = 20});
  @override
  Widget build(BuildContext context) => Container(
        margin: margin,
        decoration: BoxDecoration(
          color: gradient == null ? Colors.white : null,
          gradient: gradient,
          borderRadius: BorderRadius.circular(radius),
          boxShadow: gradient == null ? softShadow : [BoxShadow(color: brandPrimary.withValues(alpha: 0.22), blurRadius: 16, offset: const Offset(0, 6))],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(borderRadius: BorderRadius.circular(radius), onTap: onTap, child: Padding(padding: padding, child: child)),
        ),
      );
}

void toast(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg), backgroundColor: error ? Colors.red.shade700 : null, behavior: SnackBarBehavior.floating));
}

Future<bool> confirm(BuildContext context, String title, String body, {String ok = 'OK', bool danger = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(
          style: danger ? FilledButton.styleFrom(backgroundColor: Colors.red.shade700) : null,
          onPressed: () => Navigator.pop(c, true),
          child: Text(ok),
        ),
      ],
    ),
  );
  return r ?? false;
}

/// Asks for one value. Returns null if cancelled.
Future<String?> askText(BuildContext context, String title, {String label = '', String initial = '', bool number = false, String? hint, String? message, TextInputType? keyboard}) {
  final ctl = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (message != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(message)),
        TextField(
          controller: ctl,
          autofocus: true,
          keyboardType: keyboard ?? (number ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text),
          decoration: InputDecoration(labelText: tr(label), hintText: hint == null ? null : tr(hint)),
          onSubmitted: (v) => Navigator.pop(c, v),
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, ctl.text), child: const Text('OK')),
      ],
    ),
  );
}

class PinPad extends StatefulWidget {
  final Future<String?> Function(String pin) onSubmit;
  const PinPad({super.key, required this.onSubmit});
  @override
  State<PinPad> createState() => _PinPadState();
}

class _PinPadState extends State<PinPad> {
  String pin = '';
  String? error;

  void press(String d) => setState(() {
        error = null;
        if (pin.length < 6) pin += d;
      });

  Future<void> submit() async {
    if (pin.length < 4) return;
    final p = pin;
    setState(() => pin = '');
    final e = await widget.onSubmit(p);
    if (mounted) setState(() => error = e);
  }

  @override
  Widget build(BuildContext context) {
    Widget key(String label, VoidCallback onTap, {bool primary = false, IconData? icon}) => Padding(
          padding: const EdgeInsets.all(6),
          child: SizedBox(
            width: 76,
            height: 64,
            child: primary
                ? FilledButton(onPressed: onTap, child: Text(label, style: const TextStyle(fontSize: 18)))
                : OutlinedButton(
                    onPressed: onTap,
                    child: icon != null ? Icon(icon, semanticLabel: label) : Text(label, style: const TextStyle(fontSize: 22)),
                  ),
          ),
        );
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(
          pin.length < 4 ? 4 : pin.length,
          (i) => Container(
            margin: const EdgeInsets.all(7),
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < pin.length ? brandPrimary : null,
              border: Border.all(color: i < pin.length ? brandPrimary : Colors.grey, width: 2),
            ),
          ),
        ),
      ),
      SizedBox(height: 24, child: error == null ? null : Text(error!, style: TextStyle(color: Colors.red.shade700))),
      for (final row in [['1', '2', '3'], ['4', '5', '6'], ['7', '8', '9']])
        Row(mainAxisSize: MainAxisSize.min, children: [for (final d in row) key(d, () => press(d))]),
      Row(mainAxisSize: MainAxisSize.min, children: [
        key('Delete', icon: Icons.backspace_outlined, () => setState(() => pin = pin.isEmpty ? '' : pin.substring(0, pin.length - 1))),
        key('0', () => press('0')),
        key('OK', submit, primary: true),
      ]),
    ]);
  }
}

/// Asks for a manager or owner PIN. Returns the approving staff member, or null.
/// Skipped (returns the current user) when the owner has turned manager approval off.
Future<Staff?> managerApproval(BuildContext context, String reason) async {
  final app = context.read<AppState>();
  if (!app.config!.pinLock || !app.config!.managerApproval || app.isManager) return app.staff;
  return showDialog<Staff>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Manager approval'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(reason),
          const SizedBox(height: 12),
          PinPad(onSubmit: (pin) async {
            final s = await app.repo.staffByPin(pin);
            if (s == null) return 'Wrong PIN';
            if (!s.atLeast(Role.manager)) return '${s.name} is not a manager';
            if (c.mounted) Navigator.pop(c, s);
            return null;
          }),
        ]),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel'))],
    ),
  );
}

final moneyInput = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))];
final digitsOnly = [FilteringTextInputFormatter.digitsOnly];

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String text;

  /// An optional button, so an empty page always says what to do next.
  final String? action;
  final VoidCallback? onAction;
  const EmptyState(this.icon, this.text, {super.key, this.action, this.onAction});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 48, color: Colors.grey.shade400),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center, style: TextStyle(color: Colors.grey.shade700, fontSize: 16)),
            if (action != null) ...[
              const SizedBox(height: 18),
              FilledButton.icon(style: FilledButton.styleFrom(minimumSize: const Size(200, 52)), onPressed: onAction, icon: const Icon(Icons.add), label: Text(action!)),
            ],
          ]),
        ),
      );
}

class Kpi extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;
  const Kpi(this.label, this.value, {super.key, this.color});
  @override
  Widget build(BuildContext context) => Card(
        color: color,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 4),
            Text(value, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          ]),
        ),
      );
}

/// How many are left, short: "12" or "2.5 kg".
String leftText(double q, String unit) => unit == 'each' ? numText(q) : '${numText(q)} ${unitWord(q, unit)}';

/// 10.0 as "10", 2.5 as "2.5".
String numText(double v) => v == v.roundToDouble() ? v.toInt().toString() : '$v';

/// " /kg" after a price; nothing for things sold one by one.
String perUnit(String unit) => unit == 'each' ? '' : ' /$unit';

/// "Best before 5 Jan" when a product has that date, or null.
String? freshText(Product p) {
  final d = p.daysFresh;
  return d == null ? null : (d < 0 ? 'Out of date' : (d == 0 ? 'Best before today' : 'Best before ${uiDate('d MMM').format(p.bestBeforeDate!)}'));
}
