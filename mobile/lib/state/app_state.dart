import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../data/businesses.dart';
import '../data/models.dart';
import '../data/repo.dart';
import '../data/setup.dart';

/// What the app is doing right now: which business is open, who is logged in,
/// the open shift, the bill on screen.
class AppState extends ChangeNotifier {
  final BusinessRegistry registry;
  AppState(this.registry);

  Repo? _repo;
  Repo get repo => _repo!;
  BusinessEntry? business;
  List<BusinessEntry> businesses = [];

  /// True while the owner is adding another business (shows the setup page).
  bool addingBusiness = false;

  ShopConfig? config;

  /// The business logo, shown in the app and printed on invoices.
  Uint8List? logo;
  Staff? staff;
  Shift? shift;
  Cart cart = Cart();
  bool loaded = false;

  /// Bumped after any data change so screens reload.
  int rev = 0;

  /// Opens the business used last, if there is one.
  Future<void> load() async {
    businesses = await registry.list();
    final last = await registry.lastOpened();
    if (last != null) {
      await openBusiness(last);
    } else {
      loaded = true;
      notifyListeners();
    }
  }

  Future<void> openBusiness(BusinessEntry b) async {
    await _repo?.db.close();
    _repo = Repo(await registry.openDb(b));
    business = b;
    await registry.touch(b.id);
    config = await repo.config();
    logo = await repo.logo();
    shift = await repo.openShift();
    staff = await _autoLogin();
    cart = Cart();
    addingBusiness = false;
    loaded = true;
    businesses = await registry.list();
    changed();
  }

  /// Without the PIN lock the app opens straight in, as the owner.
  Future<Staff?> _autoLogin() async {
    if (config == null || config!.pinLock) return null;
    final all = await repo.staff();
    return all.where((s) => s.active && s.role == Role.owner).firstOrNull ?? all.firstOrNull;
  }

  Future<void> setLogo(Uint8List? bytes) async {
    await repo.saveLogo(bytes);
    logo = bytes;
    changed();
  }

  /// Creates a new business with its own database, and opens it.
  Future<void> createBusiness({
    Uint8List? logo,
    required BusinessType type, required String name, String address = '', String phone = '', String email = '',
    String taxNo = '', String currency = 'Rs', required String ownerName, String? ownerPin, bool demo = false,
  }) async {
    final b = await registry.add(name, type);
    final db = await registry.openDb(b);
    await setupShop(Repo(db), type: type, shopName: name, address: address, phone: phone, email: email, taxNo: taxNo,
        currency: currency, ownerName: ownerName, ownerPin: ownerPin, demo: demo);
    if (logo != null) await Repo(db).saveLogo(logo);
    await db.close();
    await openBusiness(b);
  }

  /// Deletes a business and all of its data from this phone.
  Future<void> deleteBusiness(BusinessEntry b) async {
    if (business?.id == b.id) {
      await _repo?.db.close();
      _repo = null;
      business = null;
      config = null;
      staff = null;
    }
    await registry.remove(b);
    businesses = await registry.list();
    if (business == null) {
      if (businesses.isNotEmpty) {
        await openBusiness(businesses.first);
        return;
      }
    }
    changed();
  }

  /// Reloads the open business, after a restore from backup.
  Future<void> reopen() async {
    final b = business!;
    await openBusiness(b);
    final c = config;
    if (c != null && (c.shopName != b.name || c.type != b.type)) await saveConfig(c);
  }

  Future<void> markBackedUp() async {
    final c = (await repo.config())!;
    c.lastBackupAt = DateTime.now().toUtc().toIso8601String();
    await repo.saveConfig(c);
    await reloadConfig();
  }

  void startAddingBusiness(bool on) {
    addingBusiness = on;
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
    if (business != null) {
      await registry.update(business!.id, name: c.shopName, type: c.type);
      businesses = await registry.list();
      business = businesses.firstWhere((b) => b.id == business!.id);
    }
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
