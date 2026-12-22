import 'dart:math';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'common.dart';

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

/// A white rounded card with a title, for charts on the Home screen.
class ChartCard extends StatelessWidget {
  final String title;
  final Widget child;
  final VoidCallback? onMore;
  const ChartCard(this.title, this.child, {super.key, this.onMore});
  @override
  Widget build(BuildContext context) => Panel(
        margin: const EdgeInsets.fromLTRB(16, 10, 16, 4),
        padding: const EdgeInsets.fromLTRB(18, 12, 8, 16),
        onTap: onMore,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: brandPrimary))),
            if (onMore != null) const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.chevron_right, color: Color(0xFF7A8CA0))),
          ]),
          const SizedBox(height: 6),
          Padding(padding: const EdgeInsets.only(right: 10), child: child),
        ]),
      );
}

/// Sales over time as a smooth area chart, drawn on a dark card.
class SalesArea extends StatelessWidget {
  final List<(DateTime, int)> points;
  final String Function(int cents) money;
  final bool byMonth;
  final String note;
  const SalesArea(this.points, {super.key, required this.money, this.byMonth = false, this.note = ''});

  @override
  Widget build(BuildContext context) {
    final total = points.fold<int>(0, (s, d) => s + d.$2);
    final last = points.length - 1;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Sales', style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 14)),
      FittedBox(fit: BoxFit.scaleDown, child: Text(money(total), style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w700))),
      if (note.isNotEmpty) Text(note, style: const TextStyle(color: Color(0xFF5EEAD4), fontSize: 13)),
      const SizedBox(height: 14),
      SizedBox(height: 130, width: double.infinity, child: CustomPaint(painter: _AreaPainter([for (final d in points) d.$2.toDouble()]))),
      const SizedBox(height: 6),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        for (final i in {0, if (last > 1) last ~/ 2, last})
          Text(DateFormat(byMonth ? 'MMM' : 'd MMM').format(points[i].$1), style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 12)),
      ]),
    ]);
  }
}

class _AreaPainter extends CustomPainter {
  final List<double> v;
  _AreaPainter(this.v);

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = size.height * i / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    if (v.length < 2) return;
    final maxV = v.reduce(max);
    final top = maxV <= 0 ? 1.0 : maxV * 1.12;
    final pts = [for (var i = 0; i < v.length; i++) Offset(size.width * i / (v.length - 1), size.height - size.height * v[i] / top)];
    // A smooth curve through the points (monotone-ish cubic: control points halfway across).
    final line = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      final a = pts[i - 1], b = pts[i];
      final mx = (a.dx + b.dx) / 2;
      line.cubicTo(mx, a.dy, mx, b.dy, b.dx, b.dy);
    }
    final area = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [brandSecondary.withValues(alpha: 0.55), brandAccent.withValues(alpha: 0.05)])
            .createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = const Color(0xFF5EEAD4)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );
    final last = pts.last;
    canvas.drawCircle(last, 7, Paint()..color = brandSecondary.withValues(alpha: 0.3));
    canvas.drawCircle(last, 4, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _AreaPainter old) => old.v.join(',') != v.join(',');
}
