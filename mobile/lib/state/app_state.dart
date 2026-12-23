import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../data/businesses.dart';
import '../data/cloud_sync.dart';
import '../data/google_account.dart';
import '../data/industries.dart';
import '../data/models.dart';
import '../data/repo.dart';
import '../data/setup.dart';
import '../ui/colors.dart';
import '../ui/l10n.dart';

/// What the app is doing right now: which business is open, who is logged in,
/// the open shift, the bill on screen.
class AppState extends ChangeNotifier {
  final BusinessRegistry registry;

  /// The user's cloud folder. Google Drive in the app; a fake one in tests.
  final CloudFolder Function() cloudFolder;
  final Future<String> Function() cloudSignIn;
  final bool cloudAvailable;
  AppState(this.registry, {CloudFolder Function()? cloudFolder, Future<String> Function()? cloudSignIn})
      : cloudFolder = cloudFolder ?? (() => GoogleDriveFolder(GoogleAccount.token)),
        cloudSignIn = cloudSignIn ?? GoogleAccount.signIn,
        cloudAvailable = cloudFolder != null || GoogleAccount.available;

  /// The Google account that backups go to, or null when not signed in.
  String? cloudEmail;
  DateTime? cloudSyncedAt;
  bool syncing = false;
  String? syncError;
  Timer? _syncTimer;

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

  /// Shows the app in [l] from now on, for every business on this phone.
  Future<void> setLang(AppLang l) async {
    appLang = l;
    notifyListeners();
    await registry.setSetting('lang', l.name);
  }

  /// Normal or dark from now on, for every business on this phone.
  Future<void> setLook(AppLook l) async {
    appLook = l;
    notifyListeners();
    await registry.setSetting('look', l.name);
  }

  /// The app's colours from now on, for every business on this phone.
  Future<void> setTheme(AppTheme t) async {
    appTheme = t;
    notifyListeners();
    await registry.setSetting('theme', t.name);
  }

  /// Opens the business used last, if there is one.
  Future<void> load() async {
    final lang = await registry.setting('lang');
    appLang = AppLang.values.where((l) => l.name == lang).firstOrNull ?? AppLang.en;
    appLook = AppLook.values.asNameMap()[await registry.setting('look')] ?? AppLook.normal;
    appTheme = AppTheme.values.asNameMap()[await registry.setting('theme')] ?? AppTheme.teal;
    cloudEmail = await registry.setting('cloud_email');
    cloudSyncedAt = DateTime.tryParse(await registry.setting('cloud_synced_at') ?? '');
    if (cloudEmail != null) unawaited(GoogleAccount.resume());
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
    String taxNo = '', String currency = 'Rs', String country = 'lk', required String ownerName, String? ownerPin, bool demo = false, BusinessRole? role, bool barcodes = true, Industry? industry, String itemsName = '',
  }) async {
    final b = await registry.add(name, type);
    final db = await registry.openDb(b);
    await setupShop(Repo(db), type: type, shopName: name, address: address, phone: phone, email: email, taxNo: taxNo,
        currency: currency, country: country, ownerName: ownerName, ownerPin: ownerPin, demo: demo, role: role, barcodes: barcodes, industry: industry, itemsName: itemsName);
    if (logo != null) await Repo(db).saveLogo(logo);
    await db.close();
    await openBusiness(b);
  }

  /// Deletes a business and all of its data from this phone.
  Future<void> deleteBusiness(BusinessEntry b) async {
    if (cloudEmail != null) {
      try {
        await _cloud.forget(b.id);
      } catch (_) {}
    }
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
    if (cloudEmail != null) {
      _syncTimer?.cancel();
      _syncTimer = Timer(const Duration(seconds: 20), () => syncNow());
    }
  }

  CloudSync get _cloud => CloudSync(registry, cloudFolder());

  /// Signs in to the user's Google account and starts saving every business there.
  /// Businesses already saved there from another phone are brought back.
  /// Returns how many businesses came back.
  Future<int> connectCloud() async {
    final email = await cloudSignIn();
    if (email != cloudEmail) await registry.clearCloudFiles();
    cloudEmail = email;
    await registry.setSetting('cloud_email', email);
    final restored = await _cloud.pullMissing();
    businesses = await registry.list();
    if (business == null && businesses.isNotEmpty) {
      await openBusiness(restored.isNotEmpty ? restored.first : businesses.first);
    }
    await syncNow();
    return restored.length;
  }

  Future<void> disconnectCloud() async {
    _syncTimer?.cancel();
    cloudEmail = null;
    cloudSyncedAt = null;
    await registry.setSetting('cloud_email', null);
    await registry.setSetting('cloud_synced_at', null);
    await registry.clearCloudFiles();
    try {
      await GoogleAccount.signOut();
    } catch (_) {}
    notifyListeners();
  }

  /// Saves every changed business to the cloud. Quietly keeps the error for the settings page.
  Future<void> syncNow() async {
    if (cloudEmail == null || syncing) return;
    syncing = true;
    notifyListeners();
    try {
      try {
        await _cloud.pushAll(open: _repo, openId: business?.id);
      } on PosException catch (e) {
        if (!e.toString().contains('401')) rethrow;
        await GoogleAccount.dropToken();
        await _cloud.pushAll(open: _repo, openId: business?.id);
      }
      cloudSyncedAt = DateTime.now();
      await registry.setSetting('cloud_synced_at', cloudSyncedAt!.toUtc().toIso8601String());
      syncError = null;
    } catch (e) {
      syncError = e.toString();
    } finally {
      syncing = false;
      notifyListeners();
    }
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
  Portal get portal => config!.portal;

  /// Opens the other portal, for a business that both supplies shops and runs a shop.
  Future<void> switchPortal(Portal p) async {
    final c = (await repo.config())!;
    if (c.lastPortal == p) return;
    c.lastPortal = p;
    await saveConfig(c);
  }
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
  final n = r == r.roundToDouble() ? r.toInt().toString() : r.toString();
  if (unit == 'each') return n;
  return measuredUnits.contains(unit) ? '${r.toStringAsFixed(3)} $unit' : '$n ${unitWord(r, unit)}';
}
