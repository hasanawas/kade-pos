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

// Brand colours chosen by Hasan: navy, teal and white. They are the same in both looks.
const brandPrimary = Color(0xFF15304B); // navy
const brandSecondary = Color(0xFF14B8A6); // teal
const brandText = Color(0xFF172033); // text on white paper, such as a bill
const brandAccent = Color(0xFF3B82F6); // blue

Color _pick(int normal, int dark) => Color(appDark ? dark : normal);

// Everything below changes with the look. Bills and invoices are paper, so they stay white and never use these.

/// Behind everything.
Color get pageBg => _pick(0xFFF5F7FA, 0xFF0D1621);

/// Cards, boxes to type in, pop-ups.
Color get cardBg => _pick(0xFFFFFFFF, 0xFF182636);

/// A sunken area, such as the track behind tabs or an empty photo.
Color get wellBg => _pick(0xFFE6ECF2, 0xFF223347);

Color get mint => _pick(0xFFE8F4F3, 0xFF15393C);
Color get tintAmber => _pick(0xFFFFF7E8, 0xFF3A2F1A);
Color get tintRed => _pick(0xFFFDECEA, 0xFF44252B);

// Words and icons.
Color get ink => _pick(0xFF172033, 0xFFE9EFF6);
Color get inkNavy => _pick(0xFF15304B, 0xFFC4D9ED); // headings and icons
Color get inkSoft => _pick(0xFF5B6B7E, 0xFFA5B6C8); // small text
Color get inkFaint => _pick(0xFF8DA2B5, 0xFF7F93A8); // empty places
Color get inkTeal => _pick(0xFF0B5F58, 0xFF5EEAD4);
Color get inkAmber => _pick(0xFF9A5B00, 0xFFF8C36A);
Color get inkRed => _pick(0xFFB42318, 0xFFFF9F95);
Color get inkGreen => _pick(0xFF2E7D32, 0xFF7ED992);
Color get inkBlue => _pick(0xFF1D5FC4, 0xFF8FBCFF);

// Lines.
Color get hairline => _pick(0xFFE1E7EE, 0xFF2B3D50);
Color get edge => _pick(0xFFC9D4E0, 0xFF44596F); // round buttons and boxes
Color get mintEdge => _pick(0xFFCFE6E3, 0xFF27555A);
Color get amberEdge => _pick(0xFFF3DDB0, 0xFF5E4C28);
Color get redEdge => _pick(0xFFF5C6C0, 0xFF6E3840);
