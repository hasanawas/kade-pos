// Drives the real screens end to end on an in-memory database.
// Run with SCREENSHOTS=1 and --update-goldens to save PNGs of each screen to test/screenshots/.
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kade_pos/data/businesses.dart';
import 'package:kade_pos/data/industries.dart';
import 'package:kade_pos/data/models.dart';
import 'package:kade_pos/data/pictures.dart';
import 'package:kade_pos/data/repo.dart';
import 'package:kade_pos/main.dart';
import 'package:kade_pos/ui/colors.dart';
import 'package:kade_pos/ui/businesses_screen.dart';
import 'package:kade_pos/ui/expenses_screen.dart';
import 'package:kade_pos/ui/item_picker.dart';
import 'package:kade_pos/ui/picture_gallery.dart';
import 'package:kade_pos/ui/accounts_screen.dart';
import 'package:kade_pos/ui/products_screen.dart';
import 'package:kade_pos/ui/starter_list.dart';
import 'package:kade_pos/ui/l10n.dart';
import 'package:kade_pos/ui/settings_screen.dart';
import 'package:kade_pos/ui/stats_screen.dart';
import 'package:kade_pos/ui/bill_slip.dart';
import 'package:kade_pos/ui/brand.dart';
import 'package:kade_pos/ui/design_screen.dart';
import 'package:kade_pos/ui/invoice_pdf.dart';
import 'package:kade_pos/ui/invoices_screen.dart';
import 'package:kade_pos/state/app_state.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

final shots = Platform.environment['SCREENSHOTS'] == '1';

/// DARK=1 runs every page in dark mode, with its own pictures.
final dark = Platform.environment['DARK'] == '1';

/// THEME=pink runs every page in those colours, with its own pictures.
final inTheme = Platform.environment['THEME'];

Future<void> loadFonts() async {
  Future<void> load(String family, List<String> paths) async {
    final l = FontLoader(family);
    for (final p in paths) {
      if (File(p).existsSync()) l.addFont(Future.value(ByteData.sublistView(File(p).readAsBytesSync())));
    }
    await l.load();
  }

  final mf = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  await load('Roboto', ['$mf/Roboto-Regular.ttf', '$mf/Roboto-Medium.ttf', '$mf/Roboto-Bold.ttf']);
  for (final l in ['Sinhala', 'Tamil']) {
    await load('Noto Sans $l', ['/usr/share/fonts/truetype/noto/NotoSans$l-Regular.ttf', '/usr/share/fonts/truetype/noto/NotoSans$l-Bold.ttf']);
  }
  await load('MaterialIcons', ['$mf/MaterialIcons-Regular.otf']);
  await load('Outfit', ['assets/fonts/Outfit-Bold.ttf']);
  await load('monospace', ['/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf']);
}

Future<void> settle(WidgetTester t, [int rounds = 12]) async {
  for (var i = 0; i < rounds; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await t.pump(const Duration(milliseconds: 50));
  }
}

/// Scrolls the page until [f] is really on screen, then taps it.
Future<void> tapVisible(WidgetTester t, Finder f, {Finder? within}) async {
  await t.scrollUntilVisible(f, 300, scrollable: within == null ? find.byType(Scrollable).first : find.descendant(of: within, matching: find.byType(Scrollable)).first);
  await t.ensureVisible(f);
  await settle(t, 24);
  await t.tap(f);
}

Future<void> snap(String name) async {
  if (!shots) return;
  await expectLater(find.byType(KadePosApp), matchesGoldenFile('screenshots/${inTheme == null ? '' : '$inTheme-'}${dark ? 'dark-' : ''}$name.png'));
}

Future<AppState> boot(WidgetTester t, BusinessType? type, {bool pin = false, BusinessRole? role}) async {
  t.view.physicalSize = const Size(1080, 2280);
  t.view.devicePixelRatio = 2.6;
  late AppState app;
  await t.runAsync(() async {
    sqfliteFfiInit();
    final dir = Directory.systemTemp.createTempSync('kade_ui');
    addTearDown(() => dir.deleteSync(recursive: true));
    app = AppState(await BusinessRegistry.open(factory: databaseFactoryFfi, dir: dir.path));
    await app.load();
    if (dark) appLook = AppLook.dark;
    if (inTheme != null) appTheme = AppTheme.values.byName(inTheme!);
    if (type != null) {
      await app.createBusiness(
        type: type, name: switch (type) { BusinessType.restaurant => 'Hotel Nuwara', BusinessType.manufacturer => 'Ceylon Snacks', BusinessType.home => 'Sithara Cakes', _ => 'Lanka Mini Mart' }, address: 'Galle Road, Colombo 03',
        phone: '011 234 5678', ownerName: 'Owner', ownerPin: pin ? '1234' : null, demo: true, role: role,
      );
    }
  });
  await t.pumpWidget(ChangeNotifierProvider.value(value: app, child: const KadePosApp()));
  await settle(t);
  return app;
}

