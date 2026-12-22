import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../data/repo.dart';
import '../state/app_state.dart';
import 'accounts_screen.dart';
import 'charts.dart';
import 'common.dart';
import 'customers_screen.dart';
import 'dashboard.dart';
import 'invoices_screen.dart';
import 'production_screen.dart';

enum _Span { week, days30, thisMonth, lastMonth, year }

extension on _Span {
  String get label => switch (this) {
        _Span.week => '7 days',
        _Span.days30 => '30 days',
        _Span.thisMonth => 'This month',
        _Span.lastMonth => 'Last month',
        _Span.year => 'This year',
      };

  /// This period, then the one before it to compare with (the same number of days in).
  ((DateTime, DateTime), (DateTime, DateTime)) get ranges {
    final n = DateTime.now();
    DateTime day(int back) => DateTime(n.year, n.month, n.day - back);
    final end = day(-1);
    DateTime upTo(DateTime d, DateTime max) => d.isAfter(max) ? max : d;
    return switch (this) {
      _Span.week => ((day(6), end), (day(13), day(6))),
      _Span.days30 => ((day(29), end), (day(59), day(29))),
      _Span.thisMonth => ((DateTime(n.year, n.month), end), (DateTime(n.year, n.month - 1), upTo(DateTime(n.year, n.month - 1, n.day + 1), DateTime(n.year, n.month)))),
      _Span.lastMonth => ((DateTime(n.year, n.month - 1), DateTime(n.year, n.month)), (DateTime(n.year, n.month - 2), DateTime(n.year, n.month - 1))),
      _Span.year => ((DateTime(n.year), end), (DateTime(n.year - 1), DateTime(n.year - 1, n.month, n.day + 1))),
    };
  }
}

