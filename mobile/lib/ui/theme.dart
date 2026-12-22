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

/// The Mudalali logo: a white moustache that reads as an M, on a navy to teal box, as on the app icon.
class BrandMark extends StatelessWidget {
  final double size;
  const BrandMark({super.key, this.size = 64});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0.1, 1], colors: [brandPrimary, brandSecondary]),
          borderRadius: BorderRadius.circular(size * 0.23),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: size * 0.3, offset: Offset(0, size * 0.08))],
        ),
        // A faint edge, so the navy top still shows on navy pages.
        foregroundDecoration: BoxDecoration(border: Border.all(color: Colors.white.withValues(alpha: 0.16)), borderRadius: BorderRadius.circular(size * 0.23)),
        child: const CustomPaint(painter: _MoustachePainter()),
      );
}

class _MoustachePainter extends CustomPainter {
  const _MoustachePainter();

  /// The right half; the left half is its mirror. Same shape as ic_launcher_foreground.xml.
  static final _half = Path()
    ..moveTo(0, -40)
    ..cubicTo(12, -92, 34, -122, 62, -122)
    ..cubicTo(106, -122, 108, -40, 130, 8)
    ..cubicTo(142, 34, 172, 32, 178, 8)
    ..cubicTo(181, -8, 172, -19, 157, -22)
    ..cubicTo(186, -38, 213, -12, 211, 26)
    ..cubicTo(207, 80, 166, 106, 126, 104)
    ..cubicTo(80, 102, 66, 42, 48, 4)
    ..cubicTo(40, -10, 24, 10, 0, 34)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 512 * 0.95;
    final paint = Paint()..color = Colors.white;
    canvas.translate(size.width / 2, size.height * 264 / 512);
    canvas.scale(k);
    canvas.drawPath(_half, paint);
    canvas.scale(-1, 1);
    canvas.drawPath(_half, paint);
    // Hides the hairline where the two halves meet.
    canvas.drawRect(const Rect.fromLTRB(-1, -36, 1, 32), paint);
  }

  @override
  bool shouldRepaint(_MoustachePainter oldDelegate) => false;
}
