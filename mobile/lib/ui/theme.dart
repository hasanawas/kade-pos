import 'package:material_ui/material_ui.dart';

import 'common.dart';

/// The app's look: navy and teal, rounded soft cards, no hard outlines.
ThemeData kadeTheme() {
  const radius12 = BorderRadius.all(Radius.circular(12));
  const radius14 = BorderRadius.all(Radius.circular(14));
  final base = ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: brandPrimary,
      primary: brandPrimary,
      onPrimary: Colors.white,
      secondary: brandSecondary,
      onSecondary: brandPrimary,
      secondaryContainer: brandSecondary.withValues(alpha: 0.18),
      onSecondaryContainer: brandText,
      tertiary: brandAccent,
      surface: Colors.white,
      onSurface: brandText,
      outlineVariant: const Color(0xFFE3E9F0),
    ),
    scaffoldBackgroundColor: brandBackground,
    visualDensity: VisualDensity.standard,
  );
  return base.copyWith(
    appBarTheme: const AppBarTheme(
      backgroundColor: brandPrimary,
      foregroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ).copyWith(titleTextStyle: base.textTheme.titleLarge!.copyWith(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      elevation: 8,
      shadowColor: brandPrimary.withValues(alpha: 0.25),
      indicatorColor: brandSecondary.withValues(alpha: 0.18),
      surfaceTintColor: Colors.transparent,
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(color: s.contains(WidgetState.selected) ? brandPrimary : const Color(0xFF7A8CA0))),
      labelTextStyle: WidgetStateProperty.resolveWith((s) => base.textTheme.labelMedium!.copyWith(
            fontSize: 12,
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
            color: s.contains(WidgetState.selected) ? brandPrimary : const Color(0xFF7A8CA0),
          )),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 1.5,
      shadowColor: brandPrimary.withValues(alpha: 0.18),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(18))),
    ),
    listTileTheme: const ListTileThemeData(iconColor: brandPrimary),
    dividerTheme: const DividerThemeData(color: Color(0xFFE3E9F0), space: 1),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: brandSecondary,
      foregroundColor: brandPrimary,
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(18))),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: const RoundedRectangleBorder(borderRadius: radius14),
        textStyle: base.textTheme.labelLarge!.copyWith(fontWeight: FontWeight.w700, fontSize: 15),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: brandPrimary,
        side: const BorderSide(color: Color(0xFFC9D4E0)),
        shape: const RoundedRectangleBorder(borderRadius: radius14),
        textStyle: base.textTheme.labelLarge!.copyWith(fontWeight: FontWeight.w600),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.white,
      selectedColor: brandSecondary.withValues(alpha: 0.18),
      side: const BorderSide(color: Color(0xFFDCE4EC)),
      shape: const StadiumBorder(),
      labelStyle: base.textTheme.labelLarge!.copyWith(color: brandText, fontWeight: FontWeight.w500),
      checkmarkColor: brandPrimary,
    ),
    tabBarTheme: const TabBarThemeData(labelColor: Colors.white, unselectedLabelColor: Colors.white70, indicatorColor: brandSecondary),
    inputDecorationTheme: const InputDecorationTheme(
      isDense: true,
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: radius12, borderSide: BorderSide(color: Color(0xFFD6DFE8))),
      enabledBorder: OutlineInputBorder(borderRadius: radius12, borderSide: BorderSide(color: Color(0xFFD6DFE8))),
      focusedBorder: OutlineInputBorder(borderRadius: radius12, borderSide: BorderSide(color: brandSecondary, width: 2)),
      prefixIconColor: Color(0xFF6B7F94),
    ),
    snackBarTheme: const SnackBarThemeData(backgroundColor: brandPrimary, shape: RoundedRectangleBorder(borderRadius: radius12)),
    dialogTheme: const DialogThemeData(backgroundColor: Colors.white, surfaceTintColor: Colors.transparent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(22)))),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: Colors.white, surfaceTintColor: Colors.transparent),
  );
}

/// The Mudalali mark: a shop awning over a letter M, as on the app icon. Made for navy backgrounds.
class BrandMark extends StatelessWidget {
  final double size;
  const BrandMark({super.key, this.size = 64});
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: const _MarkPainter());
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter();

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn on a 288 x 288 grid, the same shapes as ic_launcher_foreground.xml.
    canvas.scale(size.width / 288);
    for (var i = 0; i < 4; i++) {
      final stripe = RRect.fromLTRBAndCorners(i * 72, 5, i * 72 + 72, 127, bottomLeft: const Radius.circular(36), bottomRight: const Radius.circular(36));
      canvas.drawRRect(stripe, Paint()..color = i.isEven ? brandSecondary : Colors.white);
    }
    final m = Path()
      ..moveTo(36, 263)
      ..lineTo(36, 167)
      ..lineTo(144, 235)
      ..lineTo(252, 167)
      ..lineTo(252, 263);
    canvas.drawPath(
      m,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 40
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) => false;
}
