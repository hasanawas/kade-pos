import 'ui.dart';

/// The app's look in the chosen colours, normal or dark: rounded soft cards, no hard outlines.
ThemeData kadeTheme() {
  const radius12 = BorderRadius.all(Radius.circular(12));
  const radius14 = BorderRadius.all(Radius.circular(14));
  final main = appDark ? Color.lerp(brandSecondary, Colors.white, 0.15)! : brandPrimary;
  final onMain = appDark ? brandDeep : Colors.white;
  final base = ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: brandPrimary,
      brightness: appDark ? Brightness.dark : Brightness.light,
      // Main buttons and switches: navy on light pages, teal on dark ones where navy would vanish.
      primary: main,
      onPrimary: onMain,
      secondary: brandSecondary,
      onSecondary: brandPrimary,
      secondaryContainer: brandSecondary.withValues(alpha: 0.18),
      onSecondaryContainer: ink,
      tertiary: inkBlue,
      surface: cardBg,
      onSurface: ink,
      outlineVariant: hairline,
    ),
    scaffoldBackgroundColor: pageBg,
    fontFamilyFallback: const ['Noto Sans Sinhala', 'Noto Sans Tamil'],
    visualDensity: VisualDensity.standard,
  );
  return base.copyWith(
    appBarTheme: AppBarTheme(
      backgroundColor: brandPrimary,
      foregroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ).copyWith(titleTextStyle: base.textTheme.titleLarge!.copyWith(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: cardBg,
      elevation: 8,
      shadowColor: brandPrimary.withValues(alpha: 0.25),
      indicatorColor: brandSecondary.withValues(alpha: 0.18),
      surfaceTintColor: Colors.transparent,
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(color: s.contains(WidgetState.selected) ? inkNavy : inkSoft)),
      labelTextStyle: WidgetStateProperty.resolveWith((s) => base.textTheme.labelMedium!.copyWith(
            fontSize: 12,
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
            color: s.contains(WidgetState.selected) ? inkNavy : inkSoft,
          )),
    ),
    cardTheme: CardThemeData(
      color: cardBg,
      surfaceTintColor: Colors.transparent,
      elevation: 1.5,
      shadowColor: brandPrimary.withValues(alpha: 0.18),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(18))),
    ),
    listTileTheme: ListTileThemeData(iconColor: inkNavy),
    dividerTheme: DividerThemeData(color: hairline, space: 1),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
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
        foregroundColor: inkNavy,
        side: BorderSide(color: edge),
        shape: const RoundedRectangleBorder(borderRadius: radius14),
        textStyle: base.textTheme.labelLarge!.copyWith(fontWeight: FontWeight.w600),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: cardBg,
      selectedColor: brandSecondary.withValues(alpha: 0.18),
      side: BorderSide(color: hairline),
      shape: const StadiumBorder(),
      labelStyle: base.textTheme.labelLarge!.copyWith(color: ink, fontWeight: FontWeight.w500),
      checkmarkColor: inkNavy,
    ),
    tabBarTheme: TabBarThemeData(labelColor: Colors.white, unselectedLabelColor: Colors.white70, indicatorColor: brandSecondary),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: true,
      fillColor: cardBg,
      border: OutlineInputBorder(borderRadius: radius12, borderSide: BorderSide(color: edge)),
      enabledBorder: OutlineInputBorder(borderRadius: radius12, borderSide: BorderSide(color: edge)),
      focusedBorder: OutlineInputBorder(borderRadius: radius12, borderSide: BorderSide(color: brandSecondary, width: 2)),
      prefixIconColor: inkSoft,
    ),
    snackBarTheme: SnackBarThemeData(backgroundColor: appDark ? Color.lerp(brandPrimary, Colors.white, 0.14)! : brandPrimary, contentTextStyle: base.textTheme.bodyMedium!.copyWith(color: Colors.white), shape: RoundedRectangleBorder(borderRadius: radius12)),
    dialogTheme: DialogThemeData(backgroundColor: cardBg, surfaceTintColor: Colors.transparent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(22)))),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: cardBg, surfaceTintColor: Colors.transparent),
  );
}
