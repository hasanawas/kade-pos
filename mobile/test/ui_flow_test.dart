// Drives the real screens end to end on an in-memory database.
// Run with SCREENSHOTS=1 and --update-goldens to save PNGs of each screen to test/screenshots/.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kade_pos/data/businesses.dart';
import 'package:kade_pos/data/models.dart';
import 'package:kade_pos/main.dart';
import 'package:kade_pos/ui/brand.dart';
import 'package:kade_pos/ui/invoice_pdf.dart';
import 'package:kade_pos/ui/invoices_screen.dart';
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
Future<void> tapVisible(WidgetTester t, Finder f) async {
  await t.scrollUntilVisible(f, 300, scrollable: find.byType(Scrollable).first);
  await t.ensureVisible(f);
  await settle(t);
  await t.tap(f);
}

Future<void> snap(String name) async {
  if (!shots) return;
  await expectLater(find.byType(KadePosApp), matchesGoldenFile('screenshots/$name.png'));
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
    if (type != null) {
      await app.createBusiness(
        type: type, name: switch (type) { BusinessType.restaurant => 'Hotel Nuwara', BusinessType.manufacturer => 'Ceylon Snacks', _ => 'Lanka Mini Mart' }, address: 'Galle Road, Colombo 03',
        phone: '011 234 5678', ownerName: 'Owner', ownerPin: pin ? '1234' : null, demo: true, role: role,
      );
    }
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
    final app = await boot(t, BusinessType.restaurant, pin: true);
    await snap('01-login');
    await enterPin(t, '0000');
    await t.tap(find.text('Sell'));
    await settle(t);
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
    // No PIN lock: the app opens straight on the till.
    final app = await boot(t, BusinessType.grocery);
    expect(find.text("Today's sales"), findsOneWidget);
    await snap('00-home');
    await t.tap(find.text('Sell'));
    await settle(t);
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

    await t.tap(find.text('Accounts').last);
    await settle(t, 20);
    expect(find.text('Money in and out'), findsOneWidget);
    await snap('08-accounts');
    await t.tap(find.text('Owed'));
    await settle(t, 20);
    await snap('08a-owed');
    await t.tap(find.text('More'));
    await settle(t);
    await t.tap(find.text('Settings'));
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
    await t.enterText(find.widgetWithText(TextField, 'Business name *'), 'Perera Hardware');
    await t.enterText(find.widgetWithText(TextField, 'Owner name'), 'Nimal Perera');
    await t.enterText(find.widgetWithText(TextField, 'Phone'), '077 123 4567');
    await tapVisible(t, find.text('Start'));
    await settle(t, 20);
    expect(app.config!.shopName, 'Perera Hardware');
    expect(app.staff, isNotNull, reason: 'no PIN: opens straight in');
    expect(find.text('Get started'), findsOneWidget);
    await snap('10b-home-new');
    expect(find.text('Invoices'), findsWidgets);

    await t.tap(find.text('Invoices').last);
    await settle(t);
    await t.tap(find.text('New'));
    await settle(t);
    await snap('11a-new-doc');
    await t.tap(find.widgetWithText(ListTile, 'Invoice'));
    await settle(t);
    await t.enterText(find.widgetWithText(TextField, 'Customer or company name *'), 'Green Leaf Hotel');
    await t.enterText(find.widgetWithText(TextField, 'Address'), 'No. 12, Main Street, Kandy');
    await t.tap(find.text('Type a line'));
    await settle(t);
    await t.enterText(find.widgetWithText(TextField, 'Description'), 'Plumbing work, 2 bathrooms');
    await t.enterText(find.widgetWithText(TextField, 'Quantity'), '2');
    await t.enterText(find.widgetWithText(TextField, 'Unit price'), '7500');
    await t.tap(find.widgetWithText(FilledButton, 'OK'));
    await settle(t);
    await t.enterText(find.widgetWithText(TextField, 'VAT / tax %'), '18');
    await settle(t);
    await snap('11-invoice-edit');
    await t.tap(find.textContaining('Save  ·'));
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
      for (final tpl in ['classic', 'simple']) {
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
    await t.tap(find.text('Settings'));
    await settle(t);
    await t.tap(find.text('Invoices and documents'));
    await settle(t);
    await snap('15-invoice-settings');
    await t.pageBack();
    await settle(t);
    await t.pageBack();
    await settle(t);

    // Add a second business and switch between them.
    await t.tap(find.byTooltip('Switch business'));
    await settle(t);
    await t.tap(find.text('Add a business'));
    await settle(t);
    await t.enterText(find.widgetWithText(TextField, 'Business name *'), 'Nimal Salon');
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
  });

  testWidgets('supplier: dashboard, production, shops, order to invoice', (t) async {
    final app = await boot(t, BusinessType.manufacturer);
    expect(find.text('Orders to deliver'), findsOneWidget);
    expect(find.text('Sell'), findsNothing, reason: 'no shop counter unless switched on');
    await snap('20-supplier-home');
    await t.scrollUntilVisible(find.text('Money owed by shops, by age'), 300, scrollable: find.byType(Scrollable).first);
    await settle(t);
    await snap('21-supplier-charts');

    await t.tap(find.text('More'));
    await settle(t);
    await t.tap(find.text('Production and recipes'));
    await settle(t, 20);
    expect(find.textContaining('Cream crackers 190g'), findsWidgets);
    await snap('22-production');
    await t.tap(find.text('Record production'));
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

    await t.tap(find.text('Shops and customers'));
    await settle(t, 20);
    await t.scrollUntilVisible(find.widgetWithText(FilterChip, 'Kandy'), 120,
        scrollable: find.ancestor(of: find.text('Owes money'), matching: find.byType(Scrollable)).first);
    await settle(t);
    await t.tap(find.widgetWithText(FilterChip, 'Kandy'));
    await settle(t);
    expect(find.text('Kandy Super'), findsOneWidget);
    expect(find.text('Lanka Mini Mart'), findsNothing);
    await snap('24-shops');
    await t.pageBack();
    await settle(t);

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
    expect(find.widgetWithText(NavigationDestination, 'Sell'), findsNothing);
    expect(find.text('Orders to deliver'), findsOneWidget);
    await snap('26-both-supplier');

    await t.tap(find.text('My shop'));
    await settle(t, 20);
    expect(app.portal, Portal.shop);
    expect(find.widgetWithText(NavigationDestination, 'Sell'), findsOneWidget);
    expect(find.widgetWithText(NavigationDestination, 'Orders'), findsNothing);
    expect(find.text('Orders to deliver'), findsNothing);
    await snap('27-both-shop');
    await t.scrollUntilVisible(find.text("Supplier's Mudalali bill"), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text("Supplier's Mudalali bill"), findsOneWidget);

    await t.tap(find.widgetWithText(NavigationDestination, 'More'));
    await settle(t);
    await t.tap(find.text('Supplier'));
    await settle(t, 20);
    expect(app.portal, Portal.supplier);
    expect(find.text('Production and recipes'), findsOneWidget, reason: 'switching keeps you on More');
    expect(find.text('Orders to deliver'), findsNothing);
    await t.tap(find.text('My shop'));
    await settle(t, 20);
    expect(app.portal, Portal.shop);
    expect(find.text('Bills and returns'), findsOneWidget, reason: 'still on More, now the shop list');
  });

  testWidgets('shop: every bill type, full customer form, WhatsApp reminder', (t) async {
    final app = await boot(t, BusinessType.grocery);
    await tapVisible(t, find.text('All bill types'));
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

    await t.tap(find.widgetWithText(NavigationDestination, 'More'));
    await settle(t);
    await t.tap(find.text('Customers and credit book'));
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

  testWidgets('shop: stock alerts warn ahead and can be customized', (t) async {
    final app = await boot(t, BusinessType.grocery);
    await t.tap(find.widgetWithText(NavigationDestination, 'More'));
    await settle(t);
    await tapVisible(t, find.text('Stock'));
    await settle(t, 20);
    expect(find.text('Needs attention'), findsWidgets);
    await snap('30-stock-alerts');
    await t.tap(find.byTooltip('Stock alert settings'));
    await settle(t);
    await t.tap(find.text('Days ahead to warn'));
    await settle(t);
    await t.enterText(find.byType(TextField).last, '14');
    await t.tap(find.text('OK'));
    await settle(t, 20);
    expect(app.config!.planDays, 14);
    await t.tap(find.text('Low-stock level for new items'));
    await settle(t);
    await t.enterText(find.byType(TextField).last, '25');
    await t.tap(find.text('OK'));
    await settle(t, 20);
    expect(app.config!.lowStockDefault, 25);
    await snap('31-stock-alert-settings');
    await t.tap(find.text('Set the low-stock level for many items'));
    await settle(t, 20);
    await t.tap(find.text('All items'));
    await settle(t);
    await t.enterText(find.byType(TextField).last, '5');
    await t.tap(find.text('OK'));
    await settle(t, 20);
    final ps = (await t.runAsync(() => app.repo.products()))!.where((p) => p.trackStock);
    expect(ps.every((p) => p.reorderLevel == 5), isTrue);
  });

  testWidgets('first run: pick supplier', (t) async {
    final app = await boot(t, null);
    expect(find.text('What do you do?'), findsOneWidget);
    await snap('02-setup-role');
    await t.tap(find.text('I supply shops'));
    await settle(t);
    expect(find.text('What kind of shop is it?'), findsNothing);
    await t.enterText(find.widgetWithText(TextField, 'Business name *'), 'Lanka Spices');
    await t.scrollUntilVisible(find.text('Start'), 300, scrollable: find.byType(Scrollable).first);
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
    expect(find.widgetWithText(NavigationDestination, 'Orders'), findsOneWidget);
    expect(find.byType(SegmentedButton<Portal>), findsNothing);
  });
}
