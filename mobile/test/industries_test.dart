import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kade_pos/data/industries.dart';
import 'package:kade_pos/data/industry_list.dart';
import 'package:kade_pos/data/models.dart';
import 'package:kade_pos/data/picture_words.dart';
import 'package:kade_pos/data/photo_words.dart';
import 'package:kade_pos/data/pictures.dart';
import 'package:kade_pos/data/repo.dart';
import 'package:kade_pos/data/db.dart';
import 'package:kade_pos/data/setup.dart';
import 'package:kade_pos/ui/l10n.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test('every industry is complete', () {
    final wrongUnits = <String>{};
    expect({for (final i in industries) i.id}.length, industries.length);
    final switches = Features().toJson().keys.toSet();
    for (final i in industries) {
      expect(switches.containsAll({...i.on, ...i.off}), isTrue, reason: i.id);
      expect(industryCosts.containsKey(i.id), isTrue, reason: '${i.id} has its own costs');
      if (i.id == 'other' || i.id == 'makeOther') continue;
      final list = i.readyList(materials: true);
      final names = [for (final (_, l) in list) for (final x in l) if (!x.material) x.name];
      expect(names.length, greaterThan(3), reason: i.id);
      expect(names.toSet().length, names.length, reason: '${i.id} has a name twice');
      for (final (_, l) in list) {
        for (final x in l) {
          if (!x.material && !i.units.contains(x.unit)) wrongUnits.add('${i.id} ${x.unit}');
        }
      }
    }
    expect(wrongUnits, isEmpty);
  });

  test('every industry reads in Sinhala and Tamil', () {
    addTearDown(() => appLang = AppLang.en);
    for (final l in [AppLang.si, AppLang.ta]) {
      appLang = l;
      for (final (g, _) in photoWords) {
        expect(tr(g), isNot(g), reason: '${l.name}: $g');
      }
      for (final i in industries) {
        for (final w in [i.group, for (final (g, _) in i.readyList()) g, i.label, i.hint, ...usualCosts(i), for (final d in [...i.details, ...i.bill]) d.label]) {
          if (w == 'IMEI number') continue;
          expect(tr(w), isNot(w), reason: '${l.name}: $w');
        }
      }
    }
  });

  test('every ready item has a picture that is in the app', () {
    for (final (_, pics) in pictureWords) {
      for (final id in pics.keys) {
        expect(File(pictureAsset(id)).existsSync(), isTrue, reason: id);
      }
    }
    for (final i in industries) {
      for (final (_, l) in i.readyList(materials: true)) {
        for (final x in l) {
          expect(pictureFor(x.name), isNotNull, reason: '${i.id} ${x.name}');
        }
      }
    }
    expect(pictureFor('Special fish bun'), pictureFor('Bun'), reason: 'the last word says what it is');
    expect(pictureFor('Dog food'), pictureFor('Puppy'));
    expect(pictureFor('Cup cakes (box of 12)'), pictureFor('Cup cake'));
    expect(pictureFor('බිත්තර'), pictureFor('Eggs'), reason: 'typed in Sinhala');
    expect(pictureFor('Qwerty'), isNull);
  });

  test('photos to choose from are in the app, named, and found by an item\'s name', () {
    final credits = {for (final l in File('assets/photos/CREDITS.txt').readAsLinesSync()) int.parse(l.split('|').first): l.split('|')};
    for (final (_, rows) in photoWords) {
      for (final (_, ids) in rows) {
        for (final id in ids) {
          expect(File(photoAsset(id)).existsSync(), isTrue, reason: '$id');
          expect(credits[id], hasLength(4), reason: '$id');
        }
      }
    }
    expect(photosFor('Special fish bun'), photosFor('Bun'));
    expect(photosFor('බිත්තර'), photosFor('Eggs'));
    expect(photosFor('Qwerty'), isEmpty);
    expect(wordsMatch('ice', 'rice'), isFalse);
    expect(wordsMatch('ice', 'ice cream'), isTrue);
    final names = {for (final i in industries) for (final (_, l) in i.readyList(materials: true)) for (final x in l) x.name};
    final none = [for (final n in names) if (photosFor(n).isEmpty) n]..sort();
    // ignore: avoid_print
    print('${names.length - none.length} of ${names.length} ready items have a photo. None for: ${none.join(', ')}');
    expect(none.length, lessThan(names.length * 0.3));
  });

  test('a changed ready list is kept, and another industry starts afresh', () {
    final c = ShopConfig(type: BusinessType.retail, features: Features(), shopName: 'Test', industry: 'bakery');
    final l = c.ownReadyList;
    l.first.$2[0] = (name: 'Big loaf', local: '', unit: 'each', counted: true, material: false, photo: 'AAAA');
    c.ownReadyList = l;
    final back = ShopConfig.fromJson(jsonDecode(jsonEncode(c.toJson())) as Map<String, dynamic>);
    expect(back.ownReadyList.first.$2.first, l.first.$2.first);
    back.useIndustry(industryById('clothes'), BusinessRole.shop);
    expect(back.readyList, isNull);
  });

  test('each one sets the app up its own way', () async {
    sqfliteFfiInit();
    for (final i in industries) {
      final db = await AppDb.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
      final repo = Repo(db);
      final role = i.type == BusinessType.home ? BusinessRole.home : i.roles.first;
      await setupShop(repo, type: i.type, industry: i, shopName: 'Test', ownerName: 'Owner', role: role, barcodes: false);
      final c = (await repo.config())!;
      expect((c.line.id, c.role, c.lowStockDefault, c.features.barcode), (i.id, role, i.low, false), reason: i.id);
      for (final k in i.on) {
        expect(c.features.toJson()[k], isTrue, reason: '${i.id} $k');
      }
      await db.close();
    }
  });

  test('bill to bill: no date on the bill, and old bills are paid oldest first', () async {
    sqfliteFfiInit();
    final db = await AppDb.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
    addTearDown(db.close);
    final repo = Repo(db);
    await setupShop(repo, type: BusinessType.manufacturer, industry: industryById('drinks'), shopName: 'Test', ownerName: 'Owner', role: BusinessRole.supplier);
    final me = (await repo.staff()).first.id;
    final shop = await repo.saveCustomer(name: 'Shop');
    final dated = await repo.saveCustomer(name: 'Dated shop', payDays: 30);
    Future<Invoice> bill(Customer c, int rupees) async => repo.convertQuotation(
        await repo.saveInvoice(kind: InvoiceKind.salesOrder, customerId: c.id, customerName: c.name, issueDate: DateTime.now(), lines: [InvoiceLine(description: 'Soda', unitPriceCents: rupees * 100)], details: {'Lorry or van number': 'LX 1'}, staffId: me), me, 14);
    final one = await bill(shop, 100), two = await bill(shop, 200), three = await bill(shop, 300);
    expect((one.dueDate, one.details['How to pay'], one.details['Lorry or van number']), (null, 'Bill to bill', 'LX 1'));
    expect((await bill(dated, 50)).dueDate, isNotNull);
    final old = await repo.unpaidBills(shop.id, before: three);
    expect([for (final b in old) b.id], [one.id, two.id]);
    await repo.payOldBills(old, 25000, method: 'cash', staffId: me);
    expect([for (final b in await repo.unpaidBills(shop.id)) b.balanceCents], [5000, 30000]);
    expect(() => repo.payOldBills(old, 9000000, method: 'cash', staffId: me), throwsA(isA<PosException>()));
  });

  test('items and bills from the version before this one are kept', () async {
    sqfliteFfiInit();
    final dir = await Directory.systemTemp.createTemp('kade');
    addTearDown(() => dir.delete(recursive: true));
    final path = '${dir.path}/old.db';
    final old = await databaseFactoryFfi.openDatabase(path,
        options: OpenDatabaseOptions(
            version: 5,
            onCreate: (db, _) async {
              for (final s in [...AppDb.schema, ...AppDb.customerColumns, ...AppDb.schemaV2, ...AppDb.schemaV3, ...AppDb.schemaV4, ...AppDb.schemaV5]) {
                await db.execute(s);
              }
            }));
    await old.insert('products', {'id': 'p1', 'name': 'Curd', 'price_cents': 90000, 'created_at': '2026-12-01T00:00:00', 'updated_at': '2026-12-01T00:00:00'});
    await old.close();
    final db = await AppDb.open(factory: databaseFactoryFfi, path: path);
    final p = (await Repo(db).products()).single;
    expect((p.name, p.priceCents, p.details.isEmpty), ('Curd', 90000, true));
    await db.close();
  });

  test('monthly costs count once in their own month and can be changed', () async {
    sqfliteFfiInit();
    final db = await AppDb.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
    addTearDown(db.close);
    final repo = Repo(db);
    await setupShop(repo, type: BusinessType.retail, shopName: 'Test', ownerName: 'Owner');
    final me = (await repo.staff()).first.id;
    final m = DateTime(2026, 11), next = DateTime(2026, 12);
    await repo.saveMonthlyCosts(m, {'Rent': 3000000, 'Water': 50000, 'Gas': 0}, me);
    await repo.saveMonthlyCosts(m, {'Rent': 3200000, 'Water': 0}, me);
    expect(await repo.monthlyCosts(m), {'Rent': 3200000});
    expect((await repo.accounts(m, next)).expenses, {'Rent': 3200000});
    expect((await repo.accounts(next, DateTime(2027))).expenseTotal, 0);
  });
}