/// The first pages: who they are, then the industry. The name page is next.
Future<void> pickKind(WidgetTester t, String role, String industry) async {
  await tapVisible(t, find.text(role));
  await settle(t);
  await tapVisible(t, find.text(industry));
  await settle(t);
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

  // There is no camera in tests: the scan page opens and codes are typed.
  setUp(() {
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const base = 'dev.steenbakker.mobile_scanner/scanner';
    m.setMockMethodCallHandler(const MethodChannel('$base/method'), (c) async => switch (c.method) { 'state' => 2, 'request' => false, _ => null });
    for (final e in ['event', 'deviceOrientation']) {
      m.setMockMethodCallHandler(MethodChannel('$base/$e'), (_) async => null);
    }
  });

  testWidgets('restaurant: table order, kitchen, pay, receipt', (t) async {
    final app = await boot(t, BusinessType.restaurant, pin: true);
    await snap('01-login');
    // Tables and kitchen tickets are switched on by hotels that need them.
    await t.runAsync(() => app.saveConfig(app.config!..features.tables = true..features.kitchenTickets = true..features.credit = false));
    await enterPin(t, '0000');
    // A hotel sees its bills and the bottles it counts. Cooked food is not counted.
    expect(find.text('Items you have'), findsOneWidget);
    expect(find.text('Ginger beer (bottle)', skipOffstage: false), findsOneWidget);
    await snap('02a-hotel-home');
    await t.tap(find.widgetWithText(NavigationDestination, 'New bill'));
    await settle(t);
    expect(find.text('Takeaway'), findsWidgets);

    await t.tap(find.textContaining('Tables'));
    await settle(t);
    await snap('02-tables');
    t.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await settle(t, 3);
    expect(t.takeException(), isNull, reason: 'the tables page must fit large letters');
    t.platformDispatcher.clearTextScaleFactorTestValue();
    await settle(t, 3);
    await t.tap(find.text('Table 3'));
    await settle(t);

    await t.tap(find.text('Chicken kottu'));
    await t.pump();
    await t.tap(find.text('Chicken kottu'));
    await t.pump();
    await tapVisible(t, find.text('Milk tea'), within: find.byType(GridView));
    await settle(t);
    expect(app.cart.lines.length, 2);
    expect(app.cart.tableName, 'Table 3');
    await snap('03-menu');

    expect(find.text('Rs 1,920.00'), findsOneWidget);
    await t.tap(find.text('Card or other'));
    await settle(t);
    await t.tap(find.text('Exact'));
    await settle(t, 20);
    expect(find.text('Paid'), findsOneWidget);
    await snap('04-receipt');
    expect(app.cart.isEmpty, isTrue);
  });

  testWidgets('grocery: search, weighed item, cash with change', (t) async {
    // No PIN lock: the app opens straight on Home.
    final app = await boot(t, BusinessType.grocery);
    expect(find.textContaining('Sales today'), findsOneWidget);
    for (final b in ['New bill', 'Credit book', 'Items', 'Send bill', 'Your money', 'Money received', 'Customers owe you']) {
      expect(find.text(b, skipOffstage: false), findsOneWidget, reason: b);
    }
    await snap('00-home');

    // Two items from the list, and two things that are not in it, a percentage off, paid cash.
    Future<void> other(String price, String n, {String name = ''}) async {
      await tapVisible(t, find.text('Something not in the list'), within: find.byType(GridView));
      await settle(t);
      await t.enterText(find.widgetWithText(TextField, 'What is it? (optional)'), name);
      await t.enterText(find.widgetWithText(TextField, 'Price'), price);
      await t.enterText(find.widgetWithText(TextField, 'How many'), n);
      await settle(t);
      if (name.isNotEmpty) await snap('50-other-item');
      await t.tap(find.widgetWithText(FilledButton, 'Add'));
      await settle(t);
    }

    await t.tap(find.text('New bill'));
    await settle(t);
    await snap('52-pick-items');
    for (final item in ['Bread loaf', 'Coconut', 'Coconut']) {
      await t.tap(find.text(item));
      await settle(t);
    }
    // Plus and minus on the item itself.
    Finder on(String item, IconData icon) => find.descendant(of: find.ancestor(of: find.text(item), matching: find.byType(InkWell)).first, matching: find.byIcon(icon));
    await t.tap(on('Coconut', Icons.add));
    await settle(t);
    expect(app.cart.totalCents(0), 15000 + 3 * 14000);
    await t.tap(on('Coconut', Icons.remove));
    await settle(t);
    await snap('51-plus-minus');
    await other('55', '3', name: 'Ice cream');
    await other('100', '1');
    await snap('51-new-bill');
    await t.tap(find.text('This bill (7)'));
    await settle(t);
    expect(find.text('Rs 695.00'), findsOneWidget, reason: '150 + 2 × 140 + 3 × 55 + 100');
    await t.tap(find.text('Discount'));
    await settle(t);
    await t.tap(find.text('%'));
    await settle(t);
    await t.enterText(find.byType(TextField).last, '10');
    await settle(t);
    await t.tap(find.text('Apply'));
    await settle(t);
    await snap('51-this-bill');
    expect(find.text('Rs 625.50'), findsOneWidget, reason: '695 less 10%');
    await t.tap(find.text('Paid cash'));
    await settle(t, 20);
    expect(find.text('Paid'), findsOneWidget);
    await t.tap(find.text('New sale'));
    await settle(t, 20);

    // Two more customers at once: each has a bill, and the others wait.
    await t.tap(find.text('Bread loaf'));
    await settle(t);
    await t.tap(find.text('Another bill'));
    await settle(t, 20);
    expect(app.cart.isEmpty, isTrue);
    await t.tap(find.text('Coconut'));
    await settle(t);
    await t.tap(find.text('Another bill'));
    await settle(t, 20);
    expect(find.text('Bill 3'), findsOneWidget);
    await snap('52-many-bills');
    await t.tap(find.textContaining('Bill 1 · '));
    await settle(t, 20);
    expect(app.cart.lines.single.name, 'Bread loaf');
    await t.tap(find.textContaining('Bill 2 · '));
    await settle(t, 20);
    expect(app.cart.lines.single.name, 'Coconut');
    expect((await t.runAsync(() => app.repo.openOrders()))!.length, 2);
    await t.tap(find.text('Paid cash'));
    await settle(t, 20);
    await t.tap(find.text('New sale'));
    await settle(t, 20);
    expect(find.textContaining('Bill 2 · '), findsNothing, reason: 'paid, so it is closed');
    await t.tap(find.textContaining('Bill 1 · '));
    await settle(t, 20);
    await t.tap(find.byTooltip('More choices'));
    await settle(t);
    await t.tap(find.text('Clear this bill'));
    await settle(t);
    await t.tap(find.widgetWithText(FilledButton, 'Clear'));
    await settle(t, 20);
    expect((await t.runAsync(() => app.repo.openOrders()))!, isEmpty);
    await t.tap(find.text('Items'));
    await settle(t);

    // On credit asks who, then goes in the credit book.
    await other('500', '1');
    await t.tap(find.text('On credit'));
    await settle(t);
    await t.tap(find.text('Mrs. Perera'));
    await settle(t, 20);
    expect(find.text('Paid'), findsOneWidget);
    await t.tap(find.text('New sale'));
    await settle(t, 20);
    final latest = (await t.runAsync(() => app.repo.recentBills()))!;
    expect((latest[0].party, latest[0].status, latest[0].totalCents), ('Mrs. Perera', 'On credit', 50000));
    expect((latest[1].status, latest[1].totalCents), ('Paid', 14000));
    expect((latest[2].status, latest[2].totalCents), ('Paid', 62550));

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
    await t.tap(find.byTooltip('More choices'));
    await settle(t);
    await t.tap(find.text('Card, cheque or work out change'));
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

    await t.pageBack();
    await settle(t, 20);
    await snap('53-home-after');
    await t.scrollUntilVisible(find.text('See stats'), 200, scrollable: find.byType(Scrollable).first);
    await settle(t);
    await t.tap(find.text('See stats'));
    await settle(t, 24);
    await snap('54-stats');
    await t.scrollUntilVisible(find.text('What earns you the most'), 300, scrollable: find.byType(Scrollable).last);
    await settle(t);
    await snap('55-stats-more');
    await t.pageBack();
    await settle(t);
    await t.tap(find.widgetWithText(NavigationDestination, 'Bills'));
    await settle(t, 20);
    await snap('56-bills');
    await t.tap(find.widgetWithText(NavigationDestination, 'Credit'));
    await settle(t, 20);
    expect(find.text('Credit book'), findsWidgets);
    await snap('57-credit');

    await t.tap(find.widgetWithText(NavigationDestination, 'More'));
    await settle(t);
    await snap('34-more');
    await t.enterText(find.byType(TextField).last, 'refund');
    await settle(t);
    expect(find.text('Old bills, returns'), findsOneWidget);
    expect(find.text('Expenses'), findsNothing);
    await t.enterText(find.byType(TextField).last, '');
    await settle(t);
    await tapVisible(t, find.text('Money report'));
    await settle(t, 20);
    expect(find.text('Money in and out'), findsOneWidget);
    await snap('08-accounts');
    await t.tap(find.text('Owed'));
    await settle(t, 20);
    await snap('08a-owed');
    await t.pageBack();
    await settle(t);
    await tapVisible(t, find.text('Settings'));
    await settle(t);
    await t.tap(find.text('Features'));
    await settle(t);
    await snap('09-features');
    await t.pageBack();
    await settle(t);
    await tapVisible(t, find.text('About Mudalali'));
    await settle(t);
    expect(find.text(brandCaption), findsOneWidget);
    await snap('32-about');
  });

  testWidgets('first run: business details, invoice, payment, second business', (t) async {
    final app = await boot(t, null);
    expect(find.text('MUDALALI'), findsOneWidget);
    expect(find.text(brandCaption), findsOneWidget);
    await snap('10-setup');
    expect(find.byType(TextField), findsNothing, reason: 'one question first');
    for (final k in ['Shop owner', 'Supplier', 'Both']) {
      expect(find.text(k), findsOneWidget);
    }
    await pickKind(t, 'Shop owner', 'Something else');
    await snap('10a-name');
    expect(find.widgetWithText(TextField, 'Phone'), findsNothing, reason: 'only the name to start');
    await t.enterText(find.widgetWithText(TextField, 'Business name'), 'Perera Hardware');
    await tapVisible(t, find.text('Start'));
    await settle(t, 20);
    expect(app.config!.shopName, 'Perera Hardware');
    expect(app.staff, isNotNull, reason: 'no PIN: opens straight in');
    expect(find.text('Get started'), findsOneWidget);
    await snap('10b-home-new');

    await t.tap(find.widgetWithText(NavigationDestination, 'Bills'));
    await settle(t);
    await t.tap(find.text('Invoices'));
    await settle(t);
    await t.tap(find.text('New'));
    await settle(t);
    await snap('11a-new-doc');
    await t.tap(find.widgetWithText(ListTile, 'Invoice'));
    await settle(t);
    await t.enterText(find.widgetWithText(TextField, 'Customer or shop name *'), 'Green Leaf Hotel');
    await t.tap(find.text('Type something else'));
    await settle(t);
    await t.enterText(find.widgetWithText(TextField, 'What is it?'), 'Plumbing work, 2 bathrooms');
    await t.enterText(find.widgetWithText(TextField, 'How many'), '2');
    await t.enterText(find.widgetWithText(TextField, 'Price each'), '7500');
    await t.tap(find.widgetWithText(FilledButton, 'OK'));
    await settle(t);
    await snap('11-invoice-edit');
    await tapVisible(t, find.text('More options'));
    await settle(t);
    await t.enterText(find.widgetWithText(TextField, 'Address'), 'No. 12, Main Street, Kandy');
    await t.enterText(find.widgetWithText(TextField, 'VAT / tax %'), '18');
    await settle(t);
    await snap('11b-invoice-more');
    await t.tap(find.widgetWithText(OutlinedButton, 'Save'));
    await settle(t, 20);
    expect(find.text('INV-0001'), findsOneWidget);
    expect(find.text('Unpaid'), findsOneWidget);
    await snap('12-invoice');

    await t.tap(find.textContaining('Record payment'));
    await settle(t);
    await t.enterText(find.widgetWithText(TextField, 'Amount received'), '10000');
    await t.tap(find.widgetWithText(FilledButton, 'Save'));
    await settle(t, 20);
    expect(find.text('Part paid'), findsOneWidget);
    final inv = (await t.runAsync(() => app.repo.invoices()))!.single;
    expect(inv.totalCents, 1770000);
    expect(inv.paidCents, 1000000);

    await t.tap(find.text('Send / print'));
    await settle(t);
    await snap('12a-send');
    await t.tapAt(const Offset(20, 40));
    await settle(t);

    // The PDF builds.
    final doc = (await t.runAsync(() async => invoicePdf(app.config!, await loadInvoiceDoc(app, inv))))!;
    expect(doc.length, greaterThan(1000));
    if (shots) {
      File('test/screenshots/invoice-modern.pdf').writeAsBytesSync(doc);
      for (final tpl in ['classic', 'side', 'elegant', 'simple']) {
        app.config!.style.template = tpl;
        File('test/screenshots/invoice-$tpl.pdf').writeAsBytesSync((await t.runAsync(() async => invoicePdf(app.config!, await loadInvoiceDoc(app, inv))))!);
      }
      app.config!.style.template = 'modern';
    }

    // Paid in full: the same invoice gets a PAID stamp.
    await t.runAsync(() => app.repo.addInvoicePayment(inv.id, method: 'cheque', amountCents: 770000, note: 'Cheque 004512 · BOC', staffId: app.staff!.id));
    final paid = (await t.runAsync(() => app.repo.invoices()))!.single;
    expect(paid.status, 'Paid');
    final paidPdf = (await t.runAsync(() async => invoicePdf(app.config!, await loadInvoiceDoc(app, paid), logo: app.logo)))!;
    expect(paidPdf.length, greaterThan(1000));
    if (shots) File('test/screenshots/invoice-paid.pdf').writeAsBytesSync(paidPdf);

    await t.pageBack();
    await settle(t);
    await snap('13-invoices');

    // Invoice settings.
    await t.tap(find.text('More'));
    await settle(t);
    await tapVisible(t, find.text('Settings'));
    await settle(t);
    await t.tap(find.text('Invoices and other bills').last);
    await settle(t);
    await snap('15-invoice-settings');
    await t.pageBack();
    await settle(t);
    await t.pageBack();
    await settle(t);

    // Add a second business and switch between them.
    await t.tap(find.widgetWithText(NavigationDestination, 'Home'));
    await settle(t);
    await t.tap(find.byTooltip('Switch business'));
    await settle(t);
    await t.tap(find.text('Add a business'));
    await settle(t);
    await snap('14b-add-business');
    await pickKind(t, 'Shop owner', 'Salon');
    await t.enterText(find.widgetWithText(TextField, 'Business name'), 'Nimal Salon');
    await settle(t, 20);
    await tapVisible(t, find.text('Create business'));
    await settle(t, 20);
    expect(app.config!.shopName, 'Nimal Salon');
    expect(app.businesses.length, 2);
    await t.tap(find.text('More'));
    await settle(t);
    await t.tap(find.byTooltip('Switch business'));
    await settle(t);
    await snap('14-businesses');
    await t.tap(find.text('Perera Hardware'));
    await settle(t, 20);
    expect(app.config!.shopName, 'Perera Hardware');

    // Deleting needs the name, then a second yes.
    Navigator.of(t.element(find.byType(Scaffold).first)).push(MaterialPageRoute(builder: (_) => const BusinessesScreen(manage: true)));
    await settle(t);
    Future<void> askDelete() async {
      await t.tap(find.descendant(of: find.widgetWithText(ListTile, 'Nimal Salon'), matching: find.byTooltip('Delete')));
      await settle(t);
    }

    await askDelete();
    final del = find.widgetWithText(FilledButton, 'Delete');
    expect(t.widget<FilledButton>(del).onPressed, isNull);
    await t.tap(find.text('Copy name'));
    await settle(t);
    await snap('15a-delete-name');
    await t.tap(del);
    await settle(t);
    await snap('15b-delete-sure');
    await t.tap(find.text('Cancel'));
    await settle(t);
    expect(app.businesses.length, 2);
    await askDelete();
    await t.enterText(find.byType(TextField), 'nimal salon');
    await settle(t);
    await t.tap(del);
    await settle(t);
    await t.tap(find.text('Yes, delete'));
    await settle(t, 20);
    expect(app.businesses.map((b) => b.name), ['Perera Hardware']);
  });

  testWidgets('supplier: dashboard, production, shops, order to invoice', (t) async {
    final app = await boot(t, BusinessType.manufacturer);
    expect(find.text('To deliver'), findsWidgets);
    expect(find.text('2 orders'), findsOneWidget);
    expect(find.text('New bill'), findsNothing, reason: 'no shop counter unless switched on');
    await snap('20-supplier-home');
    await t.scrollUntilVisible(find.text('See stats'), 200, scrollable: find.byType(Scrollable).first);
    await settle(t);
    await t.tap(find.text('See stats'));
    await settle(t, 24);
    await t.scrollUntilVisible(find.text('How long they have owed you'), 300, scrollable: find.byType(Scrollable).last);
    await settle(t);
    await snap('21-supplier-stats');
    await t.pageBack();
    await settle(t);

    await t.tap(find.text('More'));
    await settle(t);
    await tapVisible(t, find.text('Make products'));
    await settle(t, 20);
    expect(find.textContaining('Cream crackers 190g'), findsWidgets);
    await snap('22-production');
    await t.tap(find.text('I made some'));
    await settle(t, 20);
    await t.tap(find.byType(DropdownButtonFormField<String>));
    await settle(t);
    await t.tap(find.text('Coconut cookies 200g').last);
    await settle(t, 20);
    await t.enterText(find.widgetWithText(TextField, 'How many'), '1200');
    await settle(t);
    expect(find.text('Materials this uses'), findsOneWidget);
    expect(find.textContaining('not enough'), findsWidgets, reason: 'only 22 L of coconut oil left');
    await snap('23-produce');
    await t.pageBack();
    await settle(t);
    await t.pageBack();
    await settle(t);

    await t.tap(find.widgetWithText(NavigationDestination, 'Shops'));
    await settle(t, 20);
    await t.scrollUntilVisible(find.widgetWithText(FilterChip, 'Kandy'), 120,
        scrollable: find.ancestor(of: find.text('Owes money'), matching: find.byType(Scrollable)).first);
    await settle(t);
    await t.tap(find.widgetWithText(FilterChip, 'Kandy'));
    await settle(t);
    expect(find.text('Kandy Super'), findsOneWidget);
    expect(find.text('Lanka Mini Mart'), findsNothing);
    await snap('24-shops');

    await t.tap(find.widgetWithText(NavigationDestination, 'Orders'));
    await settle(t, 20);
    expect(find.text('Orders from shops'), findsOneWidget);
    await t.tap(find.text('Kandy Super'));
    await settle(t, 20);
    await snap('25-order');
    await t.tap(find.text('Delivered: make invoice'));
    await settle(t, 20);
    expect(find.text('INV-0008'), findsOneWidget);
    expect((await t.runAsync(() => app.repo.ordersToDeliver()))!.length, 1);
  });

  testWidgets('both: supplier portal and shop portal, switch between them', (t) async {
    final app = await boot(t, BusinessType.grocery, role: BusinessRole.both);
    expect(app.config!.role, BusinessRole.both);
    expect(find.byType(SegmentedButton<Portal>), findsOneWidget);
    expect(find.widgetWithText(NavigationDestination, 'Orders'), findsOneWidget);
    expect(find.widgetWithText(NavigationDestination, 'Credit'), findsNothing);
    // The money for the month is open; Today shows the day's. The lines add up to the profit.
    for (final (tab, range) in [('This month', Period.thisMonth.range), ('Today', Period.today.range)]) {
      await tapVisible(t, find.text(tab));
      await settle(t);
      final a = (await t.runAsync(() => app.repo.accounts(range.$1, range.$2)))!;
      expect(a.income + a.vat - a.vat - a.cogs - a.expenseTotal, a.netProfit);
      expect(find.text(app.money(a.netProfit.abs())), findsWidgets, reason: tab);
      expect(find.text(app.money(a.inTotal)), findsWidgets, reason: tab);
      expect(find.text(app.money(a.toCollect)), findsWidgets, reason: tab);
    }
    await snap('26-both-supplier');
    await t.scrollUntilVisible(find.text('2 orders'), 200, scrollable: find.byType(Scrollable).first);
    await t.scrollUntilVisible(find.text('My shop'), -200, scrollable: find.byType(Scrollable).first);
    await settle(t);

    await t.tap(find.text('My shop'));
    await settle(t, 20);
    expect(app.portal, Portal.shop);
    expect(find.widgetWithText(NavigationDestination, 'Credit'), findsOneWidget);
    expect(find.widgetWithText(NavigationDestination, 'Orders'), findsNothing);
    expect(find.text('2 orders'), findsNothing);
    await snap('27-both-shop');

    await t.tap(find.widgetWithText(NavigationDestination, 'More'));
    await settle(t);
    expect(find.text("Supplier's bill file", skipOffstage: false), findsOneWidget);
    await t.tap(find.text('Supplier'));
    await settle(t, 20);
    expect(app.portal, Portal.supplier);
    expect(find.text('Make products', skipOffstage: false), findsOneWidget, reason: 'switching keeps you on More');
    await t.tap(find.text('My shop'));
    await settle(t, 20);
    expect(app.portal, Portal.shop);
    expect(find.text('Old bills, returns'), findsOneWidget, reason: 'still on More, now the shop list');
  });

  testWidgets('shop: every bill type, full customer form, WhatsApp reminder', (t) async {
    final app = await boot(t, BusinessType.grocery);
    await t.tap(find.text('Send bill'));
    await settle(t);
    await snap('58-send-bill');
    await t.tap(find.text('Other bill types'));
    await settle(t);
    for (final k in ['Invoice', 'Cash receipt', 'Quotation', 'Proforma invoice', 'Delivery note', 'Credit note']) {
      expect(find.text(k), findsWidgets, reason: k);
    }
    await snap('28-bill-types');
    await t.tap(find.text('Proforma invoice'));
    await settle(t, 20);
    expect(app.config!.docKinds, contains(InvoiceKind.proforma), reason: 'switched on when first used');
    await t.pageBack();
    await settle(t);

    await t.tap(find.widgetWithText(NavigationDestination, 'Credit'));
    await settle(t, 20);
    await t.tap(find.byType(FloatingActionButton));
    await settle(t, 20);
    await t.enterText(find.widgetWithText(TextField, 'Name *'), 'Hotel Blue Lagoon');
    await t.enterText(find.widgetWithText(TextField, 'Phone / WhatsApp'), '077 555 1212');
    await t.enterText(find.widgetWithText(TextField, 'VAT / BR number (if a business)'), 'PV 4455');
    await t.enterText(find.widgetWithText(TextField, 'Days to pay'), '45');
    await settle(t);
    await snap('29-customer-form');
    await t.tap(find.text('Save'));
    await settle(t, 20);
    final c = (await t.runAsync(() => app.repo.customers()))!.firstWhere((x) => x.name == 'Hotel Blue Lagoon');
    expect(c.taxNo, 'PV 4455');
    expect(c.payDays, 45);
  });

  /// Types a barcode on the scan page, as there is no camera in tests.
  Future<void> typeCode(WidgetTester t, String code) async {
    await t.tap(find.text('Type number'));
    await settle(t);
    await t.enterText(find.byType(TextField).last, code);
    await t.tap(find.widgetWithText(FilledButton, 'OK'));
    await settle(t, 20);
  }

  testWidgets('scan: new item, add stock, sell, order', (t) async {
    final app = await boot(t, BusinessType.grocery, role: BusinessRole.both);
    await t.tap(find.text('My shop'));
    await settle(t, 20);

    // A barcode the shop does not know yet: add the item with the barcode filled in.
    await t.tap(find.widgetWithText(NavigationDestination, 'Scan'));
    await settle(t);
    await snap('35-scan');
    await typeCode(t, '479000000001');
    expect(find.text('This item is new'), findsOneWidget);
    await t.tap(find.text('Add item'));
    await settle(t, 20);
    expect(find.widgetWithText(TextField, '479000000001'), findsOneWidget);
    await t.enterText(find.widgetWithText(TextField, 'Name *'), 'Ginger beer 400ml');
    await t.enterText(find.widgetWithText(TextField, 'Selling price *'), '180');
    await t.enterText(find.widgetWithText(TextField, 'Price for shops'), '150');
    await t.enterText(find.widgetWithText(TextField, 'How many do you have now?'), '10');
    await settle(t);
    await snap('36-item-form');
    await tapVisible(t, find.text('Save'));
    await settle(t, 20);
    expect(find.text('Rs 180.00  ·  10 left'), findsOneWidget);
    await snap('37-scan-choices');

    // More of it came in, then straight back to the camera.
    await t.tap(find.text('Add stock'));
    await settle(t);
    await t.enterText(find.byType(TextField).last, '24');
    await t.tap(find.widgetWithText(FilledButton, 'OK'));
    await settle(t, 20);
    final p = (await t.runAsync(() => app.repo.productByBarcode('479000000001')))!;
    expect((await t.runAsync(() => app.repo.stockLevels()))![p.id], 34);
    await typeCode(t, '479000000001');
    await t.tap(find.text('Sell it'));
    await settle(t, 20);
    expect(app.cart.lines.single.name, 'Ginger beer 400ml');

    // On a new bill the camera stays open and each scan goes on the bill.
    await t.tap(find.text('Scan').last);
    await settle(t);
    await typeCode(t, '479000000001');
    await typeCode(t, '479000000001');
    await snap('38-scan-to-bill');
    await t.tap(find.text('Done'));
    await settle(t, 20);
    expect(app.cart.lines.single.qty, 3);

    // As a supplier, a scan can start an order at the shop price.
    app.setCart(Cart());
    await settle(t);
    await t.pageBack();
    await settle(t, 20);
    await t.tap(find.widgetWithText(NavigationDestination, 'More'));
    await settle(t);
    await t.tap(find.text('Supplier'));
    await settle(t, 20);
    await t.tap(find.widgetWithText(NavigationDestination, 'Scan'));
    await settle(t);
    await typeCode(t, '479000000001');
    await t.tap(find.text('New order'));
    await settle(t, 20);
    expect(find.text('150.00 each'), findsOneWidget);
    await t.tap(find.byTooltip('More'));
    await settle(t);
    expect(find.text('Rs 300.00'), findsOneWidget);
    await t.tap(find.text('Scan').last);
    await settle(t);
    await typeCode(t, '479000000001');
    await t.tap(find.text('Done'));
    await settle(t);
    expect(find.text('Rs 450.00'), findsOneWidget);
    await t.tap(find.text('Choose items'));
    await settle(t, 20);
    await t.tap(find.byType(ListTile).at(0));
    await settle(t);
    await t.tap(find.byType(ListTile).at(1));
    await settle(t);
    await snap('41-choose-items');
    await t.tap(find.textContaining('Done: 2 items'));
    await settle(t);
    await snap('40-order-edit');
    expect(find.byType(QtyStepper, skipOffstage: false), findsNWidgets(3));
  });

  testWidgets('items: list and the way to add one', (t) async {
    await boot(t, BusinessType.manufacturer);
    await t.tap(find.widgetWithText(NavigationDestination, 'More'));
    await settle(t);
    await t.tap(find.text('Products'));
    await settle(t, 20);
    expect(find.textContaining('left'), findsWidgets);
    await snap('42-items');
  });

  testWidgets('shop: stock alerts warn ahead and can be customized', (t) async {
    final app = await boot(t, BusinessType.grocery);
    await t.tap(find.widgetWithText(NavigationDestination, 'More'));
    await settle(t);
    await tapVisible(t, find.text('Items left'));
    await settle(t, 20);
    expect(find.text('Buy soon'), findsWidgets);
    await snap('30-stock-alerts');
    await t.tap(find.byTooltip('Low item warnings'));
    await settle(t);
    await t.tap(find.text('Days ahead to warn'));
    await settle(t);
    await t.enterText(find.byType(TextField).last, '14');
    await t.tap(find.text('OK'));
    await settle(t, 20);
    expect(app.config!.planDays, 14);
    await t.tap(find.text('Warn when this many are left (new items)'));
    await settle(t);
    await t.enterText(find.byType(TextField).last, '25');
    await t.tap(find.text('OK'));
    await settle(t, 20);
    expect(app.config!.lowStockDefault, 25);
    await snap('31-stock-alert-settings');
    await t.tap(find.text('Set the warning for many items'));
    await settle(t, 20);
    await t.tap(find.text('All items'));
    await settle(t);
    await t.enterText(find.byType(TextField).last, '5');
    await t.tap(find.text('OK'));
    await settle(t, 20);
    final ps = (await t.runAsync(() => app.repo.products()))!.where((p) => p.trackStock);
    expect(ps.every((p) => p.reorderLevel == 5), isTrue);

    // Tap an item: more came in, then a fresh count.
    Navigator.of(t.element(find.text('Low item warnings'))).pop();
    await settle(t, 20);
    final chilli = ps.firstWhere((p) => p.name == 'Green chillies');
    Future<double> left() async => (await t.runAsync(() => app.repo.stockLevels()))![chilli.id]!;
    Future<void> change(String what, String n) async {
      await tapVisible(t, find.text('Green chillies'));
      await settle(t);
      await t.tap(find.text(what));
      await settle(t);
      await t.enterText(find.byType(TextField).last, n);
      await t.tap(find.text('OK'));
      await settle(t, 20);
    }

    final before = await left();
    await change('More came in', '5');
    expect(await left(), closeTo(before + 5, 0.001));
    await change('I counted them', '9');
    expect(await left(), closeTo(9, 0.001));
  });

  testWidgets('first run: pick supplier', (t) async {
    final app = await boot(t, null);
    await t.tap(find.text('Shop owner'));
    await settle(t);
    await snap('02-industry-shop');
    expect(find.text('Salon'), findsOneWidget);
    // Back to change the answer, with the arrow and with the phone's own back button.
    await t.tap(find.byTooltip('Back'));
    await settle(t);
    await t.tap(find.text('Both'));
    await settle(t);
    await snap('02-industry-both');
    await t.binding.handlePopRoute();
    await settle(t);
    await t.tap(find.text('Supplier'));
    await settle(t);
    expect(find.text('Salon'), findsNothing);
    await snap('02-industry-supplier');
    await tapVisible(t, find.text('Distributor'));
    await settle(t);
    await t.enterText(find.widgetWithText(TextField, 'Business name'), 'Lanka Spices');
    await tapVisible(t, find.text('Change'));
    await settle(t);
    expect(find.text('Sri Lanka'), findsOneWidget);
    await snap('33-currency');
    await t.tap(find.text('Sri Lanka'));
    await settle(t);
    await snap('33a-currency-list');
    await t.tap(find.text('India').last);
    await settle(t);
    await tapVisible(t, find.text('Start'));
    await settle(t, 30);
    expect((app.config!.country, app.config!.currency), ('in', '₹'));
    expect(app.money(150000), '₹ 1,500.00');
    expect(app.config!.role, BusinessRole.supplier);
    expect(app.config!.type, BusinessType.manufacturer);
    expect(app.config!.industry, 'distributor');
    expect(app.config!.features.production, isFalse, reason: 'a distributor does not make products');
    expect(find.widgetWithText(NavigationDestination, 'Orders'), findsOneWidget);
    expect(find.byType(SegmentedButton<Portal>), findsNothing);
  });

  testWidgets('home business: order with an advance, profit, bill', (t) async {
    final app = await boot(t, BusinessType.home);
    expect(app.config!.role, BusinessRole.home);
    expect(find.text('Next order'), findsOneWidget);
    await snap('60-home-business');
    await t.tap(find.text('New order'));
    await settle(t, 20);
    await t.enterText(find.widgetWithText(TextField, 'Customer or shop name *'), 'Nadeesha');
    await t.tap(find.text('Choose items'));
    await settle(t, 20);
    await t.tap(find.text('Birthday cake 1 kg'));
    await settle(t);
    await t.tap(find.textContaining('Done: 1 item'));
    await settle(t);
    await tapVisible(t, find.text('Advance'));
    await settle(t);
    await t.enterText(find.widgetWithText(TextField, 'How much did they pay?'), '1000');
    await settle(t);
    await snap('61-home-order');
    await t.scrollUntilVisible(find.text('Still to pay'), 200, scrollable: find.byType(Scrollable).first);
    await settle(t);
    expect(find.text('Rs 2,500.00'), findsOneWidget);
    expect(find.text('Rs 1,400.00'), findsOneWidget, reason: '3,500 less 2,100 it costs to make');
    await snap('62-home-order-end');
    await t.tap(find.widgetWithText(OutlinedButton, 'Save'));
    await settle(t, 24);
    expect(find.text('Add another payment'), findsOneWidget);
    await snap('63-home-order-saved');
    await t.tap(find.text('Done: make the bill'));
    await settle(t, 24);
    expect(find.text('Part paid'), findsOneWidget);
    await t.pageBack();
    await settle(t, 20);
    await t.tap(find.widgetWithText(NavigationDestination, 'Orders'));
    await settle(t, 20);
    expect(find.text('Fully paid'), findsWidgets);
    await snap('64-home-orders');
  });

  testWidgets('small phone: New bill and Home fit', (t) async {
    await boot(t, BusinessType.grocery);
    t.view.physicalSize = const Size(720, 1280);
    t.view.devicePixelRatio = 2;
    await settle(t);
    await snap('70-small-home');
    await t.tap(find.text('New bill'));
    await settle(t);
    await t.tap(find.text('Bread loaf'));
    await settle(t);
    await snap('71-small-bill');
    expect(find.text('Paid cash').hitTestable(), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await boot(t, null);
    t.view.physicalSize = const Size(720, 1280);
    t.view.devicePixelRatio = 2;
    await settle(t);
    await snap('72-small-first');
    await pickKind(t, 'Both', 'Drinks');
    expect(find.text('Start').hitTestable(), findsOneWidget);
  });

  testWidgets('designs: five for bills, five for invoices, picked by picture', (t) async {
    final app = await boot(t, BusinessType.grocery, role: BusinessRole.shop);
    await t.tap(find.text('More'));
    await settle(t);
    await tapVisible(t, find.text('Bill design'));
    await settle(t);
    await snap('90-bill-designs');
    for (final (id, name, _) in billDesigns) {
      await t.scrollUntilVisible(find.text(name), 150, scrollable: find.descendant(of: find.byType(TabBarView), matching: find.byType(Scrollable)).at(1));
      await t.ensureVisible(find.text(name));
      await settle(t);
      await t.tap(find.text(name));
      await settle(t);
      expect(app.config!.billDesign, id);
      await t.scrollUntilVisible(find.text('See it big'), 200, scrollable: find.descendant(of: find.byType(TabBarView), matching: find.byType(Scrollable)).at(1));
      await t.tap(find.text('See it big'));
      await settle(t);
      await snap('91-bill-$id');
      if (id == 'modern') {
        // The picture that is sent or printed.
        late Uint8List png;
        final work = slipPicture(t.element(find.byType(BillSlip).last), billSlip(app, sampleBill(app.config!))).then((v) => png = v);
        for (var i = 0; i < 5; i++) {
          await settle(t, 4);
        }
        await t.runAsync(() => work);
        expect(png.sublist(1, 4), 'PNG'.codeUnits);
        expect((await t.runAsync(() => slipPdf(png)))!.length, greaterThan(1000));
        if (shots) File('test/screenshots/91-picture.png').writeAsBytesSync(png);
      }
      await t.pageBack();
      await settle(t);
      await t.drag(find.byType(TabBarView), const Offset(0, 900));
      await settle(t);
    }
    await t.tap(find.text('Invoices'));
    await settle(t, 20);
    await snap('92-invoice-designs');
    await t.tap(find.text('Elegant'));
    await settle(t);
    expect(app.config!.style.template, 'elegant');
    expect((await t.runAsync(() => app.repo.config()))!.billDesign, 'plain', reason: 'saved');
  });

  testWidgets('hotel, salon, shop: first page, ready list, first bill', (t) async {
    for (final (type, industry, name, items) in [
      (BusinessType.restaurant, 'Hotel or restaurant', 'Hotel Sampath', ['Plain tea', 'Chicken kottu', 'Water bottle']),
      (BusinessType.services, 'Salon', 'Salon Nimali', ['Haircut (men)', 'Facial']),
      (BusinessType.grocery, 'Food shop', 'Sunil Farm Shop', ['Eggs', 'Chicken']),
    ]) {
      final k = type.name;
      final app = await boot(t, null);
      await pickKind(t, 'Shop owner', industry);
      await t.enterText(find.byType(TextField).first, name);
      await tapVisible(t, find.text('Start'));
      await settle(t, 30);
      expect(app.config!.type, type);
      expect(find.text('Scan'), findsNothing, reason: 'no barcodes here');
      await snap('95-new-$k');
      await t.tap(find.widgetWithText(NavigationDestination, 'New bill'));
      await settle(t);
      await t.tap(find.text('Choose from a ready list'));
      await settle(t);
      for (final i in items) {
        final row = find.ancestor(of: find.text(i), matching: find.byType(Row)).at(1);
        await t.ensureVisible(row);
        await t.enterText(find.descendant(of: row, matching: find.byType(TextField)).first, '100');
        if (i == 'Water bottle' || type == BusinessType.grocery) await t.enterText(find.descendant(of: row, matching: find.byType(TextField)).last, '24');
        await t.pump();
      }
      await snap('96-list-$k');
      await t.tap(find.text('Save ${items.length}'));
      await settle(t, 30);
      expect((await t.runAsync(() => app.repo.products()))!.length, items.length);
      await t.tap(find.text(items.first));
      await settle(t);
      await snap('97-bill-$k');
      await t.tap(find.text('Paid cash'));
      await settle(t, 20);
      await t.tap(find.text('New sale'));
      await settle(t);
      await t.pageBack();
      await settle(t, 20);
      await snap('98-home-$k');
      if (type == BusinessType.restaurant) expect((await t.runAsync(() => app.repo.stockLevels()))!.values, contains(24));
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('kg: add a product by weight, sell it, change it back to pieces', (t) async {
    final app = await boot(t, null);
    await pickKind(t, 'Shop owner', 'Hotel or restaurant');
    await t.enterText(find.byType(TextField).first, 'Sampath Hotel');
    await tapVisible(t, find.text('Start'));
    await settle(t, 30);
    await t.tap(find.text('Menu'));
    await settle(t, 20);
    await t.tap(find.text('Add item'));
    await settle(t);
    await t.enterText(find.widgetWithText(TextField, 'Name *'), 'Fried chicken');
    await t.tap(find.text('kg'));
    await settle(t);
    await t.enterText(find.widgetWithText(TextField, 'Price for 1 kg *'), '1800');
    await t.enterText(find.widgetWithText(TextField, 'How many kg do you have now?'), '12.5');
    await settle(t);
    await snap('99-add-kg');
    await tapVisible(t, find.text('Save'));
    await settle(t, 20);
    final p = (await t.runAsync(() => app.repo.products()))!.single;
    expect((p.unit, p.soldByWeight, p.priceCents), ('kg', true, 180000));
    expect((await t.runAsync(() => app.repo.stockLevels()))![p.id], 12.5);
    await t.tap(find.text('Fried chicken'));
    await settle(t);
    await t.tap(find.text('Piece'));
    await settle(t);
    await tapVisible(t, find.text('Save'));
    await settle(t, 20);
    final q = (await t.runAsync(() => app.repo.products()))!.single;
    expect((q.unit, q.soldByWeight), ('each', false));
  });

  testWidgets('both: a bakery gets both sides, and can change its industry later', (t) async {
    final app = await boot(t, null);
    await pickKind(t, 'Both', 'Bakery products');
    await t.enterText(find.byType(TextField).first, 'Perera Bakery');
    await tapVisible(t, find.text('Start'));
    await settle(t, 30);
    expect(app.config!.role, BusinessRole.both);
    expect(find.byType(SegmentedButton<Portal>), findsOneWidget);
    Navigator.push(t.element(find.byType(Scaffold).first), MaterialPageRoute<void>(builder: (_) => const FeatureSettings()));
    await settle(t);
    await snap('09a-industry-setting');
    await t.tap(find.text('Business type'));
    await settle(t);
    await tapVisible(t, find.text('Drinks'));
    await settle(t, 20);
    expect((app.config!.industry, app.config!.role), ('drinks', BusinessRole.both));
  });

  testWidgets('kinds: a clothes supplier adds sizes, a garage writes the vehicle, a dairy sees what to sell first', (t) async {
    var app = await boot(t, null);
    await t.tap(find.text('Supplier'));
    await settle(t);
    await t.enterText(find.byType(TextField), 'yoghurt');
    await settle(t);
    expect(find.text('Milk, curd and yoghurt'), findsOneWidget);
    expect(find.text('Furniture'), findsNothing);
    await snap('40-search-industry');
    await t.enterText(find.byType(TextField), '');
    await settle(t);
    await tapVisible(t, find.text('Garments, uniforms, T-shirts'));
    await settle(t);
    await t.enterText(find.byType(TextField).first, 'Nimsara Garments');
    await tapVisible(t, find.text('Start'));
    await settle(t, 30);
    expect(app.config!.billToBill, isTrue);
    Navigator.push(t.element(find.byType(Scaffold).first), MaterialPageRoute<void>(builder: (_) => const ProductForm()));
    await settle(t, 20);
    await t.enterText(find.widgetWithText(TextField, 'Name *'), 'T-shirt');
    await t.enterText(find.widgetWithText(TextField, 'Selling price *'), '1200');
    await t.enterText(find.widgetWithText(TextField, 'Size'), 'S, M, L');
    await t.enterText(find.widgetWithText(TextField, 'Colour'), 'Blue');
    await settle(t);
    await t.ensureVisible(find.widgetWithText(TextField, 'T-shirt (M, Blue)'));
    await t.enterText(find.widgetWithText(TextField, 'T-shirt (M, Blue)'), '20');
    await settle(t);
    await snap('41-sizes');
    await tapVisible(t, find.text('Save'));
    await settle(t, 20);
    final shirts = (await t.runAsync(() => app.repo.products()))!;
    expect({for (final p in shirts) p.name}, {'T-shirt (S, Blue)', 'T-shirt (M, Blue)', 'T-shirt (L, Blue)'});
    final m = shirts.firstWhere((p) => p.name == 'T-shirt (M, Blue)');
    expect((await t.runAsync(() => app.repo.stockLevels()))![m.id], 20);
    // Editing shows the name alone and keeps the size after it.
    Navigator.push(t.element(find.byType(Scaffold).first), MaterialPageRoute<void>(builder: (_) => ProductForm(product: m)));
    await settle(t, 20);
    await t.enterText(find.widgetWithText(TextField, 'T-shirt'), 'Polo shirt');
    await tapVisible(t, find.text('Save'));
    await settle(t, 20);
    expect((await t.runAsync(() => app.repo.products()))!.map((p) => p.name), contains('Polo shirt (M, Blue)'));
    await t.pumpWidget(const SizedBox());

    app = await boot(t, null);
    await pickKind(t, 'Shop owner', 'Garage');
    await t.enterText(find.byType(TextField).first, 'Kamal Motors');
    await tapVisible(t, find.text('Start'));
    await settle(t, 30);
    await t.runAsync(() => app.repo.saveProduct(Product(id: newId(), name: 'Full service', priceCents: 850000, trackStock: false, createdAt: nowIso())));
    app.changed();
    await t.tap(find.widgetWithText(NavigationDestination, 'New bill'));
    await settle(t, 20);
    await t.tap(find.text('Full service'));
    await settle(t);
    await t.tap(find.textContaining('Vehicle number'));
    await settle(t);
    await t.enterText(find.widgetWithText(TextField, 'Vehicle number'), 'CAB-1234');
    await snap('42-garage-bill');
    await t.tap(find.widgetWithText(FilledButton, 'Save'));
    await settle(t);
    await t.tap(find.text('Paid cash'));
    await settle(t, 24);
    expect(find.textContaining('Vehicle number: CAB-1234'), findsOneWidget);
    await snap('43-garage-receipt');
    await t.pumpWidget(const SizedBox());

    app = await boot(t, null);
    await pickKind(t, 'Supplier', 'Milk, curd and yoghurt');
    await t.enterText(find.byType(TextField).first, 'Highland Curd');
    await tapVisible(t, find.text('Start'));
    await settle(t, 30);
    final d = DateTime.now().add(const Duration(days: 1));
    await t.runAsync(() async {
      await app.repo.saveProduct(Product(id: newId(), name: 'Curd', unit: 'pot', priceCents: 90000, details: {'Best before': '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}'}, createdAt: nowIso()), openingStock: 12);
      final shop = await app.repo.saveCustomer(name: 'Kandy Super', phone: '0812 223 344', priceTier: 'wholesale');
      await app.repo.saveInvoice(kind: InvoiceKind.invoice, customerId: shop.id, customerName: shop.name, issueDate: DateTime.now().subtract(const Duration(days: 7)), lines: [InvoiceLine(description: 'Curd', qty: 10, unit: 'pot', unitPriceCents: 90000)], details: {'How to pay': 'Bill to bill'}, staffId: app.staff!.id);
    });
    app.changed();
    await settle(t, 24);
    expect(find.text('Sell these first'), findsOneWidget);
    await snap('44-dairy-home');

    // Bill to bill: the last bill is collected while making the next one.
    Navigator.push(t.element(find.byType(Scaffold).first), MaterialPageRoute<void>(builder: (_) => const InvoiceEditor(kind: InvoiceKind.invoice)));
    await settle(t, 20);
    await t.tap(find.text('Choose a saved customer'));
    await settle(t);
    await t.tap(find.text('Kandy Super').last);
    await settle(t, 20);
    expect(find.text('Last bill is not paid'), findsOneWidget);
    await snap('45-bill-to-bill');
    await t.tap(find.text('Collect it now'));
    await settle(t);
    await snap('46-collect');
    await t.tap(find.widgetWithText(FilledButton, 'Paid'));
    await settle(t, 20);
    expect(find.text('Last bill is not paid'), findsNothing);
    expect((await t.runAsync(() => app.repo.invoices(kind: InvoiceKind.invoice)))!.single.balanceCents, 0);
    await t.scrollUntilVisible(find.text('Bill to bill'), 200, scrollable: find.byType(Scrollable).first);
    await snap('47-bill-to-bill-switch');

    // The printed bill asks for the last one too.
    final next = (await t.runAsync(() async {
      final shop = (await app.repo.customers()).single;
      return app.repo.saveInvoice(kind: InvoiceKind.quotation, customerId: shop.id, customerName: shop.name, issueDate: DateTime.now(), lines: [InvoiceLine(description: 'Curd', qty: 4, unit: 'pot', unitPriceCents: 90000)], details: {'Lorry or van number': 'LX 1234'}, staffId: app.staff!.id);
    }))!;
    expect((await t.runAsync(() => loadInvoiceDoc(app, next)))!.oldBillsCents, 0, reason: 'only bills ask for the last bill');
    await t.runAsync(() => app.repo.convertQuotation(next, app.staff!.id, 14));
    final bill = (await t.runAsync(() async => app.repo.saveInvoice(kind: InvoiceKind.invoice, customerId: next.customerId, customerName: next.customerName, issueDate: DateTime.now(), lines: [InvoiceLine(description: 'Curd', qty: 6, unit: 'pot', unitPriceCents: 90000)], details: {'How to pay': 'Bill to bill', 'Lorry or van number': 'LX 1234'}, staffId: app.staff!.id)))!;
    final billDoc = (await t.runAsync(() => loadInvoiceDoc(app, bill)))!;
    expect(billDoc.oldBillsCents, 360000);
    final billPdf = (await t.runAsync(() => invoicePdf(app.config!, billDoc)))!;
    expect(billPdf.length, greaterThan(1000));
    if (shots) File('test/screenshots/bill-to-bill.pdf').writeAsBytesSync(billPdf);
  });

  testWidgets('cars: a vehicle seller adds a car once and its numbers go on the bill', (t) async {
    final app = await boot(t, null);
    await t.tap(find.text('Shop owner'));
    await settle(t);
    await snap('50-shop-kinds');
    await tapVisible(t, find.widgetWithText(ChoiceChip, 'Vehicles'));
    await settle(t);
    expect(find.text('Hotel or restaurant'), findsNothing);
    await snap('51-vehicle-kinds');
    await tapVisible(t, find.text('Cars and vans for sale'));
    await settle(t);
    await t.enterText(find.byType(TextField).first, 'Lanka Auto Traders');
    await tapVisible(t, find.text('Start'));
    await settle(t, 30);
    Navigator.push(t.element(find.byType(Scaffold).first), MaterialPageRoute<void>(builder: (_) => const ProductForm()));
    await settle(t, 20);
    await t.enterText(find.widgetWithText(TextField, 'Name *'), 'Toyota Aqua');
    await t.enterText(find.widgetWithText(TextField, 'Selling price *'), '8950000');
    await t.enterText(find.widgetWithText(TextField, 'Registration number'), 'CAB-1234');
    await t.enterText(find.widgetWithText(TextField, 'Year'), '2018');
    await t.enterText(find.widgetWithText(TextField, 'Chassis number'), 'NHP10-6543210');
    await t.enterText(find.widgetWithText(TextField, 'Fuel type'), 'Hybrid');
    await settle(t);
    await snap('52-add-car');
    await tapVisible(t, find.text('Save'));
    await settle(t, 20);
    final car = (await t.runAsync(() => app.repo.products()))!.single;
    expect(car.name, 'Toyota Aqua (CAB-1234, 2018)');
    expect((await t.runAsync(() => app.repo.stockLevels()))![car.id], 1);
    await t.tap(find.widgetWithText(NavigationDestination, 'New bill'));
    await settle(t, 20);
    await t.tap(find.text(car.name));
    await settle(t);
    await snap('53-sell-car');
    await t.tap(find.text('Paid cash'));
    await settle(t, 24);
    expect(find.textContaining('Chassis number: NHP10-6543210'), findsOneWidget);
    await snap('54-car-bill');

    // The same on an invoice, which can be paid in parts.
    Navigator.push(t.element(find.byType(Scaffold).first), MaterialPageRoute<void>(builder: (_) => InvoiceEditor(kind: InvoiceKind.invoice, startWith: car)));
    await settle(t, 20);
    expect(find.text('NHP10-6543210', skipOffstage: false), findsOneWidget);
    await snap('55-car-invoice');
  });

  testWidgets('pictures: the app names who took each photo', (t) async {
    await boot(t, BusinessType.grocery);
    Navigator.push(t.element(find.byType(Scaffold).first), MaterialPageRoute<void>(builder: (_) => const PhotoCredits()));
    await settle(t, 30);
    expect(find.byType(ListTile), findsWidgets);
    await snap('65-photo-credits');
  });

  testWidgets('pictures: the ready list has pictures and every row can be changed', (t) async {
    final app = await boot(t, null);
    await pickKind(t, 'Shop owner', 'Bakery');
    await t.enterText(find.byType(TextField).first, 'Perera Bakery');
    await tapVisible(t, find.text('Start'));
    await settle(t, 30);
    Navigator.push(t.element(find.byType(Scaffold).first), MaterialPageRoute<void>(builder: (_) => const StarterList()));
    await settle(t, 30);
    await snap('60-ready-list');
    // Change a name; the price typed before stays with it.
    await t.enterText(find.widgetWithText(TextField, 'Price').first, '180');
    await settle(t);
    await t.tap(find.text('Bread loaf'));
    await settle(t, 20);
    await snap('61-change-item');
    await t.enterText(find.widgetWithText(TextField, 'Bread loaf'), 'Big loaf');
    await t.tap(find.widgetWithText(FilledButton, 'Save'));
    await settle(t, 20);
    expect(find.text('Bread loaf'), findsNothing);
    // Pick another picture for it.
    await t.tap(find.byTooltip('Change the picture').first);
    await settle(t, 20);
    await snap('62-picture-from');
    await t.tap(find.text('Choose from Mudalali'));
    await settle(t, 30);
    expect(find.text('For this item'), findsOneWidget);
    await snap('63-pictures');
    await t.tap(find.widgetWithText(ChoiceChip, 'Meals and short eats'));
    await settle(t, 20);
    expect(find.text('For this item'), findsNothing);
    await snap('63-meals');
    await t.enterText(find.byType(TextField).last, 'croissant');
    await settle(t, 20);
    await snap('63-search');
    await t.tap(find.byKey(ValueKey('Photos ${photoAsset(photosFor('Croissant').first)}')));
    await settle(t, 30);
    expect(app.config!.ownReadyList.first.$2.first.photo, isNotEmpty);
    // Add one of your own, and take one off.
    await tapVisible(t, find.text('Add your own').first);
    await settle(t, 20);
    await t.enterText(find.widgetWithText(TextField, 'Name *'), 'Garlic bread');
    await settle(t);
    await t.tap(find.widgetWithText(FilledButton, 'Add'));
    await settle(t, 20);
    expect(find.text('Garlic bread'), findsOneWidget);
    final gone = app.config!.ownReadyList.first.$2[1].name;
    await tapVisible(t, find.text(gone));
    await settle(t, 20);
    await t.tap(find.text('Take it off the list'));
    await settle(t, 20);
    expect(find.text(gone), findsNothing);
    await t.tap(find.text('Save 1'));
    await settle(t, 30);
    final p = (await t.runAsync(() => app.repo.products()))!.single;
    expect((p.name, p.priceCents), ('Big loaf', 18000));
    final ph = (await t.runAsync(() => app.repo.productPhoto(p.id)))!;
    expect(ph, isNotEmpty);
    // A picture from the app prints on an invoice.
    final inv = (await t.runAsync(() => app.repo.saveInvoice(kind: InvoiceKind.invoice, customerName: 'Nimal', issueDate: DateTime.now(), lines: [InvoiceLine(productId: p.id, description: p.name, unitPriceCents: 18000)], staffId: app.staff!.id)))!;
    final pdf = (await t.runAsync(() async => invoicePdf(app.config!, await loadInvoiceDoc(app, inv))))!;
    if (shots) File('test/screenshots/picture-invoice.pdf').writeAsBytesSync(pdf);
    Navigator.push(t.element(find.byType(Scaffold).first), MaterialPageRoute<void>(builder: (_) => const StarterList()));
    await settle(t, 30);
    expect(find.textContaining('Already added'), findsOneWidget);
    await snap('64-list-after');
    await t.tap(find.byTooltip('More choices'));
    await settle(t, 20);
    await t.tap(find.text('Put the first list back'));
    await settle(t, 20);
    await t.tap(find.text('Put it back'));
    await settle(t, 20);
    expect(find.text('Bread loaf'), findsOneWidget);
  });

  testWidgets('costs: rent and electricity are ready to fill in and come off the profit', (t) async {
    final app = await boot(t, null);
    await pickKind(t, 'Shop owner', 'Bakery');
    await t.enterText(find.byType(TextField).first, 'Perera Bakery');
    await tapVisible(t, find.text('Start'));
    await settle(t, 30);
    await tapVisible(t, find.text('Add your monthly costs'));
    await settle(t, 20);
    expect(find.text('Oven repairs', skipOffstage: false), findsOneWidget, reason: 'special to a bakery');
    await t.enterText(find.byKey(const ValueKey('cost-Rent')), '30000');
    await t.enterText(find.byKey(const ValueKey('cost-Electricity')), '12500');
    await settle(t);
    await snap('48-monthly-costs');
    await t.tap(find.textContaining('Save Rs'));
    await settle(t, 20);
    final now = DateTime.now();
    final a = (await t.runAsync(() => app.repo.accounts(DateTime(now.year, now.month), DateTime(now.year, now.month + 1))))!;
    expect((a.expenseTotal, a.netProfit), (4250000, -4250000));
    Navigator.push(t.element(find.byType(Scaffold).first), MaterialPageRoute<void>(builder: (_) => const ExpensesScreen()));
    await settle(t, 20);
    await snap('49-expenses');
    await t.tap(find.text('Change monthly costs'));
    await settle(t, 20);
    expect(find.text('30000.00'), findsOneWidget);
  });

  testWidgets('language and look: dark in one tap, remembered, bills stay white', (t) async {
    addTearDown(() {
      appLook = AppLook.normal;
      appTheme = AppTheme.teal;
    });
    final app = await boot(t, BusinessType.retail, role: BusinessRole.shop);
    if (dark || inTheme != null) return;
    Brightness now() => Theme.of(t.element(find.text('Your money'))).brightness;
    expect(now(), Brightness.light);
    await t.tap(find.byTooltip('Dark mode'));
    await settle(t);
    expect(now(), Brightness.dark);
    await snap('100-dark-home');
    expect(await t.runAsync(() => app.registry.setting('look')), 'dark');
    appLook = AppLook.normal;
    await t.runAsync(app.load);
    expect(appLook, AppLook.dark);
    await settle(t);

    await t.tap(find.text('More').last);
    await settle(t);
    await tapVisible(t, find.text('Settings'));
    await settle(t);
    await tapVisible(t, find.text('Colours').last);
    await settle(t);
    await snap('101-look-choices');
    expect(find.text('Normal or dark'), findsOneWidget);
    for (final (look, name) in [(AppLook.dark, 'dark'), (AppLook.normal, 'normal')]) {
      await t.tap(find.text(look.label).last);
      await settle(t);
      for (final theme in AppTheme.values) {
        await tapVisible(t, find.text(theme.label));
        await settle(t, 6);
        final c = Theme.of(t.element(find.text('Choose your colours'))).colorScheme;
        expect(c.secondary, theme.accent);
        expect(await t.runAsync(() => app.registry.setting('theme')), theme.name);
        // Writing must be easy to read in every theme.
        double ratio(Color a, Color b) {
          final (x, y) = (a.computeLuminance(), b.computeLuminance());
          return (max(x, y) + 0.05) / (min(x, y) + 0.05);
        }
        for (final (what, a, b) in [
          ('words', ink, cardBg), ('small words', inkSoft, cardBg), ('small words on the page', inkSoft, pageBg), ('headings', inkNavy, pageBg), ('links', inkAccent, cardBg), ('links on the page', inkAccent, pageBg),
          ('on the wash', inkAccent, tint), ('small words on the wash', inkSoft, tint), ('button', brandPrimary, brandSecondary), ('main button', c.onPrimary, c.primary), ('top of the page', Colors.white, brandOcean),
          ('good', inkGood, goodBg), ('careful', inkAmber, cardBg), ('bad', inkRed, cardBg), ('faint tab', inkSoft, wellBg),
        ]) {
          expect(ratio(a, b), greaterThanOrEqualTo(4.5), reason: '${theme.name} $name: $what');
        }
        await snap('102-$name-${theme.name}');
      }
    }
    await tapVisible(t, find.text('Same as my phone'));
    await settle(t);
    Brightness page() => Theme.of(t.element(find.text('Choose your colours'))).brightness;
    expect(page(), Brightness.light);
    t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
    await settle(t);
    expect(page(), Brightness.dark);
  });

  testWidgets('language: chosen on the first page, changed from Home, remembered', (t) async {
    addTearDown(() => appLang = AppLang.en);
    final first = await boot(t, null);
    await t.tap(find.text('தமிழ்'));
    await settle(t);
    await snap('80-first-page-ta');
    expect(find.text('Which one are you?'), findsNothing);
    await t.tap(find.text('සිංහල'));
    await settle(t);
    await snap('81-first-page-si');
    expect(await t.runAsync(() => first.registry.setting('lang')), 'si');
    await t.tap(find.text(tr('Shop owner')));
    await settle(t);
    await snap('81a-industry-si');

    for (final (lang, items) in [(AppLang.si, 'බඩු'), (AppLang.ta, 'பொருட்கள்')]) {
      final app = await boot(t, BusinessType.grocery, role: BusinessRole.shop);

      await t.tap(find.byTooltip('Language'));
      await settle(t);
      await snap('82-choose-language');
      await t.tap(find.text(lang.label));
      await settle(t);
      expect(find.text(tr('Items you have'), skipOffstage: false), findsWidgets);
      await snap('83-home-${lang.name}');
      await t.tap(find.text(tr('New bill')).first);
      await settle(t, 20);
      expect(find.text(items), findsWidgets);
      await t.tap(find.text('Bread loaf'));
      await settle(t);
      await snap('84-new-bill-${lang.name}');
      await t.tap(find.text(tr('Paid cash')));
      await settle(t, 20);
      await snap('85-paid-${lang.name}');
      expect(app.cart.isEmpty, isTrue);
      await t.tap(find.text(tr('New sale')));
      await settle(t);
      await t.pageBack();
      await settle(t, 20);
      await t.tap(find.text(tr('More')).last);
      await settle(t);
      await snap('86-more-${lang.name}');
      Navigator.push(t.element(find.byType(Scaffold).first), MaterialPageRoute<void>(builder: (_) => const StatsScreen()));
      await settle(t, 20);
      await snap('87-stats-${lang.name}');
      await t.runAsync(() => app.setLang(AppLang.en));
      await t.pumpWidget(const SizedBox());
    }
  });
}
