import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../state/app_state.dart';
import 'common.dart';

class OpenShiftPanel extends StatefulWidget {
  const OpenShiftPanel({super.key});
  @override
  State<OpenShiftPanel> createState() => _OpenShiftPanelState();
}

class _OpenShiftPanelState extends State<OpenShiftPanel> {
  final ctl = TextEditingController();
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return ListView(padding: const EdgeInsets.all(20), children: [
      Text('Open a shift to start selling', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 6),
      const Text('Count the cash in the drawer and enter it as the opening float.'),
      const SizedBox(height: 16),
      TextField(controller: ctl, autofocus: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: moneyInput, decoration: InputDecoration(labelText: 'Opening cash', prefixText: '${app.config!.currency} ')),
      const SizedBox(height: 16),
      FilledButton(
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
        onPressed: () async {
          try {
            await app.repo.startShift(app.staff!.id, toCents(ctl.text));
            await app.refreshShift();
          } catch (e) {
            if (context.mounted) toast(context, e.toString(), error: true);
          }
        },
        child: const Text('Open shift'),
      ),
    ]);
  }
}

class ShiftScreen extends StatefulWidget {
  const ShiftScreen({super.key});
  @override
  State<ShiftScreen> createState() => _ShiftScreenState();
}

class _ShiftScreenState extends State<ShiftScreen> {
  final counted = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final shift = app.shift;
    return Scaffold(
      appBar: AppBar(title: const Text('Shift and cash')),
      body: shift == null
          ? const OpenShiftPanel()
          : FutureBuilder(
              key: ValueKey(app.rev),
              future: Future.wait([app.repo.expectedCash(shift), app.repo.recentShifts(), app.repo.staff()]),
              builder: (_, snap) {
                if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                final expected = snap.data![0] as int;
                final recent = snap.data![1] as List<Shift>;
                final staff = snap.data![2] as List<Staff>;
                final c = toCents(counted.text);
                final diff = c - expected;
                return ListView(padding: const EdgeInsets.all(16), children: [
                  Text('Opened ${DateFormat('d MMM HH:mm').format(shift.openedAt)} by ${staff.where((s) => s.id == shift.staffId).firstOrNull?.name ?? ''}'),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(child: Kpi('Opening float', app.money(shift.openingFloatCents))),
                    Expanded(child: Kpi('Cash expected now', app.money(expected))),
                  ]),
                  const SizedBox(height: 16),
                  Text('Close the shift', style: Theme.of(context).textTheme.titleMedium),
                  const Text('Count all the cash in the drawer, including the float.'),
                  const SizedBox(height: 12),
                  TextField(controller: counted, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: moneyInput, decoration: InputDecoration(labelText: 'Cash counted', prefixText: '${app.config!.currency} '), onChanged: (_) => setState(() {})),
                  if (counted.text.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(diff == 0 ? 'Exact' : diff > 0 ? 'Over by ${app.money(diff)}' : 'Short by ${app.money(-diff)}',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: diff < 0 ? Colors.red.shade700 : brandPrimary)),
                    ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: counted.text.isEmpty
                        ? null
                        : () async {
                            if (!await confirm(context, 'Close shift?', 'Counted ${app.money(c)}.')) return;
                            await app.repo.closeShift(shift, c);
                            counted.clear();
                            await app.refreshShift();
                          },
                    child: const Text('Close shift'),
                  ),
                  const SizedBox(height: 24),
                  Text('Recent shifts', style: Theme.of(context).textTheme.titleMedium),
                  for (final s in recent)
                    ListTile(
                      dense: true,
                      title: Text(DateFormat('d MMM HH:mm').format(s.openedAt)),
                      subtitle: Text('Expected ${amount(s.expectedCashCents ?? 0)} · counted ${amount(s.countedCashCents ?? 0)}'),
                      trailing: Text(amount(s.differenceCents ?? 0), style: TextStyle(color: (s.differenceCents ?? 0) < 0 ? Colors.red.shade700 : null)),
                    ),
                ]);
              },
            ),
    );
  }
}