/// The detailed picture of the business for its owner: how sales are going, when they happen,
/// what sells, what earns, who buys, who owes and where the money goes.
class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});
  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  _Span span = _Span.days30;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final (now, before) = span.ranges;
    final supplier = app.portal == Portal.supplier;
    return Scaffold(
      appBar: AppBar(title: const Text('Business stats'), actions: [
        TextButton(
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AccountsScreen())),
          child: const Text('Money report', style: TextStyle(color: Colors.white)),
        ),
      ]),
      body: Column(children: [
        SizedBox(
          height: 56,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(16, 10, 10, 4), children: [
            for (final s in _Span.values)
              Padding(padding: const EdgeInsets.only(right: 6), child: ChoiceChip(label: Text(s.label), selected: span == s, onSelected: (_) => setState(() => span = s))),
          ]),
        ),
        Expanded(
          child: FutureBuilder(
            key: ValueKey('${app.rev}-$span'),
            future: () async {
              return (
                now: await app.repo.stats(now.$1, now.$2),
                before: await app.repo.stats(before.$1, before.$2),
                debtors: await app.repo.topDebtors(),
                ageing: await app.repo.receivablesAgeing(),
                made: app.features.production ? await app.repo.productionRuns(from: now.$1, to: now.$2) : const <ProductionRun>[],
              );
            }(),
            builder: (context, snap) {
              final d = snap.data;
              if (d == null) return const Center(child: CircularProgressIndicator());
              return ListView(padding: const EdgeInsets.only(bottom: 28), children: _body(context, app, d.now, d.before, d.debtors, d.ageing, d.made, supplier));
            },
          ),
        ),
      ]),
    );
  }

  List<Widget> _body(BuildContext context, AppState app, BusinessStats s, BusinessStats was, List<(String, int)> debtors, Map<String, int> ageing, List<ProductionRun> made, bool supplier) {
    final a = s.accounts;
    void open(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    StatBox box(String label, IconData icon, int cents, int old, {bool lessIsGood = false}) {
      if (old <= 0) return StatBox(label, icon, app.money(cents), 'Nothing to compare yet');
      final pct = ((cents - old) * 100 / old).round();
      final good = lessIsGood ? pct <= 0 : pct >= 0;
      return StatBox(label, icon, app.money(cents), pct == 0 ? 'Same as before' : '${pct > 0 ? 'Up' : 'Down'} ${pct.abs()}% from before', noteColor: good ? inkTeal : inkRed);
    }

    // A long period is drawn by month, a short one by day.
    final byMonth = s.byDay.length > 62;
    final buckets = <(DateTime, int)>[];
    for (final e in s.byDay.entries) {
      if (byMonth && buckets.isNotEmpty && buckets.last.$1.month == e.key.month) {
        buckets.last = (buckets.last.$1, buckets.last.$2 + e.value);
      } else {
        buckets.add((e.key, e.value));
      }
    }
    final best = buckets.isEmpty ? null : buckets.reduce((x, y) => y.$2 > x.$2 ? y : x);
    final week = s.byWeekday;
    final bestDay = week.indexOf(week.reduce((x, y) => x > y ? x : y));
    final from = s.byHour.indexWhere((v) => v > 0), to = s.byHour.lastIndexWhere((v) => v > 0);
    final hours = from < 0 ? const <(String, int)>[] : [for (var h = from; h <= to; h++) (_hour(h), s.byHour[h])];
    final busiest = hours.isEmpty ? -1 : s.byHour.indexOf(s.byHour.reduce((x, y) => x > y ? x : y));
    List<(String, int)> sorted(Map<String, int> m) => (m.entries.where((e) => e.value > 0).map((e) => (e.key, e.value)).toList()..sort((x, y) => y.$2.compareTo(x.$2))).take(6).toList();
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const longDays = ['Mondays', 'Tuesdays', 'Wednesdays', 'Thursdays', 'Fridays', 'Saturdays', 'Sundays'];
    return [
      StatGrid([
        box('Sales', Icons.payments, s.sales, was.sales),
        box('Profit', Icons.trending_up, a.netProfit, was.accounts.netProfit),
        box('Expenses', Icons.account_balance_wallet, a.expenseTotal, was.accounts.expenseTotal, lessIsGood: true),
        box('Average bill', Icons.receipt_long, s.averageCents, was.averageCents),
      ]),
      Panel(
        gradient: navyCardGradient,
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
        radius: 14,
        child: SalesArea(buckets, money: app.money, byMonth: byMonth,
            note: best == null || best.$2 <= 0 ? '' : 'Best ${byMonth ? 'month' : 'day'}: ${DateFormat(byMonth ? 'MMMM' : 'EEE d MMM').format(best.$1)}, ${app.money(best.$2)}'),
      ),
      _Chart('Busiest days', week[bestDay] == 0 ? null : 'You sell the most on ${longDays[bestDay]}',
          s.sales == 0 ? null : ColumnBars([for (var i = 0; i < 7; i++) (days[i], week[i])], height: 80, strong: (i) => i == bestDay)),
      if (hours.isNotEmpty)
        _Chart('Busiest hours', 'Most sales between ${_hour(busiest)} and ${_hour((busiest + 1) % 24)}', ColumnBars(hours, height: 80, strong: (i) => from + i == busiest, labelEvery: hours.length > 7 ? 3 : 1)),
      ChartCard('What sells the most', LabelBars(s.topItems, money: app.money, empty: 'No sales in this period')),
      ChartCard('What earns you the most', LabelBars(s.topProfit, money: app.money, empty: 'Add what each item costs you to see this')),
      if (s.topCustomers.isNotEmpty) ChartCard(supplier ? 'Shops that buy the most' : 'Customers who buy the most', LabelBars(s.topCustomers, money: app.money), onMore: () => open(const CustomersScreen())),
      ChartCard('How people paid', LabelBars([for (final e in sorted(a.moneyIn)) (paymentLabels[e.$1] ?? e.$1, e.$2)], money: app.money, empty: 'No money came in')),
      if (app.features.expenses) ChartCard('Where the money goes', LabelBars(sorted(a.expenses), money: app.money, colors: const [Color(0xFFEA580C)], empty: 'No expenses in this period')),
      if (debtors.isNotEmpty) ChartCard(supplier ? 'Shops that owe the most' : 'Unpaid invoices', LabelBars(debtors, money: app.money, colors: const [Color(0xFFEA580C)]), onMore: () => open(const CustomersScreen(owing: true))),
      if (debtors.isNotEmpty)
        ChartCard('How long they have owed you', LabelBars(ageing.entries.map((e) => (e.key, e.value)).toList(), money: app.money, colors: const [Color(0xFF16A34A), Color(0xFFF59E0B), Color(0xFFEA580C), Color(0xFFDC2626)]),
            onMore: () => open(const InvoicesScreen(initialKind: InvoiceKind.invoice, initialStatus: 'owing'))),
      if (made.isNotEmpty)
        ChartCard('What you made', LabelBars(sorted({for (final r in made) r.productName: made.where((x) => x.productId == r.productId).fold<int>(0, (t, x) => t + x.materialCostCents + x.extraCostCents)}), money: app.money), onMore: () => open(const ProductionScreen())),
    ];
  }
}

String _hour(int h) => '${h % 12 == 0 ? 12 : h % 12} ${h < 12 ? 'AM' : 'PM'}';

class _Chart extends StatelessWidget {
  final String title;
  final String? note;
  final Widget? child;
  const _Chart(this.title, this.note, this.child);
  @override
  Widget build(BuildContext context) => ChartCard(
        title,
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (note != null) Text(note!, style: const TextStyle(color: inkSoft, fontSize: 13)),
          const SizedBox(height: 14),
          child ?? const Text('No sales in this period', style: TextStyle(color: Colors.black45)),
        ]),
      );
}
