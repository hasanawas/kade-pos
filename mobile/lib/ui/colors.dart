import 'package:material_ui/material_ui.dart';

/// How the app looks. The names are what people read in Settings.
enum AppLook {
  normal('Normal', Icons.light_mode_outlined),
  dark('Dark', Icons.dark_mode_outlined),
  phone('Same as my phone', Icons.phone_android);

  final String label;
  final IconData icon;
  const AppLook(this.label, this.icon);
}

/// The look chosen for this phone.
AppLook appLook = AppLook.normal;

/// True when the app should be drawn in dark colours now.
bool get appDark => switch (appLook) {
      AppLook.normal => false,
      AppLook.dark => true,
      AppLook.phone => WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark,
    };

// Mudalali's own colours, chosen by Hasan: navy, teal and white. The logo and the drawings keep them in every theme.
const logoNavy = Color(0xFF15304B);
const logoTeal = Color(0xFF14B8A6);
const logoDeep = Color(0xFF0F2438);
const logoOcean = Color(0xFF1B5E70);
const logoGradient = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [logoDeep, logoNavy, logoOcean]);
const brandText = Color(0xFF172033); // text on white paper, such as a bill

/// The colours people can choose from. Each works in normal and dark.
enum AppTheme {
  teal('Teal', logoDeep, logoNavy, logoOcean, logoTeal, Color(0xFF0B5F58), Color(0xFF5EEAD4)),
  blue('Blue', Color(0xFF0A2A5E), Color(0xFF0F3D85), Color(0xFF1C6FB8), Color(0xFF4DB5F5), Color(0xFF0B57A4), Color(0xFF8CCBFF)),
  green('Green', Color(0xFF0D2E1D), Color(0xFF14452B), Color(0xFF2B7246), Color(0xFF4CC27A), Color(0xFF17643A), Color(0xFF86E5A9)),
  purple('Purple', Color(0xFF22134A), Color(0xFF35206B), Color(0xFF6440A8), Color(0xFFB095F8), Color(0xFF5B34B5), Color(0xFFCDBBFF)),
  pink('Pink', Color(0xFF4A1231), Color(0xFF6B1D45), Color(0xFFA83A6E), Color(0xFFF48BB9), Color(0xFFAB1E5E), Color(0xFFFFB3D2)),
  maroon('Maroon and gold', Color(0xFF3B0D15), Color(0xFF5C1721), Color(0xFF8C3436), Color(0xFFE8B64C), Color(0xFF7D5204), Color(0xFFF5D27F)),
  orange('Orange', Color(0xFF3E1C0B), Color(0xFF5E2C12), Color(0xFFA65321), Color(0xFFFB9A4B), Color(0xFFA5420A), Color(0xFFFFC08A)),
  black('Black and yellow', Color(0xFF111418), Color(0xFF23282F), Color(0xFF4B545F), Color(0xFFF9CC45), Color(0xFF3B4754), Color(0xFFFFDD75));

  final String label;

  /// The top of the page runs from [deep] through [primary] to [ocean]. [accent] is for the main buttons and always
  /// carries [primary] writing. [inkLight] and [inkDark] are the same colour made easy to read on light and dark cards.
  final Color deep, primary, ocean, accent, inkLight, inkDark;
  const AppTheme(this.label, this.deep, this.primary, this.ocean, this.accent, this.inkLight, this.inkDark);
}

/// The colours chosen for this phone.
AppTheme appTheme = AppTheme.teal;

Color get brandDeep => appTheme.deep;
Color get brandPrimary => appTheme.primary;
Color get brandOcean => appTheme.ocean;
Color get brandSecondary => appTheme.accent;
LinearGradient get brandGradient => LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [brandDeep, brandPrimary, brandOcean]);

Color _mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;
Color _pick(int normal, int dark) => Color(appDark ? dark : normal);

// Everything below changes with the look. Bills and invoices are paper, so they stay white and never use these.

/// Behind everything.
Color get pageBg => appDark ? _mix(const Color(0xFF0A0D12), brandPrimary, 0.25) : const Color(0xFFF5F7FA);

/// Cards, boxes to type in, pop-ups.
Color get cardBg => appDark ? _mix(const Color(0xFF191F2B), brandPrimary, 0.38) : Colors.white;

/// A sunken area, such as the track behind tabs or an empty photo.
Color get wellBg => appDark ? _mix(cardBg, Colors.white, 0.06) : const Color(0xFFE6ECF2);


/// A light wash of the theme's own colour.
Color get tint => _mix(cardBg, brandSecondary, appDark ? 0.15 : 0.12);
Color get tintEdge => _mix(cardBg, brandSecondary, appDark ? 0.32 : 0.3);

// These mean something, so they are the same in every theme: green for good, amber for careful, red for bad.
Color get goodBg => _pick(0xFFE8F4F3, 0xFF15393C);
Color get goodEdge => _pick(0xFFCFE6E3, 0xFF27555A);
Color get tintAmber => _pick(0xFFFFF7E8, 0xFF3A2F1A);
Color get tintRed => _pick(0xFFFDECEA, 0xFF44252B);

// Words and icons.
Color get ink => _pick(0xFF172033, 0xFFE9EFF6);
Color get inkNavy => appDark ? _mix(brandPrimary, Colors.white, 0.8) : brandPrimary; // headings and icons
Color get inkSoft => _pick(0xFF5B6B7E, 0xFFA5B6C8); // small text
Color get inkFaint => _pick(0xFF8DA2B5, 0xFF7F93A8); // empty places
Color get inkAccent => appDark ? appTheme.inkDark : appTheme.inkLight; // links and small icons
Color get inkGood => _pick(0xFF0B5F58, 0xFF5EEAD4);
Color get inkAmber => _pick(0xFF9A5B00, 0xFFF8C36A);
Color get inkRed => _pick(0xFFB42318, 0xFFFF9F95);
Color get inkGreen => _pick(0xFF2E7D32, 0xFF7ED992);
Color get inkBlue => _pick(0xFF1D5FC4, 0xFF8FBCFF);

// Lines.
Color get hairline => appDark ? _mix(cardBg, Colors.white, 0.1) : const Color(0xFFE1E7EE);
Color get edge => appDark ? _mix(cardBg, Colors.white, 0.22) : const Color(0xFFC9D4E0); // round buttons and boxes
Color get amberEdge => _pick(0xFFF3DDB0, 0xFF5E4C28);
Color get redEdge => _pick(0xFFF5C6C0, 0xFF6E3840);
