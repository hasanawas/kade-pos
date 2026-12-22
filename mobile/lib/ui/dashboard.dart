import 'dart:math';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'common.dart';

const inkSoft = Color(0xFF5B6B7E); // small text on white
const inkTeal = Color(0xFF0B5F58); // teal dark enough to read on white
const inkAmber = Color(0xFF9A5B00);
const inkRed = Color(0xFFB42318);
const mint = Color(0xFFE8F4F3);
const hairline = Color(0xFFE1E7EE);

/// A white card with a thin outline, as on the first page.
class FlatCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry margin, padding;
  final VoidCallback? onTap;
  final Color color, border;
  const FlatCard({super.key, required this.child, this.margin = const EdgeInsets.symmetric(horizontal: 16), this.padding = EdgeInsets.zero, this.onTap, this.color = Colors.white, this.border = hairline});
  @override
  Widget build(BuildContext context) => Padding(
        padding: margin,
        child: Material(
          color: color,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: border)),
          child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
        ),
      );
}

/// A heading with an optional link on the right.
class SectionHead extends StatelessWidget {
  final String title;
  final String? link;
  final VoidCallback? onTap;
  const SectionHead(this.title, {super.key, this.link, this.onTap});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 12, 8, 0),
        child: Row(children: [
          Expanded(child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: brandText))),
          if (link == null)
            const SizedBox(height: 44)
          else
            TextButton(onPressed: onTap, child: Text(link!, style: const TextStyle(color: inkTeal, fontSize: 14, fontWeight: FontWeight.w700))),
        ]),
      );
}

class IconBox extends StatelessWidget {
  final IconData icon;
  final double size;
  final bool strong;
  const IconBox(this.icon, {super.key, this.size = 40, this.strong = false});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: strong ? brandSecondary : mint, borderRadius: BorderRadius.circular(size * 0.27)),
        child: Icon(icon, size: size * 0.52, color: strong ? brandPrimary : inkTeal),
      );
}

/// One place to go: an icon and a short name. [hint] is used when searching.
class Shortcut {
  final IconData icon;
  final String label, hint;
  final VoidCallback onTap;
  const Shortcut(this.icon, this.label, this.onTap, {this.hint = ''});
}

/// Shortcuts four to a row. The first one is teal when [strongFirst] is set.
class ShortcutGrid extends StatelessWidget {
  final List<Shortcut> items;
  final bool strongFirst;
  final double iconSize;
  const ShortcutGrid(this.items, {super.key, this.strongFirst = false, this.iconSize = 44});
  @override
  Widget build(BuildContext context) => FlatCard(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: Column(children: [
          for (var i = 0; i < items.length; i += 4)
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (var j = i; j < i + 4; j++)
                Expanded(
                  child: j >= items.length
                      ? const SizedBox.shrink()
                      : InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: items[j].onTap,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
                            child: Column(children: [
                              IconBox(items[j].icon, size: iconSize, strong: strongFirst && j == 0),
                              const SizedBox(height: 6),
                              Text(items[j].label, textAlign: TextAlign.center, maxLines: 2, style: const TextStyle(fontSize: 13, height: 1.2, fontWeight: FontWeight.w600, color: brandText)),
                            ]),
                          ),
                        ),
                ),
            ]),
        ]),
      );
}

/// A number on the first page: what it is, how much, and one short note.
class StatBox extends StatelessWidget {
  final String label, value, note;
  final IconData icon;
  final Color? noteColor;
  final VoidCallback? onTap;
  const StatBox(this.label, this.icon, this.value, this.note, {super.key, this.noteColor, this.onTap});
  @override
  Widget build(BuildContext context) => FlatCard(
        margin: EdgeInsets.zero,
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: inkSoft, fontSize: 13.5))),
            Icon(icon, size: 20, color: inkTeal),
          ]),
          const SizedBox(height: 5),
          FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(value, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: brandText))),
          const SizedBox(height: 1),
          Text(note, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: noteColor ?? inkSoft, fontSize: 13)),
        ]),
      );
}

/// Boxes two to a row, all the same height in a row.
class StatGrid extends StatelessWidget {
  final List<Widget> boxes;
  const StatGrid(this.boxes, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(children: [
          for (var i = 0; i < boxes.length; i += 2)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: IntrinsicHeight(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Expanded(child: boxes[i]),
                  const SizedBox(width: 10),
                  Expanded(child: i + 1 < boxes.length ? boxes[i + 1] : const SizedBox.shrink()),
                ]),
              ),
            ),
        ]),
      );
}

/// Upright bars with a label under each. The bars in [strong] are teal.
class ColumnBars extends StatelessWidget {
  final List<(String, int)> items;
  final double height;
  final bool Function(int i)? strong;

  /// Shows only every n-th label when there are many bars.
  final int labelEvery;
  const ColumnBars(this.items, {super.key, this.height = 56, this.strong, this.labelEvery = 1});
  @override
  Widget build(BuildContext context) {
    final top = items.fold<int>(1, (m, e) => max(m, e.$2));
    final gap = items.length > 14 ? 1.5 : 4.0;
    return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      for (var i = 0; i < items.length; i++)
        Expanded(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              height: max(3, height * max(0, items[i].$2) / top),
              margin: EdgeInsets.symmetric(horizontal: gap),
              decoration: BoxDecoration(
                color: strong == null || strong!(i) ? brandSecondary : const Color(0xFFC5D3DF),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
              ),
            ),
            const SizedBox(height: 5),
            SizedBox(
              height: 16,
              child: i % labelEvery != 0
                  ? null
                  : OverflowBox(maxWidth: 60, child: Text(items[i].$1, softWrap: false, style: const TextStyle(fontSize: 12, color: inkSoft))),
            ),
          ]),
        ),
    ]);
  }
}

/// One line in a list on the first page.
class LineRow extends StatelessWidget {
  final String title, sub, value, status;
  final Color? statusColor;
  final VoidCallback? onTap;
  final bool first;
  const LineRow({super.key, required this.title, required this.sub, required this.value, this.status = '', this.statusColor, this.onTap, this.first = false});
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Container(
          decoration: first ? null : const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFFEDF1F5)))),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: brandText)),
                const SizedBox(height: 1),
                Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: inkSoft)),
              ]),
            ),
            const SizedBox(width: 10),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(value, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: brandText)),
              if (status.isNotEmpty) Text(status, style: TextStyle(fontSize: 13, color: statusColor ?? inkSoft)),
            ]),
          ]),
        ),
      );
}

Color billStatusColor(String s) => switch (s) {
      'Paid' || 'Fully paid' || 'Invoiced' => inkTeal,
      'Overdue' || 'Cancelled' || 'Return' => inkRed,
      _ => inkAmber,
    };

/// "Today", "Yesterday", "Tomorrow" or "Sat 26 Dec".
String friendlyDay(DateTime d) {
  final n = DateTime.now();
  final diff = DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(n.year, n.month, n.day)).inDays;
  return switch (diff) { 0 => 'Today', 1 => 'Tomorrow', -1 => 'Yesterday', _ => DateFormat('EEE d MMM').format(d) };
}
