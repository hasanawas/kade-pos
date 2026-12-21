// Drives the real screens end to end on an in-memory database.
// Run with SCREENSHOTS=1 and --update-goldens to save PNGs of each screen to test/screenshots/.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kade_pos/data/db.dart';
import 'package:kade_pos/data/models.dart';
import 'package:kade_pos/data/repo.dart';
import 'package:kade_pos/data/setup.dart';
import 'package:kade_pos/main.dart';
import 'package:kade_pos/state/app_state.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

final shots = Platform.environment['SCREENSHOTS'] == '1';

Future<void> loadFonts() async {
  Future<void> load(String family, List<String> paths) async {
    final l = FontLoader(family);
    for (final p in paths) {
      if (File(p).existsSync()) l.addFont(Future.value(ByteData.sublistView(File(p).readAsBytesSync())));
    }
    await l.load();
  }

  const mf = '/opt/sdk/flutter/bin/cache/artifacts/material_fonts';
  await load('Roboto', ['$mf/Roboto-Regular.ttf', '$mf/Roboto-Medium.ttf', '$mf/Roboto-Bold.ttf', '/usr/share/fonts/truetype/noto/NotoSansSinhala-Regular.ttf']);
  await load('MaterialIcons', ['$mf/MaterialIcons-Regular.otf']);
  await load('monospace', ['/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf']);
}

Future<void> settle(WidgetTester t, [int rounds = 12]) async {
  for (var i = 0; i < rounds; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await t.pump(const Duration(milliseconds: 50));
  }
}

Future<void> snap(String name) async {
  if (!shots) return;
  await expectLater(find.byType(KadePosApp), matchesGoldenFile('screenshots/$name.png'));
}

Future<AppState> boot(WidgetTester t, BusinessType type) async {
  t.view.physicalSize = const Size(1080, 2280);
  t.view.devicePixelRatio = 2.6;
  late AppState app;
  await t.runAsync(() async {
    sqfliteFfiInit();
    final db = await AppDb.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
    final repo = Repo(db);
    await setupShop(repo, type: type, shopName: type == BusinessType.restaurant ? 'Hotel Nuwara' : 'Lanka Mini Mart', address: 'Galle Road, Colombo 03', phone: '011 234 5678', ownerName: 'Owner', ownerPin: '1234', demo: true);
    app = AppState(repo);
    await app.load();
  });
  await t.pumpWidget(ChangeNotifierProvider.value(value: app, child: const KadePosApp()));
  await settle(t);
  return app;
}

Future<void> enterPin(WidgetTester t, String pin) async {
  for (final d in pin.split('')) {
    await t.tap(find.widgetWithText(OutlinedButton, d));
    await t.pump();
  }
  await t.tap(find.widgetWithText(FilledButton, 'OK'));
  await settle(t);
}

void main() {
  setUpAll(loadFonts);

  testWidgets('restaurant: table order, kitchen, pay, receipt', (t) async {
    final app = await boot(t, BusinessType.restaurant);
    await snap('01-login');
    await enterPin(t, '0000');
    expect(find.text('Takeaway'), findsWidgets);

    await t.tap(find.textContaining('Tables'));
    await settle(t);
    await snap('02-tables');
    await t.tap(find.text('Table 3'));
    await settle(t);

    await t.tap(find.text('Chicken kottu'));
    await t.pump();
    await t.tap(find.text('Chicken kottu'));
    await t.pump();
    await t.tap(find.text('Milk tea'));
    await settle(t);
    expect(app.cart.lines.length, 2);
    expect(app.cart.tableName, 'Table 3');
    await snap('03-menu');

    await t.tap(find.text('Pay  Rs 1,920.00'));
    await settle(t);
    await t.tap(find.text('Exact'));
    await settle(t, 20);
    expect(find.text('Paid'), findsOneWidget);
    await snap('04-receipt');
    expect(app.cart.isEmpty, isTrue);
  });

  testWidgets('grocery: search, weighed item, cash with change', (t) async {
    final app = await boot(t, BusinessType.grocery);
    await enterPin(t, '1234');
    await t.enterText(find.byType(TextField).first, 'samba');
    await settle(t);
    await t.tap(find.text('Samba rice'));
    await settle(t);
    await t.enterText(find.byType(TextField).last, '1.5');
    await settle(t);
    await snap('05-weigh');
    await t.tap(find.widgetWithText(FilledButton, 'Add'));
    await settle(t);
    await t.enterText(find.byType(TextField).first, 'eggs');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await settle(t);
    await t.enterText(find.byType(TextField).first, 'eggs');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await settle(t);
    expect(app.cart.lines.length, 2);
    expect(app.cart.totalCents(0), 39000 + 9000);
    await snap('06-cart');
    await t.tap(find.textContaining('Pay  '));
    await settle(t);
    await t.enterText(find.byType(TextField).first, '500');
    await settle(t);
    expect(find.text('Change: Rs 20.00'), findsOneWidget);
    await snap('07-pay');
    await t.tap(find.text('Complete sale'));
    await settle(t, 20);
    expect(find.text('Give change Rs 20.00'), findsOneWidget);
    await t.tap(find.text('New sale'));
    await settle(t);

    await t.tap(find.text('Reports'));
    await settle(t, 20);
    await snap('08-reports');
    await t.tap(find.text('More'));
    await settle(t);
    await t.tap(find.text('Settings'));
    await settle(t);
    await t.tap(find.text('Features'));
    await settle(t);
    await snap('09-features');
  });
}
