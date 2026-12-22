import '../data/models.dart';
import 'common.dart';
import 'ui.dart';

/// The small picture on each first-page card: a shop, a delivery truck, or both.
class RoleArt extends StatelessWidget {
  final BusinessRole role;
  const RoleArt({super.key, required this.role});
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: CustomPaint(size: const Size(112, 92), painter: _RolePainter(role)),
      );
}

class _RolePainter extends CustomPainter {
  final BusinessRole role;
  const _RolePainter(this.role);

  static const _light = Color(0xFFBFEAE3), _glass = Color(0xFFCFE6F5), _amber = Color(0xFFF5B544), _road = Color(0xFFB9D6D6);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint();
    void box(double l, double t, double w, double h, Color c, [double r = 0]) => canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(l, t, w, h), Radius.circular(r)), p..color = c);

    void shop() {
      box(8, 22, 64, 44, Colors.white);
      box(14, 40, 28, 18, _glass, 2);
      box(17, 50, 6, 8, _amber, 1.5);
      box(25, 47, 6, 11, brandSecondary, 1.5);
      box(33, 52, 6, 6, brandPrimary, 1.5);
      box(48, 40, 17, 26, brandPrimary, 2);
      box(60, 53, 2.5, 2.5, _amber, 1.25);
      // The striped awning, with a scalloped edge.
      for (var i = 0; i < 6; i++) {
        final x = 4 + i * 12.0;
        canvas.drawPath(
          Path()
            ..moveTo(x + (40 - x) * 0.1, 14)
            ..lineTo(x + 12 + (40 - x - 12) * 0.1, 14)
            ..lineTo(x + 12, 30)
            ..arcToPoint(Offset(x, 30), radius: const Radius.circular(6))
            ..close(),
          p..color = i.isEven ? brandSecondary : const Color(0xFFF4FBFA),
        );
      }
      box(6, 10, 68, 5, brandPrimary, 2);
    }

    void truck() {
      box(2, 20, 46, 36, brandPrimary, 3);
      box(9, 35, 32, 5, brandSecondary, 2);
      canvas.drawPath(
        Path()
          ..moveTo(50, 30)
          ..lineTo(63, 30)
          ..lineTo(74, 43)
          ..lineTo(74, 56)
          ..lineTo(50, 56)
          ..close(),
        p..color = brandSecondary,
      );
      canvas.drawPath(
        Path()
          ..moveTo(55, 34)
          ..lineTo(62, 34)
          ..lineTo(69, 43)
          ..lineTo(55, 43)
          ..close(),
        p..color = _glass,
      );
      box(70, 48, 4, 4, _amber, 1);
      box(2, 55, 73, 4, const Color(0xFF0D2238), 1);
      for (final x in [16.0, 60.0]) {
        canvas.drawCircle(Offset(x, 59), 8, p..color = const Color(0xFF0D2238));
        canvas.drawCircle(Offset(x, 59), 3.5, p..color = Colors.white);
      }
    }

    void at(double x, double y, double k, void Function() draw) {
      canvas.save();
      canvas.translate(x, y);
      canvas.scale(k);
      draw();
      canvas.restore();
    }

    final both = role == BusinessRole.both;
    canvas.drawRect(Offset.zero & size, p..color = const Color(0xFFE3F6F3));
    canvas.drawCircle(Offset(size.width * 0.78, size.height * 0.28), 26, p..color = _light);
    box(0, 78, size.width, 14, _road);
    if (role == BusinessRole.shop) at(16, 12, 1, shop);
    if (role == BusinessRole.supplier) at(17, 10.5, 1.02, truck);
    if (both) {
      at(6, 21, 0.86, shop);
      at(52, 41, 0.72, truck);
    }
  }

  @override
  bool shouldRepaint(_RolePainter old) => old.role != role;
}
