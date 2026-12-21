import 'package:flutter_test/flutter_test.dart';
import 'package:kade_pos/data/db.dart';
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
      expect((await repo.products()).length, greaterThan(10));
      final r = await repo.report(DateTime.now().subtract(const Duration(days: 30)), DateTime.now().add(const Duration(days: 1)));
      expect(r.bills, greaterThan(50));
      expect(r.profitCents, greaterThan(0));
      expect((await repo.config())!.type, t);
    }
    expect(await repo.staffByPin('0000'), isNotNull);
  });
}
