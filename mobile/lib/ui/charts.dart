import 'dart:math';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'common.dart';

/// Daily bars with the day under each bar. Today is drawn in teal, the rest in navy.
class DailyBars extends StatelessWidget {
  final List<(DateTime, int)> days;
  final String Function(int cents) money;
  const DailyBars(this.days, {super.key, required this.money});

  @override
  Widget build(BuildContext context) {
    final maxV = days.fold<int>(0, (m, d) => max(m, d.$2));
    final total = days.fold<int>(0, (s, d) => s + d.$2);
    final best = days.isEmpty ? null : days.reduce((a, b) => b.$2 > a.$2 ? b : a);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text('Total ${money(total)}', style: const TextStyle(fontWeight: FontWeight.bold, color: brandText))),
        if (best != null && best.$2 > 0)
          Text('Best day ${DateFormat('EEE d').format(best.$1)}', style: const TextStyle(fontSize: 12, color: Colors.black54)),
      ]),
      const SizedBox(height: 10),
      SizedBox(
        height: 130,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (var i = 0; i < days.length; i++)
            Expanded(
              child: Tooltip(
                message: '${DateFormat('EEE d MMM').format(days[i].$1)}: ${money(days[i].$2)}',
                triggerMode: TooltipTriggerMode.tap,
                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  Container(
                    height: maxV == 0 ? 2 : max(2.0, 104.0 * days[i].$2 / maxV),
                    margin: const EdgeInsets.symmetric(horizontal: 2.5),
                    decoration: BoxDecoration(
                      color: i == days.length - 1 ? brandSecondary : brandPrimary.withValues(alpha: 0.78),
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    days.length <= 7 || i.isEven || i == days.length - 1 ? DateFormat('d').format(days[i].$1) : '',
                    style: TextStyle(fontSize: 10, color: i == days.length - 1 ? brandSecondary : Colors.black45, fontWeight: i == days.length - 1 ? FontWeight.bold : null),
                  ),
                ]),
              ),
            ),
        ]),
      ),
    ]);
  }
}

/// Labelled horizontal bars, biggest first: best sellers, who owes most, money by age.
class LabelBars extends StatelessWidget {
  final List<(String, int)> items;
  final String Function(int cents) money;
  final List<Color>? colors;
  final String empty;
  const LabelBars(this.items, {super.key, required this.money, this.colors, this.empty = 'Nothing yet'});

  @override
  Widget build(BuildContext context) {
    if (items.every((e) => e.$2 == 0)) return Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(empty, style: const TextStyle(color: Colors.black45)));
    final maxV = items.fold<int>(1, (m, e) => max(m, e.$2));
    return Column(children: [
      for (var i = 0; i < items.length; i++)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(items[i].$1, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13))),
              Text(money(items[i].$2), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            ]),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: items[i].$2 / maxV,
                minHeight: 8,
                backgroundColor: brandBackground,
                color: colors == null ? (i == 0 ? brandSecondary : brandPrimary.withValues(alpha: 0.7)) : colors![i % colors!.length],
              ),
            ),
          ]),
        ),
    ]);
  }
}

/// A white card with a title, for charts on the Home screen.
class ChartCard extends StatelessWidget {
  final String title;
  final Widget child;
  final VoidCallback? onMore;
  const ChartCard(this.title, this.child, {super.key, this.onMore});
  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: brandPrimary))),
              if (onMore != null) IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.chevron_right), onPressed: onMore),
            ]),
            const SizedBox(height: 6),
            Padding(padding: const EdgeInsets.only(right: 8), child: child),
          ]),
        ),
      );
}
