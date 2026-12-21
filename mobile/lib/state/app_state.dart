import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../data/repo.dart';

/// What the app is doing right now: who is logged in, the open shift, the bill on screen.
class AppState extends ChangeNotifier {
  final Repo repo;
  AppState(this.repo);

  ShopConfig? config;
  Staff? staff;
  Shift? shift;
  Cart cart = Cart();
  bool loaded = false;

  /// Bumped after any data change so screens reload.
  int rev = 0;

  Future<void> load() async {
    config = await repo.config();
    shift = await repo.openShift();
    loaded = true;
    notifyListeners();
  }

  void changed() {
    rev++;
    notifyListeners();
  }

  Future<void> reloadConfig() async {
    config = await repo.config();
    changed();
  }

  Future<void> saveConfig(ShopConfig c) async {
    await repo.saveConfig(c);
    await reloadConfig();
  }

  void login(Staff s) {
    staff = s;
    notifyListeners();
  }

  void logout() {
    staff = null;
    notifyListeners();
  }

  Future<void> refreshShift() async {
    shift = await repo.openShift();
    changed();
  }

  void setCart(Cart c) {
    cart = c;
    notifyListeners();
  }

  void cartChanged() => notifyListeners();

  Features get features => config!.features;
  bool get isManager => staff?.atLeast(Role.manager) ?? false;
  bool get isOwner => staff?.atLeast(Role.owner) ?? false;
  String money(int cents) => formatMoney(cents, config?.currency ?? 'Rs');
}

String formatMoney(int cents, [String symbol = 'Rs']) => '$symbol ${amount(cents)}';

String amount(int cents) {
  final neg = cents < 0;
  final s = (cents.abs() / 100).toStringAsFixed(2);
  final parts = s.split('.');
  final whole = parts[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
  return '${neg ? '-' : ''}$whole.${parts[1]}';
}

String qtyText(double q, String unit) {
  final r = round3(q);
  if (unit == 'each' || unit == 'pack') return r == r.roundToDouble() ? r.toInt().toString() : r.toString();
  return '${r.toStringAsFixed(3)} $unit';
}
