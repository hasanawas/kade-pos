import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../data/repo.dart';
import '../state/app_state.dart';
import 'common.dart';

class ReportsScreen extends StatefulWidget {
  final bool embedded;
  const ReportsScreen({super.key, this.embedded = false});
  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  int days = 7;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final now = DateTime.now();
    final to = DateTime(now.year, now.month, now.day + 1);
    final from = DateTime(now.year, now.month, now.day - (days - 1));
    return Scaffold(
      appBar: widget.embedded ? null : AppBar(title: const Text('Sales report')),
      body: FutureBuilder<Report>(
        key: ValueKey('${app.rev}-$days'),
        future: app.repo.report(from, to),
        builder: (_, snap) {
          final r = snap.data;
          return ListView(padding: const EdgeInsets.all(8), children: [
            Padding(
              padding: const EdgeInsets.all(4),
              child: SegmentedButton<int>(
                segments: const [ButtonSegment(value: 1, label: Text('Today')), ButtonSegment(value: 7, label: Text('7 days')), ButtonSegment(value: 30, label: Text('30 days'))],
                selected: {days},
                onSelectionChanged: (s) => setState(() => days = s.first),
              ),
            ),
            if (r == null)
              const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
            else ...[
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: 2.3,
                children: [
                  Kpi('Sales', app.money(r.totalCents)),
                  Kpi('Bills', '${r.bills}'),
                  Kpi('Average bill', app.money(r.averageCents)),
                  Kpi('Profit before expenses', app.money(r.profitCents)),
                  Kpi('Discounts', app.money(r.discountCents)),
                  Kpi('Returns', app.money(r.returnsCents)),
                  if (app.features.invoices) ...[
                    Kpi('Invoiced', app.money(r.invoicedCents)),
                    Kpi('Invoice payments in', app.money(r.invoicePaidCents)),
                  ],
                  if (app.features.expenses) ...[
                    Kpi('Expenses', app.money(r.expensesCents)),
                    Kpi('Profit left after expenses', app.money(r.netProfitCents), color: r.netProfitCents < 0 ? Colors.red.shade50 : Colors.green.shade50),
                  ],
                ],
              ),
              if (days > 1) Card(child: Padding(padding: const EdgeInsets.all(12), child: _Bars(r.byDay))),
              _section(context, 'Best sellers', [
                for (final t in r.top) _row(t['name'] as String, '${qtyText((t['q'] as num).toDouble(), t['unit'] as String)} · ${amount((t['t'] as num).toInt())}'),
              ]),
              _section(context, 'Payments', [for (final m in r.methods) _row(paymentLabels[m['method']] ?? '${m['method']}', amount((m['t'] as num).toInt()))]),
              if (app.features.expenses)
                _section(context, 'Expenses', [for (final e in r.expenses) _row('${e['category']}', amount((e['t'] as num).toInt()))]),
              _section(context, 'By staff', [for (final s in r.byStaff) _row('${s['name']}', '${s['n']} bills · ${amount((s['t'] as num).toInt())}')]),
            ],
          ]);
        },
      ),
    );
  }

  Widget _section(BuildContext context, String title, List<Widget> rows) => Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            if (rows.isEmpty) const Text('No data') else ...rows,
          ]),
        ),
      );

  Widget _row(String l, String r) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [Expanded(child: Text(l)), Text(r, style: const TextStyle(fontWeight: FontWeight.w600))]),
      );
}

class _Bars extends StatelessWidget {
  final Map<String, int> data;
  const _Bars(this.data);
  @override
  Widget build(BuildContext context) {
    final max = data.values.fold(1, (m, v) => v > m ? v : m);
    final entries = data.entries.toList();
    return SizedBox(
      height: 160,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (final e in entries)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                Flexible(child: FractionallySizedBox(heightFactor: (e.value / max).clamp(0.02, 1.0), child: Container(decoration: BoxDecoration(color: brandPrimary, borderRadius: BorderRadius.circular(3))))),
                const SizedBox(height: 4),
                if (entries.length <= 10 || entries.indexOf(e) % 5 == 0)
                  Text(DateFormat('d/M').format(DateTime.parse(e.key)), style: const TextStyle(fontSize: 10))
                else
                  const Text('', style: TextStyle(fontSize: 10)),
              ]),
            ),
          ),
      ]),
    );
  }
}
