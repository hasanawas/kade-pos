import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kade_pos/data/businesses.dart';
import 'package:kade_pos/data/currencies.dart';
import 'package:kade_pos/data/db.dart';
import 'package:kade_pos/data/file_names.dart';
import 'package:kade_pos/data/models.dart';
import 'package:kade_pos/data/repo.dart';
import 'package:kade_pos/data/setup.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<Repo> freshRepo() async {
  sqfliteFfiInit();
  final db = await AppDb.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
  return Repo(db);
}

Future<Product> addProduct(Repo r, String name, int rupees, double stock, {bool weight = false}) => r.saveProduct(
      Product(id: newId(), name: name, barcode: name, unit: weight ? 'kg' : 'each', soldByWeight: weight, costCents: rupees * 80, priceCents: rupees * 100, createdAt: nowIso()),
      openingStock: stock,
    );

CartLine line(Product p, double qty) =>
    CartLine(key: newId(), productId: p.id, name: p.name, unit: p.unit, soldByWeight: p.soldByWeight, qty: qty, unitPriceCents: p.priceCents, costCents: p.costCents);

void main() {
  late Repo repo;
  late Staff owner;

  setUp(() async {
    repo = await freshRepo();
    await setupShop(repo, type: BusinessType.grocery, shopName: 'Test', ownerName: 'Owner', ownerPin: '1234');
    owner = (await repo.staffByPin('1234'))!;
  });

  test('cash sale gives change, lowers stock and numbers bills', () async {
    final soap = await addProduct(repo, 'Soap', 160, 10);
    final rice = await addProduct(repo, 'Rice', 260, 50, weight: true);
    final cart = Cart(lines: [line(soap, 2), line(rice, 1.5)]);
    expect(cart.totalCents(0), 32000 + 39000);
    final sale = await repo.completeSale(cart, [PaymentInput('cash', 100000)], staffId: owner.id);
    expect(sale.billNo, 'A-000001');
    final pay = (await repo.salePayments(sale.id)).single;
    expect(pay.changeCents, 29000);
    expect(pay.amountCents, 71000);
    final levels = await repo.stockLevels();
    expect(levels[soap.id], 8);
    expect(levels[rice.id], 48.5);
    final next = await repo.completeSale(Cart(lines: [line(soap, 1)]), [PaymentInput('card', 16000, reference: '1')], staffId: owner.id);
    expect(next.billNo, 'A-000002');
  });

  test('refuses short payment and credit without a customer', () async {
    final soap = await addProduct(repo, 'Soap', 160, 10);
    await expectLater(repo.completeSale(Cart(lines: [line(soap, 1)]), [PaymentInput('cash', 100)], staffId: owner.id), throwsA(isA<PosException>()));
    await expectLater(repo.completeSale(Cart(lines: [line(soap, 1)]), [PaymentInput('credit', 16000)], staffId: owner.id), throwsA(isA<PosException>()));
  });

  test('service charge is added for restaurants', () async {
    final kottu = await addProduct(repo, 'Kottu', 900, 0);
    final cart = Cart(lines: [line(kottu, 2)], tableName: 'Table 3');
    expect(cart.totalCents(10), 198000);
    final sale = await repo.completeSale(cart, [PaymentInput('cash', 200000)], staffId: owner.id, servicePct: 10);
    expect(sale.serviceCents, 18000);
    expect(sale.tableName, 'Table 3');
  });

  test('credit sale, then void reverses stock and credit', () async {
    final cust = await repo.saveCustomer(name: 'Mrs Perera');
    final milk = await addProduct(repo, 'Milk', 540, 5);
    final sale = await repo.completeSale(Cart(lines: [line(milk, 2)], customerId: cust.id), [PaymentInput('credit', 108000)], staffId: owner.id);
    expect(await repo.customerBalance(cust.id), 108000);
    await repo.voidSale(sale.id, owner.id, owner.id, 'wrong customer');
    expect(await repo.customerBalance(cust.id), 0);
    expect((await repo.stockLevels())[milk.id], 5);
    expect((await repo.sale(sale.id))!.status, 'voided');
    await expectLater(repo.voidSale(sale.id, owner.id, owner.id, 'again'), throwsA(isA<PosException>()));
  });

  test('partial return refunds cash within the shift', () async {
    final shift = await repo.startShift(owner.id, 500000);
    final tea = await addProduct(repo, 'Tea', 450, 10);
    final sale = await repo.completeSale(Cart(lines: [line(tea, 3)]), [PaymentInput('cash', 135000)], staffId: owner.id, shiftId: shift.id);
    final items = await repo.saleItems(sale.id);
    final ret = await repo.returnItems(sale, [(item: items.first, qty: 1)], staffId: owner.id, approvedBy: owner.id, shiftId: shift.id, reason: 'damaged');
    expect(ret.totalCents, -45000);
    expect((await repo.stockLevels())[tea.id], 8);
    await expectLater(repo.returnItems(sale, [(item: items.first, qty: 3)], staffId: owner.id, approvedBy: owner.id, reason: 'x'), throwsA(isA<PosException>()));
    expect(await repo.expectedCash(shift), 500000 + 135000 - 45000);
    final closed = await repo.closeShift(shift, 590000);
    expect(closed.differenceCents, 0);
  });

  test('open table orders are closed when paid', () async {
    final tea = await addProduct(repo, 'Tea', 60, 0);
    final cart = Cart(lines: [line(tea, 2)], tableName: 'Table 1');
    cart.openOrderId = await repo.saveOpenOrder(cart);
    expect((await repo.openOrders()).length, 1);
    final restored = Cart.decode((await repo.openOrders()).first['cart_json'] as String, openOrderId: cart.openOrderId);
    expect(restored.lines.single.qty, 2);
    await repo.completeSale(restored, [PaymentInput('cash', 12000)], staffId: owner.id);
    expect(await repo.openOrders(), isEmpty);
  });

  test('backup round trip restores everything', () async {
    await addProduct(repo, 'Soap', 160, 10);
    final json = await repo.exportBackup();
    await repo.wipe();
    expect(await repo.products(), isEmpty);
    await repo.importBackup(json);
    expect((await repo.products()).single.name, 'Soap');
    expect(await repo.staffByPin('1234'), isNotNull);
    await expectLater(repo.importBackup('{"x":1}'), throwsA(isA<PosException>()));
  });

  test('demo shops load for every business type', () async {
    for (final t in BusinessType.values) {
      await setupShop(repo, type: t, shopName: 'Demo', ownerName: 'Owner', ownerPin: '1234', demo: true);
      expect((await repo.products()).length, greaterThanOrEqualTo(10));
      expect((await repo.config())!.type, t);
      if (t != BusinessType.home) expect(await repo.staffByPin('0000'), isNotNull);
      if (t.isSupplier || t == BusinessType.home) continue; // sells by invoice, not at the till; see the supplier demo test
      final r = await repo.report(DateTime.now().subtract(const Duration(days: 30)), DateTime.now().add(const Duration(days: 1)));
      expect(r.bills, greaterThan(50));
      expect(r.profitCents, greaterThan(0));
      expect((await repo.config())!.type, t);
    }
  });

  test('invoice numbers, stock, payments, cancel', () async {
    final soap = await addProduct(repo, 'Soap', 160, 10);
    final inv = await repo.saveInvoice(
      kind: InvoiceKind.invoice, customerName: 'Hotel', issueDate: DateTime(2026, 12, 1), dueDate: DateTime(2026, 12, 15),
      lines: [InvoiceLine(productId: soap.id, description: 'Soap', qty: 4, unitPriceCents: 16000, costCents: 12800), InvoiceLine(description: 'Delivery', unitPriceCents: 50000)],
      discountCents: 4000, taxPct: 18, staffId: owner.id,
    );
    expect(inv.number, 'INV-0001');
    expect(inv.subtotalCents, 64000 + 50000);
    expect(inv.taxCents, ((114000 - 4000) * 0.18).round());
    expect(inv.totalCents, 110000 + 19800);
    expect((await repo.stockLevels())[soap.id], 6);
    expect(inv.status, 'Late');

    await repo.addInvoicePayment(inv.id, method: 'bank', amountCents: 50000, staffId: owner.id);
    expect(() => repo.addInvoicePayment(inv.id, method: 'cash', amountCents: 999999, staffId: owner.id), throwsA(isA<PosException>()));
    var now = (await repo.invoice(inv.id))!;
    expect(now.balanceCents, 129800 - 50000);
    expect(now.status, 'Late');

    // Editing puts back the old quantity before taking the new one.
    await repo.saveInvoice(id: inv.id, kind: InvoiceKind.invoice, customerName: 'Hotel', issueDate: DateTime(2026, 12, 1),
        lines: [InvoiceLine(productId: soap.id, description: 'Soap', qty: 2, unitPriceCents: 16000), InvoiceLine(description: 'Delivery', unitPriceCents: 50000)], staffId: owner.id);
    expect((await repo.stockLevels())[soap.id], 8);
    // Paid more than the new total: refused.
    expect(() => repo.saveInvoice(id: inv.id, kind: InvoiceKind.invoice, customerName: 'Hotel', issueDate: DateTime(2026, 12, 1),
        lines: [InvoiceLine(description: 'x', unitPriceCents: 100)], staffId: owner.id), throwsA(isA<PosException>()));

    expect(() => repo.cancelInvoice(inv.id, owner.id, owner.id), throwsA(isA<PosException>()));
    final pay = (await repo.invoicePayments(inv.id)).single;
    await repo.deleteInvoicePayment(pay['id'] as String, owner.id, owner.id);
    await repo.cancelInvoice(inv.id, owner.id, owner.id);
    expect((await repo.stockLevels())[soap.id], 10);
    now = (await repo.invoice(inv.id))!;
    expect(now.status, 'Cancelled');

    final second = await repo.saveInvoice(kind: InvoiceKind.invoice, customerName: 'B', issueDate: DateTime.now(), lines: [InvoiceLine(description: 'x', unitPriceCents: 100)], staffId: owner.id);
    expect(second.number, 'INV-0002');
    await repo.addInvoicePayment(second.id, method: 'cash', amountCents: 100, staffId: owner.id);
    expect((await repo.invoice(second.id))!.status, 'Paid');
  });

  test('quotation becomes an invoice and does not touch stock until then', () async {
    final soap = await addProduct(repo, 'Soap', 160, 10);
    final q = await repo.saveInvoice(kind: InvoiceKind.quotation, customerName: 'Events', issueDate: DateTime.now(),
        lines: [InvoiceLine(productId: soap.id, description: 'Soap', qty: 3, unitPriceCents: 16000)], staffId: owner.id);
    expect(q.number, 'QT-0001');
    expect((await repo.stockLevels())[soap.id], 10);
    expect(() => repo.addInvoicePayment(q.id, method: 'cash', amountCents: 100, staffId: owner.id), throwsA(isA<PosException>()));
    final inv = await repo.convertQuotation(q, owner.id, 14);
    expect(inv.number, 'INV-0001');
    expect(inv.totalCents, 48000);
    expect((await repo.stockLevels())[soap.id], 7);
    expect((await repo.invoice(q.id))!.status, 'Accepted');
    final accepted = (await repo.invoice(q.id))!;
    expect(() => repo.convertQuotation(accepted, owner.id, 14), throwsA(isA<PosException>()));
  });

  test('expenses come out of the cash drawer and the profit', () async {
    final soap = await addProduct(repo, 'Soap', 160, 10);
    final shift = await repo.startShift(owner.id, 500000);
    await repo.completeSale(Cart(lines: [line(soap, 1)]), [PaymentInput('cash', 16000)], staffId: owner.id, shiftId: shift.id);
    await repo.addExpense(category: 'Transport', amountCents: 3000, method: 'cash', shiftId: shift.id, staffId: owner.id);
    await repo.addExpense(category: 'Rent', amountCents: 100000, method: 'bank', shiftId: shift.id, staffId: owner.id);
    expect(await repo.expectedCash(shift), 500000 + 16000 - 3000);
    final today = DateTime.now();
    final r = await repo.report(DateTime(today.year, today.month, today.day), DateTime(today.year, today.month, today.day + 1));
    expect(r.expensesCents, 103000);
    expect(r.profitCents, 16000 - 12800);
    expect(r.netProfitCents, 3200 - 103000);
  });

  test('suppliers are saved and soft deleted', () async {
    final s = await repo.saveSupplier(Supplier(id: newId(), name: 'Lanka Traders', phone: '0771'));
    expect((await repo.suppliers()).single.name, 'Lanka Traders');
    await repo.deleteSupplier(s.id);
    expect(await repo.suppliers(), isEmpty);
  });

  test('several businesses on one phone keep separate data', () async {
    sqfliteFfiInit();
    final dir = Directory.systemTemp.createTempSync('kade');
    addTearDown(() => dir.deleteSync(recursive: true));
    // A shop made by the first version, in kade_pos.db, is picked up as a business.
    final legacy = Repo(await AppDb.open(factory: databaseFactoryFfi, path: '${dir.path}/kade_pos.db'));
    await setupShop(legacy, type: BusinessType.grocery, shopName: 'Old Shop', ownerName: 'O', ownerPin: '1234');
    await legacy.db.close();

    final reg = await BusinessRegistry.open(factory: databaseFactoryFfi, dir: dir.path);
    expect((await reg.list()).map((b) => b.name), ['Old Shop']);
    final cafe = await reg.add('Cafe', BusinessType.restaurant);
    final db = await reg.openDb(cafe);
    final r2 = Repo(db);
    await setupShop(r2, type: BusinessType.restaurant, shopName: 'Cafe', ownerName: 'C');
    expect((await r2.config())!.pinLock, isFalse);
    await addProduct(r2, 'Tea', 60, 0);
    await db.close();

    final oldDb = await reg.openDb((await reg.list()).firstWhere((b) => b.name == 'Old Shop'));
    expect(await Repo(oldDb).products(), isEmpty);
    expect((await Repo(oldDb).config())!.pinLock, isTrue);
    await oldDb.close();

    await reg.remove(cafe);
    expect((await reg.list()).length, 1);
    expect(File('${dir.path}/${cafe.file}').existsSync(), isFalse);
  });

  test('cash receipts are paid at once; credit notes put stock back; each type has its own numbers', () async {
    final soap = await addProduct(repo, 'Soap', 160, 10);
    final rc = await repo.saveInvoice(kind: InvoiceKind.receipt, customerName: 'Home order', issueDate: DateTime.now(),
        lines: [InvoiceLine(productId: soap.id, description: 'Soap', qty: 3, unitPriceCents: 16000)], paidWith: 'qr', staffId: owner.id);
    expect(rc.number, 'RC-0001');
    expect(rc.status, 'Paid');
    expect(rc.paidCents, 48000);
    expect((await repo.stockLevels())[soap.id], 7);
    final cn = await repo.saveInvoice(kind: InvoiceKind.creditNote, customerName: 'Home order', issueDate: DateTime.now(),
        lines: [InvoiceLine(productId: soap.id, description: 'Soap', qty: 1, unitPriceCents: 16000, costCents: 12800)], staffId: owner.id);
    expect(cn.number, 'CN-0001');
    expect((await repo.stockLevels())[soap.id], 8);
    final dn = await repo.saveInvoice(kind: InvoiceKind.delivery, customerName: 'Home order', issueDate: DateTime.now(),
        lines: [InvoiceLine(productId: soap.id, description: 'Soap', qty: 3, unitPriceCents: 16000)], staffId: owner.id);
    expect(dn.number, 'DN-0001');
    expect((await repo.stockLevels())[soap.id], 8, reason: 'delivery notes do not move stock');
    expect(() => repo.addInvoicePayment(dn.id, method: 'cash', amountCents: 1, staffId: owner.id), throwsA(isA<PosException>()));
    final today = DateTime.now();
    final r = await repo.report(DateTime(today.year, today.month, today.day), DateTime(today.year, today.month, today.day + 1));
    expect(r.invoicedCents, 48000 - 16000);
    expect(r.invoicePaidCents, 48000);
    await repo.cancelInvoice(rc.id, owner.id, owner.id);
    expect((await repo.stockLevels())[soap.id], 11);
  });

  test('purchases add stock, update costs, and are owed until paid', () async {
    final soap = await addProduct(repo, 'Soap', 160, 2);
    final shift = await repo.startShift(owner.id, 100000);
    final pur = await repo.savePurchase(
      supplierName: 'Lanka Traders', billRef: 'B-77', date: DateTime.now(), shiftId: shift.id, staffId: owner.id,
      lines: [PurchaseLine(product: soap, description: 'Soap', qty: 24, unitCostCents: 13000), PurchaseLine(description: 'Transport', unitCostCents: 5000)],
      paidCents: 20000, method: 'cash',
    );
    expect(pur.number, 'PUR-0001');
    expect(pur.totalCents, 24 * 13000 + 5000);
    expect(pur.balanceCents, pur.totalCents - 20000);
    expect((await repo.stockLevels())[soap.id], 26);
    expect((await repo.products()).firstWhere((p) => p.id == soap.id).costCents, 13000);
    expect(await repo.expectedCash(shift), 100000 - 20000, reason: 'cash paid to the supplier leaves the drawer');
    expect(await repo.payables(), {'Lanka Traders': pur.balanceCents});
    expect(() => repo.addPurchasePayment(pur.id, method: 'bank', amountCents: pur.balanceCents + 1, staffId: owner.id), throwsA(isA<PosException>()));
    await repo.addPurchasePayment(pur.id, method: 'cheque', amountCents: pur.balanceCents, reference: 'Cheque 123456', staffId: owner.id);
    expect((await repo.purchase(pur.id))!.status, 'Paid');
    expect(await repo.payables(), isEmpty);

    final second = await repo.savePurchase(supplierName: 'Lanka Traders', date: DateTime.now(), staffId: owner.id,
        lines: [PurchaseLine(product: soap, description: 'Soap', qty: 4, unitCostCents: 13000)]);
    await repo.cancelPurchase(second.id, owner.id, owner.id);
    expect((await repo.stockLevels())[soap.id], 26);
    expect(await repo.payables(), isEmpty);
  });

  test('accounts: profit, money in and out by method, owed both ways, cheques', () async {
    final soap = await addProduct(repo, 'Soap', 160, 10);
    await repo.completeSale(Cart(lines: [line(soap, 2)]), [PaymentInput('cash', 32000)], staffId: owner.id);
    final inv = await repo.saveInvoice(kind: InvoiceKind.invoice, customerName: 'Hotel', issueDate: DateTime.now(),
        lines: [InvoiceLine(productId: soap.id, description: 'Soap', qty: 5, unitPriceCents: 20000, costCents: 12800)], taxPct: 10, staffId: owner.id);
    await repo.addInvoicePayment(inv.id, method: 'cheque', amountCents: 60000, note: 'Cheque 000111 · BOC', staffId: owner.id);
    await repo.addExpense(category: 'Rent', amountCents: 50000, method: 'bank', staffId: owner.id);
    await repo.savePurchase(supplierName: 'Lanka Traders', date: DateTime.now(), staffId: owner.id,
        lines: [PurchaseLine(product: soap, description: 'Soap', qty: 10, unitCostCents: 12800)], paidCents: 28000, method: 'cash');

    final n = DateTime.now();
    final a = await repo.accounts(DateTime(n.year, n.month, n.day), DateTime(n.year, n.month, n.day + 1));
    expect(a.tillSales, 32000);
    expect(a.docSales, 100000, reason: 'invoice sales are counted without VAT');
    expect(a.vat, 10000);
    expect(a.income, 132000);
    expect(a.cogs, 7 * 12800);
    expect(a.expenseTotal, 50000);
    expect(a.netProfit, 132000 - 7 * 12800 - 50000);
    expect(a.purchased, 128000);
    expect(a.moneyIn, {'cash': 32000, 'cheque': 60000});
    expect(a.moneyOut, {'bank': 50000, 'cash': 28000});
    expect(a.toCollectInvoices, 110000 - 60000);
    expect(a.toPay, 100000);
    expect(a.stockValue, 13 * 12800);

    final cheques = await repo.cheques();
    expect(cheques.single['status'], 'pending');
    expect(cheques.single['party'], 'Hotel');
    await repo.setChequeStatus(cheques.single['id'] as String, 'cleared', owner.id);
    expect((await repo.cheques()).single['status'], 'cleared');

    final counts = await repo.dashboardCounts();
    expect(counts.products, 1);
    expect(counts.sales, 1);
    expect(counts.docs, 1);
  });

  test('production uses the recipe, adds finished stock and sets the real cost', () async {
    final flour = await repo.saveProduct(Product(id: newId(), name: 'Flour', unit: 'kg', costCents: 23000, priceCents: 0, isMaterial: true, createdAt: nowIso()), openingStock: 100);
    final wrap = await repo.saveProduct(Product(id: newId(), name: 'Wrapper', costCents: 400, priceCents: 0, isMaterial: true, createdAt: nowIso()), openingStock: 1000);
    final biscuit = await repo.saveProduct(Product(id: newId(), name: 'Biscuit', priceCents: 18000, wholesaleCents: 14500, createdAt: nowIso()));
    expect(() => repo.produce(biscuit, 10, staffId: owner.id), throwsA(isA<PosException>()));
    await repo.saveRecipe(biscuit.id, {flour.id: 0.1, wrap.id: 1});
    final run = await repo.produce(biscuit, 200, extraCostCents: 100000, staffId: owner.id);
    expect(run.number, 'PR-0001');
    expect(run.materialCostCents, 200 * (2300 + 400));
    expect(run.unitCostCents, ((200 * 2700 + 100000) / 200).round());
    final levels = await repo.stockLevels();
    expect(levels[flour.id], 80);
    expect(levels[wrap.id], 800);
    expect(levels[biscuit.id], 200);
    expect((await repo.products()).firstWhere((p) => p.id == biscuit.id).costCents, run.unitCostCents);
    expect(biscuit.priceFor('wholesale'), 14500);
    expect(biscuit.priceFor('retail'), 18000);
  });

  test('an order becomes an invoice; the invoice file becomes the shop\'s purchase', () async {
    final biscuit = await addProduct(repo, 'Cream crackers', 180, 500);
    final shop = await repo.saveCustomer(name: 'Kandy Super', priceTier: 'wholesale', route: 'Kandy');
    expect(shop.isShop, isTrue);
    final order = await repo.saveInvoice(kind: InvoiceKind.salesOrder, customerId: shop.id, customerName: shop.name, issueDate: DateTime.now(),
        lines: [InvoiceLine(productId: biscuit.id, description: biscuit.name, qty: 48, unitPriceCents: 14500)], staffId: owner.id);
    expect(order.number, 'SO-0001');
    expect(order.status, 'To deliver');
    expect((await repo.stockLevels())[biscuit.id], 500, reason: 'orders do not move stock');
    expect((await repo.ordersToDeliver()).length, 1);
    final inv = await repo.convertQuotation(order, owner.id, 30);
    expect((await repo.stockLevels())[biscuit.id], 452);
    expect((await repo.ordersToDeliver()), isEmpty);
    await repo.addInvoicePayment(inv.id, method: 'cash', amountCents: 200000, staffId: owner.id);
    final file = await repo.invoiceShareFile((await repo.invoices(kind: InvoiceKind.invoice)).single);

    // The shop's phone.
    final shopRepo = await freshRepo();
    await setupShop(shopRepo, type: BusinessType.grocery, shopName: 'Kandy Super', ownerName: 'Sunil');
    final sunil = (await shopRepo.staff()).single;
    final pur = await shopRepo.importSupplierInvoice(file, staffId: sunil.id);
    expect(pur.supplierName, 'Test');
    expect(pur.billRef, 'INV-0001');
    expect(pur.totalCents, 48 * 14500);
    expect(pur.balanceCents, 48 * 14500 - 200000);
    final added = (await shopRepo.products()).single;
    expect(added.name, 'Cream crackers');
    expect(added.costCents, 14500);
    expect(added.priceCents, 18000, reason: 'uses the supplier\'s suggested retail price');
    expect((await shopRepo.stockLevels())[added.id], 48);
    expect(() => shopRepo.importSupplierInvoice(file, staffId: sunil.id), throwsA(isA<PosException>()), reason: 'no double entry');
  });

  test('supplier demo: shops on routes, ageing, orders, charts', () async {
    final r = await freshRepo();
    await setupShop(r, type: BusinessType.manufacturer, shopName: 'Ceylon Snacks', ownerName: 'Owner', demo: true);
    final cfg = (await r.config())!;
    expect(cfg.features.production && cfg.features.wholesale && cfg.features.orders, isTrue);
    expect(cfg.features.retail, isFalse);
    expect((await r.productionRuns()).length, 4);
    expect((await r.ordersToDeliver()).length, 2);
    final ageing = await r.receivablesAgeing();
    expect(ageing['Over 90 days'], 0);
    expect(ageing['61-90 days'], greaterThan(0));
    expect((await r.topDebtors()).first.$2, greaterThan(0));
    final days = await r.dailySales(14);
    expect(days.length, 14);
    expect(days.fold<int>(0, (s, d) => s + d.$2), greaterThan(0));
    final n = DateTime.now();
    expect((await r.topProducts(DateTime(n.year, n.month - 3), DateTime(n.year, n.month + 1))).length, 4);
  });

  test('typed prices: no stock moves, discount in percent follows the bill, returns one line', () async {
    final staff = (await repo.staff()).first.id;
    final cart = Cart(lines: [
      CartLine(key: 'a', productId: '${typedPrefix}a', name: 'Typed price', unit: 'each', qty: 3, unitPriceCents: 12000),
    ])..billDiscountPct = 10;
    expect(cart.billDiscountCents, 3600);
    cart.lines.add(CartLine(key: 'b', productId: '${typedPrefix}b', name: 'Typed price', unit: 'each', qty: 1, unitPriceCents: 4000));
    expect(cart.billDiscountCents, 4000, reason: '10% of the bigger bill');
    final back = Cart.decode(cart.encode());
    expect((back.billDiscountPct, back.totalCents(0)), (10, 36000));
    cart.billDiscountCents = 1000;
    expect((cart.billDiscountPct, cart.totalCents(0)), (0, 39000));

    final sale = await repo.completeSale(cart, [PaymentInput('cash', 39000)], staffId: staff);
    expect((await repo.stockLevels()).keys.where(isTypedPrice), isEmpty);
    final n = DateTime.now();
    final from = DateTime(n.year, n.month, n.day), to = DateTime(n.year, n.month, n.day + 1);
    expect(await repo.hasUnknownCosts(from, to), isTrue);
    final split = await repo.salesSplit(from, to);
    expect((split.total, split.cash, split.unpaid), (39000, 39000, 0));
    expect((await repo.report(from, to)).top.length, 1, reason: 'typed prices are one line in the report');
    final items = await repo.saleItems(sale.id);
    await repo.returnItems(sale, [(item: items[1], qty: 1)], staffId: staff, approvedBy: staff, reason: 'x');
    expect((await repo.returnedQty(sale.id)).length, 1);
    expect((await repo.recentBills()).map((b) => b.status), ['Return', 'Paid']);
    final st = await repo.stats(from, to);
    expect(st.sales, 39000 - 4000);
    expect(st.topProfit, isEmpty, reason: 'the cost is not known');
    expect(st.byHour.reduce((a, b) => a + b), 35000);
  });

  test('an advance on an order moves to its invoice', () async {
    final staff = (await repo.staff()).first.id;
    final n = DateTime.now();
    final o = await repo.saveInvoice(kind: InvoiceKind.salesOrder, customerName: 'Mrs. Perera', issueDate: n, dueDate: DateTime(n.year, n.month, n.day + 4),
        lines: [InvoiceLine(description: 'Birthday cake', unitPriceCents: 350000, costCents: 210000)], staffId: staff);
    expect(o.payStatus, 'Not paid');
    await repo.addInvoicePayment(o.id, method: 'cash', amountCents: 100000, staffId: staff);
    expect((await repo.ordersToDeliver()).single.payStatus, 'Advance paid');
    await expectLater(repo.addInvoicePayment(o.id, method: 'cash', amountCents: 300000, staffId: staff), throwsA(isA<PosException>()));
    final before = await repo.accounts(DateTime(n.year, n.month), DateTime(n.year, n.month + 1));
    expect((before.inTotal, before.income), (100000, 0), reason: 'the money is in, the sale is not made yet');
    final inv = await repo.convertQuotation((await repo.invoice(o.id))!, staff, 14);
    expect((inv.paidCents, inv.balanceCents), (100000, 250000));
    expect((await repo.invoice(o.id))!.paidCents, 0);
    final after = await repo.accounts(DateTime(n.year, n.month), DateTime(n.year, n.month + 1));
    expect((after.inTotal, after.income, after.grossProfit), (100000, 350000, 140000));
    await expectLater(repo.addInvoicePayment(o.id, method: 'cash', amountCents: 100, staffId: staff), throwsA(isA<PosException>()));
  });

  test('home business demo: orders with and without an advance, low ingredients', () async {
    final r = await freshRepo();
    await setupShop(r, type: BusinessType.home, shopName: 'Sithara Cakes', ownerName: 'Owner', demo: true);
    expect((await r.ordersToDeliver()).map((o) => o.payStatus).toSet(), {'Not paid', 'Advance paid', 'Fully paid'});
    expect((await r.dashboardCounts()).lowStock, 1);
  });

  test('roles: shop, supplier, both, home', () async {
    for (final (role, type) in [(BusinessRole.shop, BusinessType.grocery), (BusinessRole.supplier, BusinessType.grocery), (BusinessRole.both, BusinessType.grocery), (BusinessRole.home, BusinessType.retail)]) {
      final r = await freshRepo();
      await setupShop(r, type: type, shopName: 'X', ownerName: 'Owner', role: role);
      final c = (await r.config())!;
      expect(c.role, role);
      expect(c.type, switch (role) { BusinessRole.supplier => BusinessType.manufacturer, BusinessRole.home => BusinessType.home, _ => BusinessType.grocery });
      expect(c.portal, switch (role) { BusinessRole.shop => Portal.shop, BusinessRole.home => Portal.home, _ => Portal.supplier });
      c.lastPortal = Portal.shop;
      await r.saveConfig(c);
      expect((await r.config())!.portal, switch (role) { BusinessRole.supplier => Portal.supplier, BusinessRole.home => Portal.home, _ => Portal.shop }, reason: 'only "both" can switch');
    }
  });

  test('currency: every country has a flag, older businesses keep their symbol', () {
    expect(countries.first.id, 'lk');
    expect(countries.map((c) => c.id).toSet().length, countries.length);
    for (final c in countries) {
      expect(File('assets/flags/${c.id}.png').existsSync(), isTrue, reason: c.name);
    }
    ShopConfig load(Map<String, dynamic> j) => ShopConfig.fromJson({'features': <String, dynamic>{}, 'style': <String, dynamic>{}, ...j});
    expect(load({}).country, 'lk');
    expect(load({'currency': 'Rs'}).country, 'lk');
    final typed = load({'currency': 'kr'});
    expect((typed.country, typed.currency), ('', 'kr'));
    final india = load(jsonDecode(jsonEncode(load({'currency': '₹', 'country': 'in'}).toJson())) as Map<String, dynamic>);
    expect((india.country, india.currency), ('in', '₹'));
  });

  test('WhatsApp numbers use the country of the business', () {
    expect(waNumber('077 123 4567', 'lk'), '94771234567');
    expect(waNumber('77 123 4567', 'lk'), '94771234567');
    expect(waNumber('+94 77 123 4567', 'lk'), '94771234567');
    expect(waNumber('0094771234567', 'lk'), '94771234567');
    expect(waNumber('91234 56789', 'in'), '919123456789');
    expect(waNumber('+94 77 123 4567', 'in'), '94771234567');
    expect(waNumber('9123 4567', 'sg'), '6591234567');
    expect(waNumber('0771234567', ''), '0771234567');
  });

  test('files are named with the business first', () {
    final day = DateTime(2026, 12, 3);
    expect(businessFileName('Lanka Mini Mart', 'Tax invoice', number: 'INV-0001', date: day), 'Lanka_Mini_Mart_Tax_invoice_INV-0001_2026-12-03');
    expect(businessFileName("Perera & Sons (Pvt) Ltd.", 'Bill', number: 'INV/26/0007', date: day), 'Perera_Sons_Pvt_Ltd_Bill_INV_26_0007_2026-12-03');
    expect(businessFileName('ලංකා කඩේ', 'Bill', number: 'A-1'), 'ලංකා_කඩේ_Bill_A-1');
    expect(businessFileName('', 'Bill'), 'Bill');
    expect(businessFileName('A' * 60, 'Bill'), '${'A' * 40}_Bill');
  });

  test('customer details and reminder text', () async {
    final c = await repo.saveCustomer(name: 'Kandy Super', phone: '0812 223 344', contactPerson: 'Fathima', taxNo: 'PV 1', payDays: 30, note: 'Tuesdays', route: 'Kandy', priceTier: 'wholesale');
    final back = (await repo.customers()).firstWhere((x) => x.id == c.id);
    expect((back.contactPerson, back.taxNo, back.payDays, back.note, back.route, back.isShop), ('Fathima', 'PV 1', 30, 'Tuesdays', 'Kandy', true));
  });

  test('stock alerts: pace of sales, custom levels and suggested order', () async {
    final soap = await addProduct(repo, 'Soap', 160, 100);
    await addProduct(repo, 'Rice', 260, 0, weight: true);
    await repo.completeSale(Cart(lines: [line(soap, 60)]), [PaymentInput('cash', 60 * 16000)], staffId: owner.id);
    final c = (await repo.config())!;
    expect((await repo.dailyUsage())[soap.id], closeTo(2, 0.001));

    var alerts = await repo.stockAlerts(c);
    expect(alerts.map((a) => a.product.name), ['Rice'], reason: 'soap lasts 20 days, more than the 7-day warning');
    expect(alerts.single.status, StockStatus.out);

    c.planDays = 30;
    alerts = await repo.stockAlerts(c);
    final s = alerts.firstWhere((a) => a.product.id == soap.id);
    expect(s.status, StockStatus.soon);
    expect(s.label, 'Runs out in 20 days');

    await repo.setReorderLevels([soap.id], 50);
    c.planDays = 0;
    alerts = await repo.stockAlerts(c);
    final low = alerts.firstWhere((a) => a.product.id == soap.id);
    expect(low.status, StockStatus.low);
    expect(low.suggestOrder, 50 + 2 * 30 - 40);
    expect((await repo.dashboardCounts()).lowStock, 2);
  });

  test('no number tricks that break in the browser', () {
    // In JavaScript a shift keeps only 32 bits, so 1 << 52 is 0. It once made every bill total Rs 0.00 on the web.
    final shift = RegExp(r'\d\s*<<\s*(3[1-9]|[4-9]\d)');
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      expect(shift.hasMatch(f.readAsStringSync()), isFalse, reason: f.path);
    }
  });
}
