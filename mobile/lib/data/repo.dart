import 'dart:math';
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import 'db.dart';
import 'industries.dart';
import 'models.dart';

const _uuid = Uuid();
String newId() => _uuid.v4();
String nowIso() => DateTime.now().toUtc().toIso8601String();

class PosException implements Exception {
  final String message;
  PosException(this.message);
  @override
  String toString() => message;
}

/// All reads and writes of shop data. Every multi-row change runs in one SQLite transaction.
class Repo {
  final Database db;
  Repo(this.db);

  // ---------------- Config ----------------

  Future<ShopConfig?> config() async {
    final r = await db.query('settings', where: 'key = ?', whereArgs: ['config']);
    if (r.isEmpty) return null;
    return ShopConfig.fromJson(jsonDecode(r.first['value'] as String) as Map<String, dynamic>);
  }

  Future<void> saveConfig(ShopConfig c, [DatabaseExecutor? ex]) async {
    await (ex ?? db).insert('settings', {'key': 'config', 'value': jsonEncode(c.toJson())},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// The business logo (PNG or JPEG bytes) printed on invoices.
  Future<Uint8List?> logo() async {
    final r = await db.query('settings', where: 'key = ?', whereArgs: ['logo']);
    if (r.isEmpty) return null;
    return base64Decode(r.first['value'] as String);
  }

  Future<void> saveLogo(Uint8List? bytes) async {
    if (bytes == null) {
      await db.delete('settings', where: 'key = ?', whereArgs: ['logo']);
    } else {
      await db.insert('settings', {'key': 'logo', 'value': base64Encode(bytes)}, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  // ---------------- Staff and PINs ----------------

  static String hashPin(String pin, String staffId) => sha256.convert(utf8.encode('kade-pin:$staffId:$pin')).toString();

  Future<List<Staff>> staff() async => (await db.query('staff', orderBy: 'name')).map(Staff.fromMap).toList();

  Future<Staff?> staffByPin(String pin) async {
    for (final s in await staff()) {
      if (s.active && s.pinHash == hashPin(pin, s.id)) return s;
    }
    return null;
  }

  Future<void> saveStaff({String? id, required String name, required Role role, String? pin, required bool active, required double maxDiscountPct}) async {
    final sid = id ?? newId();
    if (pin != null && pin.isNotEmpty) {
      final clash = await staffByPin(pin);
      if (clash != null && clash.id != sid) throw PosException('Another person already uses that PIN');
    }
    final existing = id == null ? null : (await db.query('staff', where: 'id = ?', whereArgs: [id])).firstOrNull;
    if (existing != null && existing['role'] == 'owner' && (role != Role.owner || !active)) {
      final owners = (await staff()).where((s) => s.role == Role.owner && s.active).length;
      if (owners <= 1) throw PosException('The shop needs at least one owner');
    }
    await db.insert(
      'staff',
      Staff(
        id: sid, name: name, role: role,
        pinHash: (pin != null && pin.isNotEmpty) ? hashPin(pin, sid) : (existing?['pin_hash'] as String?) ?? '',
        active: active, maxDiscountPct: maxDiscountPct, createdAt: (existing?['created_at'] as String?) ?? nowIso(),
      ).toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---------------- Catalogue ----------------

  Future<List<Category>> categories() async => (await db.query('categories', orderBy: 'sort, name')).map(Category.fromMap).toList();

  Future<Category> saveCategory({String? id, required String name, int? sort, int color = 0}) async {
    final c = Category(id: id ?? newId(), name: name, sort: sort ?? (await categories()).length, color: color);
    await db.insert('categories', c.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
    return c;
  }

  Future<void> deleteCategory(String id) async {
    await db.transaction((t) async {
      await t.update('products', {'category_id': null}, where: 'category_id = ?', whereArgs: [id]);
      await t.delete('categories', where: 'id = ?', whereArgs: [id]);
    });
  }

  Future<List<Product>> products({bool includeHidden = true}) async {
    final rows = await db.query('products', where: includeHidden ? 'deleted = 0' : 'deleted = 0 AND active = 1', orderBy: 'name COLLATE NOCASE');
    return rows.map(Product.fromMap).toList();
  }

  Future<Product?> productByBarcode(String code) async {
    final r = await db.query('products', where: 'barcode = ? AND deleted = 0', whereArgs: [code], limit: 1);
    return r.isEmpty ? null : Product.fromMap(r.first);
  }

  Future<Product> saveProduct(Product p, {double openingStock = 0}) async {
    if (p.barcode.isNotEmpty) {
      final clash = await productByBarcode(p.barcode);
      if (clash != null && clash.id != p.id) throw PosException('Barcode already used by ${clash.name}');
    }
    await db.transaction((t) async {
      await t.insert('products', {...p.toMap(), 'updated_at': nowIso(), 'deleted': 0}, conflictAlgorithm: ConflictAlgorithm.replace);
      if (openingStock != 0) await _move(t, p.id, openingStock, 'opening', null, 'Opening stock');
    });
    return p;
  }

  Future<void> deleteProduct(String id) => db.update('products', {'deleted': 1, 'updated_at': nowIso()}, where: 'id = ?', whereArgs: [id]);

  // ---------------- Stock (a log of movements; the level is their sum) ----------------

  Future<void> _move(DatabaseExecutor t, String productId, double qty, String reason, String? sourceId, String note, [String? at]) async {
    if (isTypedPrice(productId)) return; // only a price was typed: there is no item to count
    await t.insert('stock_movements', {
      'id': newId(), 'product_id': productId, 'qty': round3(qty), 'reason': reason, 'source_id': sourceId, 'note': note,
      'created_at': at ?? nowIso(),
    });
  }

  Future<Map<String, double>> stockLevels() async {
    final rows = await db.rawQuery('SELECT product_id, SUM(qty) AS q FROM stock_movements GROUP BY product_id');
    return {for (final r in rows) r['product_id'] as String: round3((r['q'] as num).toDouble())};
  }

  /// How much of each item went out (sold, invoiced, used in production) per day over the last [days] days.
  Future<Map<String, double>> dailyUsage({int days = 30}) async {
    final since = DateTime.now().toUtc().subtract(Duration(days: days)).toIso8601String();
    final rows = await db.rawQuery(
        "SELECT product_id, -SUM(qty) AS q FROM stock_movements WHERE qty < 0 AND reason NOT IN ('adjustment', 'wastage', 'opening') AND created_at >= ? GROUP BY product_id",
        [since]);
    return {for (final r in rows) r['product_id'] as String: (r['q'] as num).toDouble() / days};
  }

  /// Items that are out, below their "Low stock at" level, or will run out within [ShopConfig.planDays]
  /// at the pace they sell. Most urgent first.
  Future<List<StockAlert>> stockAlerts(ShopConfig? c) async {
    // Materials are hidden from selling but still run out.
    final ps = (await products()).where((p) => p.trackStock && (p.active || p.isMaterial)).toList();
    final levels = await stockLevels();
    final usage = await dailyUsage();
    final out = <StockAlert>[];
    for (final p in ps) {
      final a = StockAlert.of(p, levels[p.id] ?? 0, usage[p.id] ?? 0, c);
      if (a.status != StockStatus.ok) out.add(a);
    }
    out.sort((a, b) => a.status.index != b.status.index ? a.status.index.compareTo(b.status.index) : a.daysLeft.compareTo(b.daysLeft));
    return out;
  }

  /// Items still in stock whose best before date is at most [days] away, the soonest first.
  Future<List<Product>> goingOutOfDate(int days) async {
    final left = await stockLevels();
    return (await products()).where((p) => (p.daysFresh ?? days + 1) <= days && (!p.trackStock || (left[p.id] ?? 0) > 0)).toList()..sort((a, b) => a.daysFresh!.compareTo(b.daysFresh!));
  }

  /// Sets "Low stock at" for many items at once.
  Future<void> setReorderLevels(Iterable<String> productIds, double level) async {
    await db.transaction((t) async {
      for (final id in productIds) {
        await t.update('products', {'reorder_level': level, 'updated_at': nowIso()}, where: 'id = ?', whereArgs: [id]);
      }
    });
  }

  Future<void> receiveStock(List<({Product product, double qty, int costCents})> lines, String supplier, String invoice, String staffId, {bool updateCost = true}) async {
    if (lines.isEmpty) throw PosException('Add at least one item');
    final id = newId();
    await db.transaction((t) async {
      for (final l in lines) {
        await _move(t, l.product.id, l.qty, 'purchase', id, [supplier, invoice].where((s) => s.isNotEmpty).join(' · '));
        if (updateCost && l.costCents > 0 && l.costCents != l.product.costCents) {
          await t.update('products', {'cost_cents': l.costCents, 'updated_at': nowIso()}, where: 'id = ?', whereArgs: [l.product.id]);
        }
      }
      await _audit(t, staffId, null, 'receive', '${lines.length} items${supplier.isNotEmpty ? ' from $supplier' : ''}');
    });
  }

  Future<void> adjustStock(Product p, double delta, String reason, String note, String staffId) async {
    if (delta == 0) return;
    await db.transaction((t) async {
      await _move(t, p.id, delta, reason, null, note);
      await _audit(t, staffId, null, reason, '${p.name}: ${delta > 0 ? '+' : ''}${round3(delta)} $note');
    });
  }

  Future<List<Map<String, Object?>>> stockHistory({int limit = 200}) => db.rawQuery(
      "SELECT m.*, p.name FROM stock_movements m LEFT JOIN products p ON p.id = m.product_id WHERE m.reason != 'sale' ORDER BY m.created_at DESC LIMIT ?",
      [limit]);

  // ---------------- Customers and the credit book ----------------

  Future<List<Customer>> customers() async =>
      (await db.query('customers', where: 'deleted = 0', orderBy: 'name COLLATE NOCASE')).map(Customer.fromMap).toList();

  Future<Customer> saveCustomer({String? id, required String name, String phone = '', String email = '', String address = '', int creditLimitCents = 0, String priceTier = 'retail', String route = '',
      String contactPerson = '', String taxNo = '', int payDays = 0, String note = ''}) async {
    final existing = id == null ? null : (await db.query('customers', where: 'id = ?', whereArgs: [id])).firstOrNull;
    final c = Customer(id: id ?? newId(), name: name, phone: phone, email: email, address: address, creditLimitCents: creditLimitCents, createdAt: (existing?['created_at'] as String?) ?? nowIso(), priceTier: priceTier, route: route,
        contactPerson: contactPerson, taxNo: taxNo, payDays: payDays, note: note);
    await db.insert('customers', {...c.toMap(), 'deleted': 0}, conflictAlgorithm: ConflictAlgorithm.replace);
    return c;
  }

  Future<Map<String, int>> customerBalances() async {
    final rows = await db.rawQuery('SELECT customer_id, SUM(amount_cents) AS b FROM customer_ledger GROUP BY customer_id');
    return {for (final r in rows) r['customer_id'] as String: (r['b'] as num).toInt()};
  }

  Future<int> customerBalance(String id) async {
    final r = await db.rawQuery('SELECT COALESCE(SUM(amount_cents), 0) AS b FROM customer_ledger WHERE customer_id = ?', [id]);
    return (r.first['b'] as num).toInt();
  }

  Future<List<Map<String, Object?>>> ledger(String customerId) =>
      db.query('customer_ledger', where: 'customer_id = ?', whereArgs: [customerId], orderBy: 'created_at');

  Future<void> recordRepayment(String customerId, int cents, String staffId, String customerName, {String method = 'cash', String reference = ''}) async {
    if (cents <= 0) throw PosException('Enter an amount');
    await db.transaction((t) async {
      await t.insert('customer_ledger', {
        'id': newId(), 'customer_id': customerId, 'amount_cents': -cents, 'sale_id': null, 'method': method,
        'note': reference.isEmpty ? 'Repayment (${paymentLabels[method] ?? method})' : 'Repayment (${paymentLabels[method] ?? method}: $reference)', 'created_at': nowIso(),
      });
      await _audit(t, staffId, null, 'credit_repayment', '$customerName paid ${fromCents(cents)}');
    });
  }

  // ---------------- Sales ----------------

  Future<String> _nextBillNo(DatabaseExecutor t) async {
    final r = await t.query('settings', where: 'key = ?', whereArgs: ['config']);
    final c = ShopConfig.fromJson(jsonDecode(r.first['value'] as String) as Map<String, dynamic>);
    final no = '${c.billPrefix}-${c.nextBillNo.toString().padLeft(6, '0')}';
    c.nextBillNo++;
    await saveConfig(c, t);
    return no;
  }

  /// Saves a finished bill, its lines, payments, stock and credit entries together.
  Future<Sale> completeSale(Cart cart, List<PaymentInput> payments, {required String staffId, String? shiftId, double servicePct = 0, String? at}) async {
    if (cart.isEmpty) throw PosException('The bill is empty');
    final total = cart.totalCents(servicePct);
    final paid = payments.fold(0, (s, p) => s + p.amountCents);
    if (paid < total) throw PosException('Payment is less than the bill total');
    final credit = payments.where((p) => p.method == 'credit').fold(0, (s, p) => s + p.amountCents);
    if (credit > 0 && cart.customerId == null) throw PosException('Choose a customer for a credit sale');
    if (payments.any((p) => p.method != 'cash' && p.amountCents > total)) throw PosException('Only cash can be more than the bill');

    final when = at ?? nowIso();
    final saleId = newId();
    late Map<String, Object?> saleRow;
    await db.transaction((t) async {
      saleRow = {
        'id': saleId, 'bill_no': await _nextBillNo(t), 'created_at': when, 'staff_id': staffId, 'shift_id': shiftId,
        'customer_id': cart.customerId, 'table_name': cart.tableName, 'order_type': cart.tableName.isEmpty ? '' : 'table',
        'subtotal_cents': cart.subtotalCents, 'discount_cents': cart.discountCents, 'service_cents': cart.serviceCents(servicePct),
        'total_cents': total, 'status': 'completed', 'original_sale_id': null, 'void_reason': null, 'approved_by': null, 'note': encodeDetails(cart.details),
      };
      await t.insert('sales', saleRow);
      var lineNo = 1;
      for (final l in cart.lines) {
        await t.insert('sale_items', {
          'id': newId(), 'sale_id': saleId, 'line_no': lineNo++, 'product_id': l.productId, 'name': l.name, 'name_local': l.nameLocal,
          'qty': l.qty, 'unit': l.unit, 'unit_price_cents': l.unitPriceCents, 'cost_cents': l.costCents,
          'discount_cents': l.discountCents, 'line_total_cents': l.totalCents, 'note': l.note,
        });
        await _move(t, l.productId, -l.qty, 'sale', saleId, '', when);
      }
      // Change comes only from cash, and from the last cash payment.
      var over = paid - total;
      for (final p in payments.reversed) {
        var change = 0;
        if (p.method == 'cash' && over > 0) {
          change = over < p.amountCents ? over : p.amountCents;
          over -= change;
        }
        await t.insert('payments', {
          'id': newId(), 'sale_id': saleId, 'method': p.method, 'amount_cents': p.amountCents - change,
          'tendered_cents': p.amountCents, 'change_cents': change, 'reference': p.reference, 'created_at': when,
        });
      }
      if (credit > 0) {
        await t.insert('customer_ledger', {
          'id': newId(), 'customer_id': cart.customerId, 'amount_cents': credit, 'sale_id': saleId,
          'note': 'Bill ${saleRow['bill_no']}', 'created_at': when,
        });
      }
      if (cart.openOrderId != null) await t.delete('open_orders', where: 'id = ?', whereArgs: [cart.openOrderId]);
    });
    return Sale(saleRow);
  }

  Future<Sale?> sale(String id) async {
    final r = await db.query('sales', where: 'id = ?', whereArgs: [id]);
    return r.isEmpty ? null : Sale(r.first);
  }

  Future<List<SaleItem>> saleItems(String saleId) async =>
      (await db.query('sale_items', where: 'sale_id = ?', whereArgs: [saleId], orderBy: 'line_no')).map(SaleItem.new).toList();

  Future<List<Payment>> salePayments(String saleId) async =>
      (await db.query('payments', where: 'sale_id = ?', whereArgs: [saleId])).map(Payment.new).toList();

  Future<List<Sale>> salesBetween(DateTime from, DateTime to) async => (await db.query('sales',
          where: 'created_at >= ? AND created_at < ?', whereArgs: [from.toUtc().toIso8601String(), to.toUtc().toIso8601String()], orderBy: 'created_at DESC'))
      .map(Sale.new)
      .toList();

  Future<List<Sale>> findBills(String q) async =>
      (await db.query('sales', where: 'bill_no LIKE ?', whereArgs: ['%$q%'], orderBy: 'created_at DESC', limit: 100)).map(Sale.new).toList();

  /// Cancel a bill: stock goes back, credit is reversed, and the void is logged.
  Future<void> voidSale(String saleId, String staffId, String approvedBy, String reason) async {
    await db.transaction((t) async {
      final s = Sale((await t.query('sales', where: 'id = ?', whereArgs: [saleId])).first);
      if (s.status != 'completed') throw PosException('Only a completed bill can be voided');
      final returns = Sqflite.firstIntValue(await t.rawQuery('SELECT COUNT(*) FROM sales WHERE original_sale_id = ?', [saleId])) ?? 0;
      if (returns > 0) throw PosException('This bill has returns. Use a return instead.');
      for (final it in (await t.query('sale_items', where: 'sale_id = ?', whereArgs: [saleId])).map(SaleItem.new)) {
        await _move(t, it.productId, it.qty, 'void', saleId, reason);
      }
      for (final e in await t.query('customer_ledger', where: 'sale_id = ?', whereArgs: [saleId])) {
        await t.insert('customer_ledger', {
          'id': newId(), 'customer_id': e['customer_id'], 'amount_cents': -(e['amount_cents'] as int), 'sale_id': saleId,
          'note': 'Void of ${s.billNo}', 'created_at': nowIso(),
        });
      }
      await t.update('sales', {'status': 'voided', 'void_reason': reason, 'approved_by': approvedBy}, where: 'id = ?', whereArgs: [saleId]);
      await _audit(t, staffId, approvedBy, 'void', '${s.billNo}: $reason');
    });
  }

  Future<Map<String, double>> returnedQty(String originalId) async {
    final rows = await db.rawQuery(
        'SELECT i.product_id, SUM(-i.qty) AS q FROM sale_items i JOIN sales s ON s.id = i.sale_id WHERE s.original_sale_id = ? GROUP BY i.product_id',
        [originalId]);
    return {for (final r in rows) r['product_id'] as String: (r['q'] as num).toDouble()};
  }

  /// Return some items from a past bill. Creates a new "return" bill with negative lines.
  Future<Sale> returnItems(Sale original, List<({SaleItem item, double qty})> lines, {required String staffId, required String approvedBy, String? shiftId, required String reason}) async {
    final picked = lines.where((l) => l.qty > 0).toList();
    if (picked.isEmpty) throw PosException('Choose at least one item to return');
    final already = await returnedQty(original.id);
    for (final l in picked) {
      final left = l.item.qty - (already[l.item.productId] ?? 0);
      if (l.qty > left + 1e-9) throw PosException('Only ${round3(left)} of ${l.item.name} can be returned');
    }
    final paidByCredit = (await salePayments(original.id)).any((p) => p.method == 'credit');
    final saleId = newId();
    late Map<String, Object?> row;
    await db.transaction((t) async {
      var total = 0;
      for (final l in picked) {
        total += (l.item.lineTotalCents * l.qty / l.item.qty).round();
      }
      row = {
        'id': saleId, 'bill_no': await _nextBillNo(t), 'created_at': nowIso(), 'staff_id': staffId, 'shift_id': shiftId,
        'customer_id': original.customerId, 'table_name': '', 'order_type': '', 'subtotal_cents': -total, 'discount_cents': 0,
        'service_cents': 0, 'total_cents': -total, 'status': 'return', 'original_sale_id': original.id, 'void_reason': reason,
        'approved_by': approvedBy, 'note': '',
      };
      await t.insert('sales', row);
      var n = 1;
      for (final l in picked) {
        final value = (l.item.lineTotalCents * l.qty / l.item.qty).round();
        await t.insert('sale_items', {
          ...l.item.m, 'id': newId(), 'sale_id': saleId, 'line_no': n++, 'qty': -l.qty, 'discount_cents': 0, 'line_total_cents': -value,
        });
        await _move(t, l.item.productId, l.qty, 'return', saleId, reason);
      }
      final method = paidByCredit && original.customerId != null ? 'credit' : 'cash';
      await t.insert('payments', {
        'id': newId(), 'sale_id': saleId, 'method': method, 'amount_cents': -total, 'tendered_cents': 0, 'change_cents': 0,
        'reference': 'refund', 'created_at': nowIso(),
      });
      if (method == 'credit') {
        await t.insert('customer_ledger', {
          'id': newId(), 'customer_id': original.customerId, 'amount_cents': -total, 'sale_id': saleId,
          'note': 'Return on ${original.billNo}', 'created_at': nowIso(),
        });
      }
      await _audit(t, staffId, approvedBy, 'return', '${row['bill_no']} returns items from ${original.billNo}: $reason');
    });
    return Sale(row);
  }

  // ---------------- Open orders (held bills and table orders) ----------------

  Future<List<Map<String, Object?>>> openOrders() => db.query('open_orders', orderBy: 'created_at');

  Future<String> saveOpenOrder(Cart cart, {String? label}) async {
    final id = cart.openOrderId ?? newId();
    final existing = (await db.query('open_orders', where: 'id = ?', whereArgs: [id])).firstOrNull;
    await db.insert(
      'open_orders',
      {
        'id': id, 'label': label ?? (cart.tableName.isNotEmpty ? cart.tableName : 'Held bill'), 'table_name': cart.tableName,
        'cart_json': cart.encode(), 'created_at': (existing?['created_at'] as String?) ?? nowIso(), 'updated_at': nowIso(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return id;
  }

  Future<void> deleteOpenOrder(String id) => db.delete('open_orders', where: 'id = ?', whereArgs: [id]);

  // ---------------- Shifts ----------------

  Future<Shift?> openShift() async {
    final r = await db.query('shifts', where: 'closed_at IS NULL', limit: 1);
    return r.isEmpty ? null : Shift(r.first);
  }

  Future<Shift> startShift(String staffId, int floatCents) async {
    if (await openShift() != null) throw PosException('A shift is already open');
    final row = {
      'id': newId(), 'staff_id': staffId, 'opened_at': nowIso(), 'closed_at': null, 'opening_float_cents': floatCents,
      'expected_cash_cents': null, 'counted_cash_cents': null, 'difference_cents': null,
    };
    await db.insert('shifts', row);
    return Shift(row);
  }

  /// Float + cash taken − change − cash refunds (bills in this shift not voided)
  /// + cash invoice payments − cash expenses paid from the drawer.
  Future<int> expectedCash(Shift s) async {
    final r = await db.rawQuery(
        "SELECT COALESCE(SUM(p.amount_cents), 0) AS c FROM payments p JOIN sales s ON s.id = p.sale_id WHERE s.shift_id = ? AND s.status != 'voided' AND p.method = 'cash'",
        [s.id]);
    final ex = await db.rawQuery("SELECT COALESCE(SUM(amount_cents), 0) AS c FROM expenses WHERE shift_id = ? AND method = 'cash'", [s.id]);
    final inv = await db.rawQuery("SELECT COALESCE(SUM(amount_cents), 0) AS c FROM invoice_payments WHERE shift_id = ? AND method = 'cash'", [s.id]);
    final pur = await db.rawQuery("SELECT COALESCE(SUM(amount_cents), 0) AS c FROM purchase_payments WHERE shift_id = ? AND method = 'cash'", [s.id]);
    return s.openingFloatCents + (r.first['c'] as num).toInt() - (ex.first['c'] as num).toInt() + (inv.first['c'] as num).toInt() - (pur.first['c'] as num).toInt();
  }

  Future<Shift> closeShift(Shift s, int countedCents) async {
    final expected = await expectedCash(s);
    final patch = {'closed_at': nowIso(), 'expected_cash_cents': expected, 'counted_cash_cents': countedCents, 'difference_cents': countedCents - expected};
    await db.update('shifts', patch, where: 'id = ?', whereArgs: [s.id]);
    return Shift({...s.m, ...patch});
  }

  Future<List<Shift>> recentShifts() async =>
      (await db.query('shifts', where: 'closed_at IS NOT NULL', orderBy: 'opened_at DESC', limit: 20)).map(Shift.new).toList();

  // ---------------- Audit ----------------

  Future<void> _audit(DatabaseExecutor t, String staffId, String? approvedBy, String action, String detail) => t.insert('audit_log', {
        'id': newId(), 'created_at': nowIso(), 'staff_id': staffId, 'approved_by': approvedBy, 'action': action, 'detail': detail,
      });

  Future<List<Map<String, Object?>>> auditLog() => db.query('audit_log', orderBy: 'created_at DESC', limit: 100);

  // ---------------- Suppliers ----------------

  Future<List<Supplier>> suppliers() async =>
      (await db.query('suppliers', where: 'deleted = 0', orderBy: 'name COLLATE NOCASE')).map(Supplier.fromMap).toList();

  Future<Supplier> saveSupplier(Supplier s) async {
    await db.insert('suppliers', {...s.toMap(), 'deleted': 0}, conflictAlgorithm: ConflictAlgorithm.replace);
    return s;
  }

  Future<void> deleteSupplier(String id) => db.update('suppliers', {'deleted': 1}, where: 'id = ?', whereArgs: [id]);

  /// Stock received and money paid to one supplier.
  Future<({List<Map<String, Object?>> deliveries, List<Expense> payments})> supplierHistory(Supplier s) async {
    final deliveries = await db.rawQuery(
        "SELECT m.created_at, m.qty, m.note, p.name, p.unit FROM stock_movements m LEFT JOIN products p ON p.id = m.product_id WHERE m.reason = 'purchase' AND m.note LIKE ? ORDER BY m.created_at DESC LIMIT 100",
        ['${s.name}%']);
    final pays = (await db.query('expenses', where: 'supplier_id = ?', whereArgs: [s.id], orderBy: 'created_at DESC')).map(Expense.new).toList();
    return (deliveries: deliveries, payments: pays);
  }

  // ---------------- Expenses ----------------

  Future<Expense> addExpense({required String category, String description = '', required int amountCents, String method = 'cash', String? shiftId, String? supplierId, required String staffId, String? at}) async {
    if (amountCents <= 0) throw PosException('Enter an amount');
    final m = <String, Object?>{
      'id': newId(), 'created_at': at ?? nowIso(), 'category': category, 'description': description, 'amount_cents': amountCents,
      'method': method, 'shift_id': method == 'cash' ? shiftId : null, 'supplier_id': supplierId, 'staff_id': staffId,
    };
    await db.transaction((t) async {
      await t.insert('expenses', m);
      await _audit(t, staffId, null, 'expense', '$category ${fromCents(amountCents)} $description');
    });
    return Expense(m);
  }

  Future<List<Expense>> expensesBetween(DateTime from, DateTime to) async => (await db.query('expenses',
          where: 'created_at >= ? AND created_at < ?', whereArgs: [from.toUtc().toIso8601String(), to.toUtc().toIso8601String()], orderBy: 'created_at DESC'))
      .map(Expense.new)
      .toList();

  // Costs that come every month, one amount for each. They count in the month they are for, whatever day they are typed.

  static String _monthKey(DateTime m) => 'monthly:${m.year}-${m.month.toString().padLeft(2, '0')}:';

  /// What was typed for each monthly cost in the month of [m].
  Future<Map<String, int>> monthlyCosts(DateTime m) async {
    final k = _monthKey(m);
    final rows = await db.query('expenses', where: 'substr(id, 1, ?) = ?', whereArgs: [k.length, k]);
    return {for (final r in rows) (r['id'] as String).substring(k.length): r['amount_cents'] as int};
  }

  /// Saves the amounts for the month of [m]. An amount of 0 takes that cost away.
  Future<void> saveMonthlyCosts(DateTime m, Map<String, int> amounts, String staffId) => db.transaction((t) async {
        final at = DateTime(m.year, m.month, 1, 12).toUtc().toIso8601String();
        for (final e in amounts.entries) {
          final id = '${_monthKey(m)}${e.key}';
          final old = (await t.query('expenses', where: 'id = ?', whereArgs: [id])).firstOrNull;
          if ((old?['amount_cents'] ?? 0) == e.value) continue;
          if (e.value <= 0) {
            await t.delete('expenses', where: 'id = ?', whereArgs: [id]);
          } else {
            await t.insert('expenses', {
              'id': id, 'created_at': at, 'category': e.key, 'description': '', 'amount_cents': e.value,
              'method': 'cash', 'shift_id': null, 'supplier_id': null, 'staff_id': staffId,
            }, conflictAlgorithm: ConflictAlgorithm.replace);
          }
          await _audit(t, staffId, null, 'expense', '${e.key} ${fromCents(e.value)} for ${m.month}/${m.year}');
        }
      });

  Future<void> deleteExpense(String id, String staffId) => db.transaction((t) async {
        await t.delete('expenses', where: 'id = ?', whereArgs: [id]);
        await _audit(t, staffId, null, 'expense_deleted', id);
      });

  // ---------------- Invoices and quotations ----------------

  Future<List<Invoice>> invoices({InvoiceKind? kind, String query = ''}) async {
    final where = <String>[];
    final args = <Object?>[];
    if (kind != null) {
      where.add('i.kind = ?');
      args.add(kind.name);
    }
    if (query.trim().isNotEmpty) {
      where.add('(i.number LIKE ? OR i.customer_name LIKE ? OR i.customer_phone LIKE ?)');
      final q = '%${query.trim()}%';
      args.addAll([q, q, q]);
    }
    final rows = await db.rawQuery(
        'SELECT i.*, COALESCE((SELECT SUM(amount_cents) FROM invoice_payments p WHERE p.invoice_id = i.id), 0) AS paid FROM invoices i '
        '${where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}'} ORDER BY i.issue_date DESC, i.created_at DESC',
        args);
    return rows.map((r) => Invoice(r, paidCents: (r['paid'] as num).toInt())).toList();
  }

  Future<Invoice?> invoice(String id) async {
    final r = (await db.query('invoices', where: 'id = ?', whereArgs: [id])).firstOrNull;
    if (r == null) return null;
    return Invoice(r, paidCents: await _invoicePaid(db, id));
  }

  Future<int> _invoicePaid(DatabaseExecutor t, String id) async =>
      ((await t.rawQuery('SELECT COALESCE(SUM(amount_cents),0) p FROM invoice_payments WHERE invoice_id = ?', [id])).first['p'] as num).toInt();

  Future<List<InvoiceLine>> invoiceLines(String id) async =>
      (await db.query('invoice_items', where: 'invoice_id = ?', whereArgs: [id], orderBy: 'line_no')).map(InvoiceLine.fromMap).toList();

  Future<List<Map<String, Object?>>> invoicePayments(String id) =>
      db.query('invoice_payments', where: 'invoice_id = ?', whereArgs: [id], orderBy: 'created_at');

  static String _date(DateTime d) => _dayKey(d);

  /// Totals for a set of lines: subtotal, then discount, then tax on what is left.
  static ({int subtotal, int tax, int total}) invoiceTotals(List<InvoiceLine> lines, int discountCents, double taxPct) {
    final sub = lines.fold<int>(0, (s, l) => s + l.totalCents);
    final tax = ((sub - discountCents) * taxPct / 100).round();
    return (subtotal: sub, tax: tax, total: sub - discountCents + tax);
  }

  /// Creates or updates an invoice or quotation. Invoices take products out of stock;
  /// editing puts the old quantities back first.
  Future<Invoice> saveInvoice({
    String? id, required InvoiceKind kind, String? customerId, required String customerName, String customerPhone = '',
    String customerEmail = '', String customerAddress = '', required DateTime issueDate, DateTime? dueDate,
    required List<InvoiceLine> lines, int discountCents = 0, double taxPct = 0, String notes = '', Map<String, String> details = const {}, required String staffId, String? fromQuote, String paidWith = 'cash', String paidRef = '', String? shiftId,
  }) async {
    if (customerName.trim().isEmpty) throw PosException('Enter the customer name');
    if (lines.isEmpty) throw PosException('Add at least one item');
    final t0 = invoiceTotals(lines, discountCents, taxPct);
    if (t0.total < 0) throw PosException('The discount is more than the total');
    late String invId;
    await db.transaction((t) async {
      Map<String, Object?>? old;
      if (id != null) {
        old = (await t.query('invoices', where: 'id = ?', whereArgs: [id])).firstOrNull;
        if (old == null) throw PosException('Invoice not found');
        if (old['status'] == 'cancelled') throw PosException('This ${kind.label.toLowerCase()} is cancelled');
        if (kind.takesPayments && await _invoicePaid(t, id) > t0.total) throw PosException('More has been paid than the new total');
      }
      invId = id ?? newId();
      final now = nowIso();
      var number = old?['number'] as String?;
      if (number == null) {
        final cfg = (await _configIn(t))!;
        number = cfg.takeNumber(kind);
        await saveConfig(cfg, t);
      }
      final row = <String, Object?>{
        'id': invId, 'kind': kind.name, 'number': number, 'status': 'open', 'customer_id': customerId,
        'customer_name': customerName.trim(), 'customer_phone': customerPhone.trim(), 'customer_email': customerEmail.trim(),
        'customer_address': customerAddress.trim(), 'issue_date': _date(issueDate), 'due_date': dueDate == null ? null : _date(dueDate),
        'subtotal_cents': t0.subtotal, 'discount_cents': discountCents, 'tax_pct': taxPct, 'tax_cents': t0.tax, 'total_cents': t0.total,
        'notes': notes, 'details': encodeDetails(details), 'converted_to': old?['converted_to'], 'from_quote': old?['from_quote'] ?? fromQuote, 'staff_id': staffId,
        'created_at': old?['created_at'] ?? now, 'updated_at': now,
      };
      if (old != null) await _reverseMoves(t, invId, 'invoice_edit', number);
      await t.delete('invoice_items', where: 'invoice_id = ?', whereArgs: [invId]);
      await t.insert('invoices', row, conflictAlgorithm: ConflictAlgorithm.replace);
      var n = 1;
      for (final l in lines) {
        await t.insert('invoice_items', {
          'id': newId(), 'invoice_id': invId, 'line_no': n++, 'product_id': l.productId, 'description': l.description, 'qty': l.qty,
          'unit': l.unit, 'unit_price_cents': l.unitPriceCents, 'cost_cents': l.costCents, 'discount_cents': l.discountCents,
          'line_total_cents': l.totalCents,
        });
        if (kind.stockSign != 0 && l.productId != null) {
          final tracked = (await t.query('products', columns: ['track_stock'], where: 'id = ?', whereArgs: [l.productId])).firstOrNull;
          if (tracked != null && tracked['track_stock'] == 1) await _move(t, l.productId!, kind.stockSign * l.qty, kind.name, invId, number);
        }
      }
      // A cash receipt is paid in full when it is made (and again when edited).
      if (kind == InvoiceKind.receipt) {
        await t.delete('invoice_payments', where: 'invoice_id = ?', whereArgs: [invId]);
        if (t0.total > 0) {
          await t.insert('invoice_payments', {
            'id': newId(), 'invoice_id': invId, 'method': paidWith, 'amount_cents': t0.total, 'note': paidRef,
            'shift_id': paidWith == 'cash' ? shiftId : null, 'staff_id': staffId, 'created_at': nowIso(),
          });
        }
      }
      await _audit(t, staffId, null, old == null ? '${kind.name}_created' : '${kind.name}_edited', '$number ${fromCents(t0.total)}');
    });
    return (await invoice(invId))!;
  }

  /// Puts back whatever stock an invoice has taken so far.
  Future<void> _reverseMoves(DatabaseExecutor t, String invoiceId, String reason, String note) async {
    final rows = await t.rawQuery('SELECT product_id, SUM(qty) q FROM stock_movements WHERE source_id = ? GROUP BY product_id', [invoiceId]);
    for (final r in rows) {
      final q = (r['q'] as num).toDouble();
      if (round3(q) != 0) await _move(t, r['product_id'] as String, -q, reason, invoiceId, note);
    }
  }

  Future<ShopConfig?> _configIn(DatabaseExecutor t) async {
    final r = await t.query('settings', where: 'key = ?', whereArgs: ['config']);
    if (r.isEmpty) return null;
    return ShopConfig.fromJson(jsonDecode(r.first['value'] as String) as Map<String, dynamic>);
  }

  Future<void> addInvoicePayment(String invoiceId, {required String method, required int amountCents, String note = '', String? shiftId, required String staffId, String? at}) async {
    if (amountCents <= 0) throw PosException('Enter an amount');
    await db.transaction((t) async {
      final inv = (await t.query('invoices', where: 'id = ?', whereArgs: [invoiceId])).first;
      final kind = InvoiceKind.values.byName(inv['kind'] as String);
      if (!kind.takesPayments) throw PosException('Only invoices and orders take payments. Turn this into an invoice first.');
      if (inv['status'] == 'cancelled') throw PosException('This ${kind.label.toLowerCase()} is cancelled');
      if (inv['converted_to'] != null) throw PosException('This order has an invoice now. Add the payment there.');
      final balance = (inv['total_cents'] as int) - await _invoicePaid(t, invoiceId);
      if (amountCents > balance) throw PosException('That is more than the balance of ${fromCents(balance)}');
      await t.insert('invoice_payments', {
        'id': newId(), 'invoice_id': invoiceId, 'method': method, 'amount_cents': amountCents, 'note': note,
        'shift_id': method == 'cash' ? shiftId : null, 'staff_id': staffId, 'created_at': at ?? nowIso(),
      });
      await _audit(t, staffId, null, 'invoice_payment', '${inv['number']} ${fromCents(amountCents)} $method');
    });
  }

  Future<void> deleteInvoicePayment(String paymentId, String staffId, String approvedBy) => db.transaction((t) async {
        await t.delete('invoice_payments', where: 'id = ?', whereArgs: [paymentId]);
        await _audit(t, staffId, approvedBy, 'invoice_payment_deleted', paymentId);
      });

  /// Cancels an invoice (puts products back in stock) or a quotation. Payments must be removed first.
  Future<void> cancelInvoice(String id, String staffId, String approvedBy) async {
    await db.transaction((t) async {
      final inv = (await t.query('invoices', where: 'id = ?', whereArgs: [id])).first;
      if (inv['status'] == 'cancelled') return;
      if (inv['kind'] == 'receipt') {
        await t.delete('invoice_payments', where: 'invoice_id = ?', whereArgs: [id]);
      } else if (await _invoicePaid(t, id) > 0) {
        throw PosException('Remove the payments on this first');
      }
      await _reverseMoves(t, id, 'invoice_cancelled', inv['number'] as String);
      await t.update('invoices', {'status': 'cancelled', 'updated_at': nowIso()}, where: 'id = ?', whereArgs: [id]);
      await _audit(t, staffId, approvedBy, '${inv['kind']}_cancelled', inv['number'] as String);
    });
  }

  /// How many days this customer gets to pay, or [Customer.billToBill].
  Future<int> payDaysFor(String? customerId, int usual) async {
    final own = customerId == null ? 0 : (await customers()).where((c) => c.id == customerId).firstOrNull?.payDays ?? 0;
    if (own != 0) return own;
    return ((await config())?.billToBill ?? false) ? Customer.billToBill : usual;
  }

  /// A customer's invoices that are not fully paid, oldest first. [before] leaves out that invoice and later ones.
  Future<List<Invoice>> unpaidBills(String customerId, {Invoice? before}) async => (await invoices(kind: InvoiceKind.invoice))
      .where((i) => i.customerId == customerId && !i.cancelled && i.balanceCents > 0 && i.id != before?.id && (before == null || before.kind != InvoiceKind.invoice || (i.m['created_at'] as String).compareTo(before.m['created_at'] as String) < 0))
      .toList()
    ..sort((a, b) => (a.m['created_at'] as String).compareTo(b.m['created_at'] as String));

  /// Takes one payment for several old bills, the oldest first.
  Future<void> payOldBills(List<Invoice> bills, int cents, {required String method, String note = '', String? shiftId, required String staffId}) async {
    if (cents <= 0) throw PosException('Enter an amount');
    if (cents > bills.fold(0, (s, b) => s + b.balanceCents)) throw PosException('That is more than they have to pay');
    for (final b in bills) {
      if (cents <= 0) return;
      final part = min(cents, b.balanceCents);
      await addInvoicePayment(b.id, method: method, amountCents: part, note: note, shiftId: shiftId, staffId: staffId);
      cents -= part;
    }
  }

  /// Makes an invoice from an accepted quotation.
  Future<Invoice> convertQuotation(Invoice q, String staffId, int dueDays) async {
    if (q.kind != InvoiceKind.quotation && q.kind != InvoiceKind.proforma && q.kind != InvoiceKind.salesOrder) {
      throw PosException('Only a quotation, proforma or order can be turned into an invoice');
    }
    if (q.convertedTo != null) throw PosException('This already has an invoice');
    final today = DateTime.now();
    final days = await payDaysFor(q.customerId, dueDays);
    final inv = await saveInvoice(
      kind: InvoiceKind.invoice, customerId: q.customerId, customerName: q.customerName, customerPhone: q.customerPhone,
      customerEmail: q.customerEmail, customerAddress: q.customerAddress, issueDate: today,
      dueDate: days == Customer.billToBill ? null : DateTime(today.year, today.month, today.day + days), lines: await invoiceLines(q.id),
      discountCents: q.discountCents, taxPct: q.taxPct, notes: q.notes, staffId: staffId, fromQuote: q.id,
      details: {...q.details, if (days == Customer.billToBill) howToPay: 'Bill to bill'},
    );
    await db.transaction((t) async {
      await t.update('invoices', {'converted_to': inv.id, 'updated_at': nowIso()}, where: 'id = ?', whereArgs: [q.id]);
      // An advance paid on the order counts towards the invoice.
      await t.update('invoice_payments', {'invoice_id': inv.id}, where: 'invoice_id = ?', whereArgs: [q.id]);
    });
    return (await invoice(inv.id))!;
  }

  /// Money owed on unpaid invoices, per customer name.
  Future<int> invoicesOutstanding() async => ((await db.rawQuery(
              "SELECT COALESCE(SUM(i.total_cents - COALESCE((SELECT SUM(amount_cents) FROM invoice_payments p WHERE p.invoice_id = i.id),0)),0) b FROM invoices i WHERE i.kind = 'invoice' AND i.status != 'cancelled'"))
          .first['b'] as num)
      .toInt();

  // ---------------- Purchases from suppliers ----------------

  Future<List<Purchase>> purchases({String? supplierId, String query = ''}) async {
    final where = <String>[];
    final args = <Object?>[];
    if (supplierId != null) {
      where.add('p.supplier_id = ?');
      args.add(supplierId);
    }
    if (query.trim().isNotEmpty) {
      where.add('(p.number LIKE ? OR p.supplier_name LIKE ? OR p.bill_ref LIKE ?)');
      final q = '%${query.trim()}%';
      args.addAll([q, q, q]);
    }
    final rows = await db.rawQuery(
        'SELECT p.*, COALESCE((SELECT SUM(amount_cents) FROM purchase_payments x WHERE x.purchase_id = p.id), 0) AS paid FROM purchases p '
        '${where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}'} ORDER BY p.purchase_date DESC, p.created_at DESC',
        args);
    return rows.map((r) => Purchase(r, paidCents: (r['paid'] as num).toInt())).toList();
  }

  Future<Purchase?> purchase(String id) async => (await purchases()).where((p) => p.id == id).firstOrNull;

  Future<List<Map<String, Object?>>> purchaseItems(String id) =>
      db.query('purchase_items', where: 'purchase_id = ?', whereArgs: [id], orderBy: 'line_no');

  Future<List<Map<String, Object?>>> purchasePayments(String id) =>
      db.query('purchase_payments', where: 'purchase_id = ?', whereArgs: [id], orderBy: 'created_at');

  /// Records goods bought: stock goes up, item costs are updated, and whatever was paid now is saved.
  Future<Purchase> savePurchase({
    Supplier? supplier, required String supplierName, String billRef = '', required DateTime date, required List<PurchaseLine> lines,
    int discountCents = 0, String notes = '', int paidCents = 0, String method = 'cash', String reference = '', String? shiftId,
    required String staffId, bool updateCosts = true,
  }) async {
    if (supplierName.trim().isEmpty) throw PosException('Enter the supplier');
    if (lines.isEmpty) throw PosException('Add at least one item');
    final sub = lines.fold<int>(0, (s, l) => s + l.totalCents);
    final total = sub - discountCents;
    if (total < 0) throw PosException('The discount is more than the total');
    if (paidCents > total) throw PosException('Paid is more than the total');
    final id = newId();
    await db.transaction((t) async {
      final cfg = (await _configIn(t))!;
      final n = cfg.docNext['purchase'] ?? 1;
      cfg.docNext['purchase'] = n + 1;
      await saveConfig(cfg, t);
      final number = 'PUR-${n.toString().padLeft(4, '0')}';
      await t.insert('purchases', {
        'id': id, 'number': number, 'supplier_id': supplier?.id, 'supplier_name': supplierName.trim(), 'bill_ref': billRef.trim(),
        'purchase_date': _date(date), 'subtotal_cents': sub, 'discount_cents': discountCents, 'total_cents': total, 'notes': notes,
        'status': 'open', 'staff_id': staffId, 'created_at': nowIso(),
      });
      var i = 1;
      for (final l in lines) {
        await t.insert('purchase_items', {
          'id': newId(), 'purchase_id': id, 'line_no': i++, 'product_id': l.product?.id, 'description': l.description, 'qty': l.qty,
          'unit': l.unit, 'unit_cost_cents': l.unitCostCents, 'line_total_cents': l.totalCents,
        });
        final p = l.product;
        if (p != null) {
          if (p.trackStock) await _move(t, p.id, l.qty, 'purchase', id, [supplierName.trim(), billRef.trim()].where((s) => s.isNotEmpty).join(' · '));
          if (updateCosts && l.unitCostCents > 0 && l.unitCostCents != p.costCents) {
            await t.update('products', {'cost_cents': l.unitCostCents, 'updated_at': nowIso()}, where: 'id = ?', whereArgs: [p.id]);
          }
        }
      }
      if (paidCents > 0) {
        await t.insert('purchase_payments', {
          'id': newId(), 'purchase_id': id, 'method': method, 'amount_cents': paidCents, 'reference': reference,
          'shift_id': method == 'cash' ? shiftId : null, 'staff_id': staffId, 'created_at': nowIso(),
        });
      }
      await _audit(t, staffId, null, 'purchase', '$number ${supplierName.trim()} ${fromCents(total)}');
    });
    return (await purchase(id))!;
  }

  Future<void> addPurchasePayment(String purchaseId, {required String method, required int amountCents, String reference = '', String? shiftId, required String staffId}) async {
    if (amountCents <= 0) throw PosException('Enter an amount');
    final p = (await purchase(purchaseId))!;
    if (p.cancelled) throw PosException('This purchase is cancelled');
    if (amountCents > p.balanceCents) throw PosException('That is more than the ${fromCents(p.balanceCents)} still owed');
    await db.transaction((t) async {
      await t.insert('purchase_payments', {
        'id': newId(), 'purchase_id': purchaseId, 'method': method, 'amount_cents': amountCents, 'reference': reference,
        'shift_id': method == 'cash' ? shiftId : null, 'staff_id': staffId, 'created_at': nowIso(),
      });
      await _audit(t, staffId, null, 'purchase_payment', '${p.number} ${fromCents(amountCents)} $method');
    });
  }

  /// Cancels a purchase entered by mistake: stock goes back down and its payments are removed.
  Future<void> cancelPurchase(String id, String staffId, String approvedBy) async {
    await db.transaction((t) async {
      final p = (await t.query('purchases', where: 'id = ?', whereArgs: [id])).first;
      if (p['status'] == 'cancelled') return;
      await _reverseMoves(t, id, 'purchase_cancelled', p['number'] as String);
      await t.delete('purchase_payments', where: 'purchase_id = ?', whereArgs: [id]);
      await t.update('purchases', {'status': 'cancelled'}, where: 'id = ?', whereArgs: [id]);
      await _audit(t, staffId, approvedBy, 'purchase_cancelled', p['number'] as String);
    });
  }

  /// What the business still owes suppliers, per supplier name.
  Future<Map<String, int>> payables() async {
    final out = <String, int>{};
    for (final p in await purchases()) {
      if (!p.cancelled && p.balanceCents > 0) out[p.supplierName] = (out[p.supplierName] ?? 0) + p.balanceCents;
    }
    return out;
  }

  // ---------------- Cheques ----------------

  /// Every cheque received or given, newest first, with its status (pending, cleared, bounced).
  Future<List<Map<String, Object?>>> cheques() => db.rawQuery('''
    SELECT x.*, COALESCE(c.status, 'pending') AS status FROM (
      SELECT p.id, 'in' AS dir, p.amount_cents, p.reference, p.created_at, s.bill_no AS doc, COALESCE(cu.name, 'Customer') AS party
        FROM payments p JOIN sales s ON s.id = p.sale_id LEFT JOIN customers cu ON cu.id = s.customer_id
        WHERE p.method = 'cheque' AND s.status != 'voided'
      UNION ALL
      SELECT p.id, 'in', p.amount_cents, p.note, p.created_at, i.number, i.customer_name
        FROM invoice_payments p JOIN invoices i ON i.id = p.invoice_id WHERE p.method = 'cheque' AND i.status != 'cancelled'
      UNION ALL
      SELECT l.id, 'in', -l.amount_cents, l.note, l.created_at, 'Credit book', cu.name
        FROM customer_ledger l JOIN customers cu ON cu.id = l.customer_id WHERE l.method = 'cheque'
      UNION ALL
      SELECT p.id, 'out', p.amount_cents, p.reference, p.created_at, pu.number, pu.supplier_name
        FROM purchase_payments p JOIN purchases pu ON pu.id = p.purchase_id WHERE p.method = 'cheque'
      UNION ALL
      SELECT e.id, 'out', e.amount_cents, e.description, e.created_at, e.category, ''
        FROM expenses e WHERE e.method = 'cheque'
    ) x LEFT JOIN cheques c ON c.payment_id = x.id ORDER BY x.created_at DESC''');

  Future<void> setChequeStatus(String paymentId, String status, String staffId) => db.transaction((t) async {
        await t.insert('cheques', {'payment_id': paymentId, 'status': status, 'updated_at': nowIso()}, conflictAlgorithm: ConflictAlgorithm.replace);
        await _audit(t, staffId, null, 'cheque_$status', paymentId);
      });

  // ---------------- Accounts ----------------

  /// Profit and loss, money in and out by method, and what is owed both ways.
  Future<Accounts> accounts(DateTime from, DateTime to) async {
    final a = from.toUtc().toIso8601String();
    final b = to.toUtc().toIso8601String();
    final d1 = _dayKey(from), d2 = _dayKey(to);
    num one(List<Map<String, Object?>> r) => (r.first.values.first as num?) ?? 0;
    const live = "s.created_at >= ? AND s.created_at < ? AND s.status != 'voided'";
    final tillSales = one(await db.rawQuery('SELECT COALESCE(SUM(total_cents),0) FROM sales s WHERE $live', [a, b])).toInt();
    final tillCogs = one(await db.rawQuery('SELECT COALESCE(SUM(CAST(ROUND(i.cost_cents * i.qty) AS INTEGER)),0) FROM sale_items i JOIN sales s ON s.id = i.sale_id WHERE $live', [a, b])).toInt();
    const sign = "(CASE WHEN i.kind = 'creditNote' THEN -1 ELSE 1 END)";
    const docs = "i.kind IN ('invoice','receipt','creditNote') AND i.status != 'cancelled' AND i.issue_date >= ? AND i.issue_date < ?";
    final docSales = one(await db.rawQuery('SELECT COALESCE(SUM($sign * (i.total_cents - i.tax_cents)),0) FROM invoices i WHERE $docs', [d1, d2])).toInt();
    final vat = one(await db.rawQuery('SELECT COALESCE(SUM($sign * i.tax_cents),0) FROM invoices i WHERE $docs', [d1, d2])).toInt();
    final docCogs = one(await db.rawQuery('SELECT COALESCE(SUM($sign * CAST(ROUND(it.cost_cents * it.qty) AS INTEGER)),0) FROM invoice_items it JOIN invoices i ON i.id = it.invoice_id WHERE $docs', [d1, d2])).toInt();
    final expenses = {
      for (final r in await db.rawQuery('SELECT category, SUM(amount_cents) t FROM expenses WHERE created_at >= ? AND created_at < ? GROUP BY category ORDER BY t DESC', [a, b]))
        r['category'] as String: (r['t'] as num).toInt(),
    };
    final purchased = one(await db.rawQuery("SELECT COALESCE(SUM(total_cents),0) FROM purchases WHERE status != 'cancelled' AND purchase_date >= ? AND purchase_date < ?", [d1, d2])).toInt();

    final moneyIn = <String, int>{};
    final moneyOut = <String, int>{};
    void add(Map<String, int> m, List<Map<String, Object?>> rows) {
      for (final r in rows) {
        final k = ((r['method'] as String?) ?? '').isEmpty ? 'cash' : r['method'] as String;
        m[k] = (m[k] ?? 0) + (r['t'] as num).toInt();
      }
    }

    add(moneyIn, await db.rawQuery("SELECT p.method, SUM(p.amount_cents) t FROM payments p JOIN sales s ON s.id = p.sale_id WHERE $live AND p.method != 'credit' GROUP BY p.method", [a, b]));
    add(moneyIn, await db.rawQuery("SELECT p.method, SUM(p.amount_cents) t FROM invoice_payments p JOIN invoices i ON i.id = p.invoice_id WHERE i.status != 'cancelled' AND p.created_at >= ? AND p.created_at < ? GROUP BY p.method", [a, b]));
    add(moneyIn, await db.rawQuery('SELECT method, SUM(-amount_cents) t FROM customer_ledger WHERE sale_id IS NULL AND amount_cents < 0 AND created_at >= ? AND created_at < ? GROUP BY method', [a, b]));
    add(moneyOut, await db.rawQuery('SELECT method, SUM(amount_cents) t FROM expenses WHERE created_at >= ? AND created_at < ? GROUP BY method', [a, b]));
    add(moneyOut, await db.rawQuery('SELECT method, SUM(amount_cents) t FROM purchase_payments WHERE created_at >= ? AND created_at < ? GROUP BY method', [a, b]));

    final creditBook = (await customerBalances()).values.where((v) => v > 0).fold<int>(0, (s, v) => s + v);
    final levels = await stockLevels();
    final stockValue = (await products()).where((p) => p.trackStock).fold<int>(0, (s, p) => s + ((levels[p.id] ?? 0).clamp(0, double.infinity) * p.costCents).round());
    return Accounts(
      from: from, to: to, tillSales: tillSales, tillCogs: tillCogs, docSales: docSales, docCogs: docCogs, vat: vat, expenses: expenses,
      purchased: purchased, moneyIn: moneyIn, moneyOut: moneyOut, toCollectCredit: creditBook, toCollectInvoices: await invoicesOutstanding(),
      toPay: (await payables()).values.fold(0, (s, v) => s + v), stockValue: stockValue,
    );
  }

  // ---------------- Reports ----------------

  Future<Report> report(DateTime from, DateTime to) async {
    final a = from.toUtc().toIso8601String();
    final b = to.toUtc().toIso8601String();
    const live = "s.created_at >= ? AND s.created_at < ? AND s.status != 'voided'";
    final tot = (await db.rawQuery(
            "SELECT COALESCE(SUM(total_cents),0) t, COALESCE(SUM(CASE WHEN status='completed' THEN 1 ELSE 0 END),0) n, COALESCE(SUM(discount_cents),0) d, COALESCE(SUM(CASE WHEN status='return' THEN -total_cents ELSE 0 END),0) r, COALESCE(SUM(service_cents),0) sv FROM sales s WHERE $live",
            [a, b]))
        .first;
    final lineCost = (await db.rawQuery(
            'SELECT COALESCE(SUM(i.line_total_cents),0) lt, COALESCE(SUM(CAST(ROUND(i.cost_cents * i.qty) AS INTEGER)),0) c FROM sale_items i JOIN sales s ON s.id = i.sale_id WHERE $live',
            [a, b]))
        .first;
    final top = await db.rawQuery(
        'SELECT i.name, i.unit, SUM(i.qty) q, SUM(i.line_total_cents) t FROM sale_items i JOIN sales s ON s.id = i.sale_id WHERE $live GROUP BY CASE WHEN i.product_id LIKE \'$typedPrefix%\' THEN \'$typedPrefix\' ELSE i.product_id END ORDER BY t DESC LIMIT 15',
        [a, b]);
    final methods = await db.rawQuery(
        'SELECT p.method, SUM(p.amount_cents) t FROM payments p JOIN sales s ON s.id = p.sale_id WHERE $live GROUP BY p.method ORDER BY t DESC',
        [a, b]);
    final byStaff = await db.rawQuery(
        "SELECT COALESCE(st.name, 'Unknown') name, SUM(CASE WHEN s.status='completed' THEN 1 ELSE 0 END) n, SUM(s.total_cents) t FROM sales s LEFT JOIN staff st ON st.id = s.staff_id WHERE $live GROUP BY s.staff_id ORDER BY t DESC",
        [a, b]);
    final days = <String, int>{};
    for (var d = DateTime(from.year, from.month, from.day); d.isBefore(to); d = DateTime(d.year, d.month, d.day + 1)) {
      days[_dayKey(d)] = 0;
    }
    for (final r in await db.rawQuery('SELECT created_at, total_cents FROM sales s WHERE $live', [a, b])) {
      final k = _dayKey(DateTime.parse(r['created_at'] as String).toLocal());
      days[k] = (days[k] ?? 0) + (r['total_cents'] as int);
    }
    final expenseRows = await db.rawQuery(
        'SELECT category, SUM(amount_cents) t FROM expenses WHERE created_at >= ? AND created_at < ? GROUP BY category ORDER BY t DESC', [a, b]);
    final invoicePaid = (await db.rawQuery(
            "SELECT COALESCE(SUM(p.amount_cents),0) t FROM invoice_payments p JOIN invoices i ON i.id = p.invoice_id WHERE p.created_at >= ? AND p.created_at < ? AND i.status != 'cancelled' AND i.kind IN ('invoice','receipt','salesOrder')",
            [a, b]))
        .first['t'] as num;
    // Profit on invoices issued in the period: line totals − cost − invoice discount (tax is not income).
    final invProfit = (await db.rawQuery(
            "SELECT COALESCE(SUM((CASE WHEN i.kind = 'creditNote' THEN -1 ELSE 1 END) * (it.line_total_cents - CAST(ROUND(it.cost_cents * it.qty) AS INTEGER))),0) p FROM invoice_items it JOIN invoices i ON i.id = it.invoice_id WHERE i.kind IN ('invoice','receipt','creditNote') AND i.status != 'cancelled' AND i.issue_date >= ? AND i.issue_date < ?",
            [_dayKey(from), _dayKey(to)]))
        .first['p'] as num;
    final invDiscount = (await db.rawQuery(
            "SELECT COALESCE(SUM((CASE WHEN kind = 'creditNote' THEN -1 ELSE 1 END) * discount_cents),0) d, COALESCE(SUM((CASE WHEN kind = 'creditNote' THEN -1 ELSE 1 END) * total_cents),0) t FROM invoices WHERE kind IN ('invoice','receipt','creditNote') AND status != 'cancelled' AND issue_date >= ? AND issue_date < ?",
            [_dayKey(from), _dayKey(to)]))
        .first;
    final total = (tot['t'] as num).toInt();
    final bills = (tot['n'] as num).toInt();
    // Bill-level discounts are not in line totals, so take them off profit too.
    final billDiscount = (tot['d'] as num).toInt() - (await _lineDiscounts(a, b));
    return Report(
      totalCents: total,
      bills: bills,
      discountCents: (tot['d'] as num).toInt(),
      returnsCents: (tot['r'] as num).toInt(),
      serviceCents: (tot['sv'] as num).toInt(),
      profitCents: (lineCost['lt'] as num).toInt() - (lineCost['c'] as num).toInt() - billDiscount,
      byDay: days,
      top: top,
      methods: methods,
      byStaff: byStaff,
      expenses: expenseRows,
      expensesCents: expenseRows.fold<int>(0, (x, r) => x + (r['t'] as num).toInt()),
      invoicePaidCents: invoicePaid.toInt(),
      invoicedCents: (invDiscount['t'] as num).toInt(),
      invoiceProfitCents: invProfit.toInt() - (invDiscount['d'] as num).toInt(),
    );
  }

  Future<int> _lineDiscounts(String a, String b) async => ((await db.rawQuery(
              "SELECT COALESCE(SUM(i.discount_cents),0) d FROM sale_items i JOIN sales s ON s.id = i.sale_id WHERE s.created_at >= ? AND s.created_at < ? AND s.status != 'voided'",
              [a, b]))
          .first['d'] as num)
      .toInt();

  static String _dayKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  // ---------------- Production (manufacturers) ----------------

  /// What one unit of [productId] is made of: material id -> quantity.
  Future<Map<String, double>> recipe(String productId) async => {
        for (final r in await db.query('recipe_items', where: 'product_id = ?', whereArgs: [productId]))
          r['material_id'] as String: (r['qty'] as num).toDouble(),
      };

  Future<void> saveRecipe(String productId, Map<String, double> items) => db.transaction((t) async {
        await t.delete('recipe_items', where: 'product_id = ?', whereArgs: [productId]);
        for (final e in items.entries) {
          if (e.key == productId) throw PosException('A product cannot be made from itself');
          if (e.value > 0) await t.insert('recipe_items', {'product_id': productId, 'material_id': e.key, 'qty': e.value});
        }
      });

  /// Products that have a recipe, so they can be produced.
  Future<Set<String>> productsWithRecipe() async =>
      {for (final r in await db.rawQuery('SELECT DISTINCT product_id FROM recipe_items')) r['product_id'] as String};

  /// Makes [qty] of [product]: materials leave stock, finished goods arrive, and the
  /// product's cost becomes the real cost of this run (materials + [extraCostCents] for labour, power, packing).
  Future<ProductionRun> produce(Product product, double qty, {int extraCostCents = 0, String note = '', required String staffId}) async {
    if (qty <= 0) throw PosException('Enter how many were made');
    final items = await recipe(product.id);
    if (items.isEmpty) throw PosException('Add the recipe for ${product.name} first');
    final mats = {for (final p in await products()) p.id: p};
    var materialCost = 0;
    for (final e in items.entries) {
      materialCost += ((mats[e.key]?.costCents ?? 0) * e.value * qty).round();
    }
    final unitCost = ((materialCost + extraCostCents) / qty).round();
    final id = newId();
    await db.transaction((t) async {
      final cfg = (await _configIn(t))!;
      final n = cfg.docNext['production'] ?? 1;
      cfg.docNext['production'] = n + 1;
      await saveConfig(cfg, t);
      final number = 'PR-${n.toString().padLeft(4, '0')}';
      for (final e in items.entries) {
        final m = mats[e.key];
        if (m != null && m.trackStock) await _move(t, m.id, -e.value * qty, 'production', id, '$number ${product.name}');
      }
      if (product.trackStock) await _move(t, product.id, qty, 'produced', id, number);
      await t.update('products', {'cost_cents': unitCost, 'updated_at': nowIso()}, where: 'id = ?', whereArgs: [product.id]);
      await t.insert('production_runs', {
        'id': id, 'number': number, 'product_id': product.id, 'qty': round3(qty), 'material_cost_cents': materialCost,
        'extra_cost_cents': extraCostCents, 'unit_cost_cents': unitCost, 'note': note, 'staff_id': staffId, 'created_at': nowIso(),
      });
      await _audit(t, staffId, null, 'production', '$number ${product.name} x ${round3(qty)}');
    });
    return (await productionRuns()).firstWhere((r) => r.id == id);
  }

  Future<List<ProductionRun>> productionRuns({DateTime? from, DateTime? to}) async => (await db.rawQuery(
          'SELECT r.*, p.name AS product_name FROM production_runs r LEFT JOIN products p ON p.id = r.product_id '
          '${from == null ? '' : 'WHERE r.created_at >= ? AND r.created_at < ?'} ORDER BY r.created_at DESC',
          [if (from != null) from.toUtc().toIso8601String(), if (from != null) (to ?? DateTime(2100)).toUtc().toIso8601String()]))
      .map(ProductionRun.new)
      .toList();

  // ---------------- Product photos ----------------

  Future<Map<String, Uint8List>> productPhotos() async => {
        for (final r in await db.query('product_photos')) r['product_id'] as String: base64Decode(r['data'] as String),
      };

  Future<Uint8List?> productPhoto(String productId) async {
    final r = (await db.query('product_photos', where: 'product_id = ?', whereArgs: [productId])).firstOrNull;
    return r == null ? null : base64Decode(r['data'] as String);
  }

  Future<void> saveProductPhoto(String productId, Uint8List? bytes) => bytes == null
      ? db.delete('product_photos', where: 'product_id = ?', whereArgs: [productId])
      : db.insert('product_photos', {'product_id': productId, 'data': base64Encode(bytes)}, conflictAlgorithm: ConflictAlgorithm.replace);

  // ---------------- Supplier <-> shop link ----------------

  /// An invoice as a small file that a shop using Mudalali can open to record the purchase.
  Future<String> invoiceShareFile(Invoice inv) async {
    final cfg = (await config())!;
    final ps = {for (final p in await products()) p.id: p};
    return jsonEncode({
      'app': 'kade_invoice', 'format': 1,
      'seller': {'name': cfg.shopName, 'phone': cfg.phone, 'address': cfg.address, 'email': cfg.email, 'tax_no': cfg.taxNo},
      'number': inv.number, 'kind': inv.kind.name, 'issue_date': _date(inv.issueDate),
      'due_date': inv.dueDate == null ? null : _date(inv.dueDate!),
      'lines': [
        for (final l in await invoiceLines(inv.id))
          {
            'name': l.description, 'barcode': ps[l.productId]?.barcode ?? '', 'qty': l.qty, 'unit': l.unit,
            'unit_price_cents': l.unitPriceCents, 'discount_cents': l.discountCents,
            'retail_price_cents': ps[l.productId]?.priceCents ?? 0,
          },
      ],
      'discount_cents': inv.discountCents, 'tax_cents': inv.taxCents, 'total_cents': inv.totalCents, 'paid_cents': inv.paidCents,
    });
  }

  /// Records a supplier's Mudalali invoice file as a purchase: stock goes up, costs update, and
  /// what is still owed shows under the supplier. Items not on this phone are added.
  Future<Purchase> importSupplierInvoice(String json, {required String staffId, String? shiftId}) async {
    final Map<String, dynamic> d;
    try {
      d = jsonDecode(json) as Map<String, dynamic>;
    } catch (_) {
      throw PosException('That file is not a Mudalali invoice');
    }
    if (d['app'] != 'kade_invoice') throw PosException('That file is not a Mudalali invoice');
    if (d['kind'] != 'invoice' && d['kind'] != 'receipt') throw PosException('Only invoices and cash receipts can be added as purchases');
    final seller = Map<String, dynamic>.from(d['seller'] as Map);
    final sellerName = (seller['name'] as String? ?? '').trim();
    final number = d['number'] as String? ?? '';
    final dup = await db.query('purchases', where: "supplier_name = ? AND bill_ref = ? AND status != 'cancelled'", whereArgs: [sellerName, number]);
    if (dup.isNotEmpty) throw PosException('$number from $sellerName is already recorded');

    var supplier = (await suppliers()).where((s) => s.name.toLowerCase() == sellerName.toLowerCase()).firstOrNull;
    supplier ??= await saveSupplier(Supplier(id: newId(), name: sellerName, phone: (seller['phone'] ?? '') as String,
        email: (seller['email'] ?? '') as String, address: (seller['address'] ?? '') as String));

    final all = await products();
    final lines = <PurchaseLine>[];
    for (final raw in (d['lines'] as List)) {
      final l = Map<String, dynamic>.from(raw as Map);
      final name = (l['name'] as String).trim();
      final barcode = (l['barcode'] as String? ?? '').trim();
      final qty = (l['qty'] as num).toDouble();
      final lineTotal = ((l['unit_price_cents'] as int) * qty).round() - ((l['discount_cents'] as int?) ?? 0);
      final unitCost = qty == 0 ? 0 : (lineTotal / qty).round();
      var p = (barcode.isEmpty ? null : all.where((x) => x.barcode == barcode).firstOrNull) ??
          all.where((x) => x.name.toLowerCase() == name.toLowerCase()).firstOrNull;
      if (p == null) {
        final retail = (l['retail_price_cents'] as int?) ?? 0;
        p = await saveProduct(Product(
          id: newId(), name: name, barcode: barcode, unit: (l['unit'] as String?) ?? 'each', costCents: unitCost,
          priceCents: retail > unitCost ? retail : ((unitCost * 1.2) / 100).ceil() * 100, createdAt: nowIso(),
        ));
        all.add(p);
      }
      lines.add(PurchaseLine(product: p, description: name, qty: qty, unit: p.unit, unitCostCents: unitCost));
    }
    final tax = (d['tax_cents'] as int?) ?? 0;
    if (tax != 0) lines.add(PurchaseLine(description: 'VAT / tax', unitCostCents: tax));
    final total = d['total_cents'] as int;
    final sub = lines.fold<int>(0, (s, l) => s + l.totalCents);
    final paid = ((d['paid_cents'] as int?) ?? 0).clamp(0, total);
    return savePurchase(
      supplier: supplier, supplierName: supplier.name, billRef: number, staffId: staffId, shiftId: shiftId, lines: lines,
      date: DateTime.tryParse((d['issue_date'] ?? '') as String) ?? DateTime.now(),
      discountCents: sub - total, paidCents: paid, method: 'bank', reference: paid > 0 ? 'Paid to supplier before' : '',
      notes: 'Added from the Mudalali invoice file sent by $sellerName',
    );
  }

  // ---------------- Charts ----------------

  /// Sales (till + invoices and receipts, after credit notes) for each of the last [days] days, oldest first.
  Future<List<(DateTime, int)>> dailySales(int days) async {
    final n = DateTime.now();
    final start = DateTime(n.year, n.month, n.day - days + 1);
    final byDay = <String, int>{};
    for (final r in await db.rawQuery("SELECT created_at, total_cents FROM sales WHERE created_at >= ? AND status != 'voided'", [start.toUtc().toIso8601String()])) {
      final k = _dayKey(DateTime.parse(r['created_at'] as String).toLocal());
      byDay[k] = (byDay[k] ?? 0) + (r['total_cents'] as int);
    }
    for (final r in await db.rawQuery(
        "SELECT issue_date, SUM(CASE WHEN kind = 'creditNote' THEN -total_cents ELSE total_cents END) t FROM invoices WHERE kind IN ('invoice','receipt','creditNote') AND status != 'cancelled' AND issue_date >= ? GROUP BY issue_date",
        [_dayKey(start)])) {
      final k = (r['issue_date'] as String).substring(0, 10);
      byDay[k] = (byDay[k] ?? 0) + (r['t'] as num).toInt();
    }
    return [
      for (var i = 0; i < days; i++)
        (DateTime(start.year, start.month, start.day + i), byDay[_dayKey(DateTime(start.year, start.month, start.day + i))] ?? 0),
    ];
  }

  /// Sales made between two times and how they were paid for: in cash, another way, or not yet.
  /// How many bills were made: at the counter, plus invoices and receipts.
  Future<int> countBills(DateTime from, DateTime to) async =>
      Sqflite.firstIntValue(await db.rawQuery(
          "SELECT (SELECT COUNT(*) FROM sales WHERE created_at >= ? AND created_at < ? AND status NOT IN ('voided','return')) + "
          "(SELECT COUNT(*) FROM invoices WHERE kind IN ('invoice','receipt') AND status != 'cancelled' AND issue_date >= ? AND issue_date < ?)",
          [from.toUtc().toIso8601String(), to.toUtc().toIso8601String(), _dayKey(from), _dayKey(to)])) ??
      0;

  /// Everything that is counted, with how many are left. What needs buying comes first, then the lowest.
  Future<List<StockAlert>> itemsLeft(ShopConfig? c) async {
    final levels = await stockLevels();
    final usage = await dailyUsage();
    return [
      for (final p in await products())
        if (p.trackStock && (p.active || p.isMaterial)) StockAlert.of(p, levels[p.id] ?? 0, usage[p.id] ?? 0, c),
    ]..sort((a, b) => a.status.index != b.status.index ? a.status.index.compareTo(b.status.index) : a.level.compareTo(b.level));
  }

  Future<({int total, int cash, int other, int unpaid})> salesSplit(DateTime from, DateTime to) async {
    final a = from.toUtc().toIso8601String(), b = to.toUtc().toIso8601String();
    final docs = [_dayKey(from), _dayKey(to)];
    final sums = await db.rawQuery(
        "SELECT (SELECT COALESCE(SUM(total_cents),0) FROM sales WHERE created_at >= ? AND created_at < ? AND status != 'voided') + "
        "(SELECT COALESCE(SUM(CASE WHEN kind = 'creditNote' THEN -total_cents ELSE total_cents END),0) FROM invoices WHERE kind IN ('invoice','receipt','creditNote') AND status != 'cancelled' AND issue_date >= ? AND issue_date < ?) t",
        [a, b, ...docs]);
    var cash = 0, other = 0;
    for (final r in await db.rawQuery(
        "SELECT p.method m, p.amount_cents c FROM payments p JOIN sales s ON s.id = p.sale_id WHERE s.created_at >= ? AND s.created_at < ? AND s.status != 'voided' AND p.method != 'credit' "
        "UNION ALL SELECT p.method, p.amount_cents FROM invoice_payments p JOIN invoices i ON i.id = p.invoice_id WHERE i.kind IN ('invoice','receipt') AND i.status != 'cancelled' AND i.issue_date >= ? AND i.issue_date < ?",
        [a, b, ...docs])) {
      r['m'] == 'cash' ? cash += r['c'] as int : other += r['c'] as int;
    }
    final total = (sums.first['t'] as num).toInt();
    return (total: total, cash: cash, other: other, unpaid: max(0, total - cash - other));
  }

  /// True when some till sales were a typed price or an item with no cost entered.
  /// Work such as a haircut costs nothing to sell, so with [services] only typed lines count.
  Future<bool> hasUnknownCosts(DateTime from, DateTime to, {bool services = false}) async => (await db.rawQuery(
          "SELECT 1 FROM sale_items i JOIN sales s ON s.id = i.sale_id WHERE (i.product_id LIKE '$typedPrefix%'${services ? '' : ' OR i.cost_cents = 0'}) AND s.status != 'voided' AND s.created_at >= ? AND s.created_at < ? LIMIT 1",
          [from.toUtc().toIso8601String(), to.toUtc().toIso8601String()]))
      .isNotEmpty;

  /// The newest till bills and invoices together, for the first page.
  Future<List<RecentBill>> recentBills({int limit = 5}) async {
    final out = <RecentBill>[
      for (final r in await db.rawQuery(
          "SELECT s.id, s.bill_no, s.created_at, s.total_cents, s.status, c.name AS customer, (SELECT COUNT(*) FROM payments p WHERE p.sale_id = s.id AND p.method = 'credit') AS credit "
          'FROM sales s LEFT JOIN customers c ON c.id = s.customer_id ORDER BY s.created_at DESC LIMIT ?',
          [limit]))
        RecentBill(
          id: r['id'] as String, till: true, party: (r['customer'] as String?) ?? 'Cash sale', number: r['bill_no'] as String,
          at: DateTime.parse(r['created_at'] as String).toLocal(), totalCents: r['total_cents'] as int,
          status: switch (r['status']) { 'voided' => 'Cancelled', 'return' => 'Return', _ => (r['credit'] as int) > 0 ? 'On credit' : 'Paid' },
        ),
      for (final i in (await invoices()).where((i) => i.kind == InvoiceKind.invoice || i.kind == InvoiceKind.receipt).take(limit))
        RecentBill(
          id: i.id, till: false, party: i.customerName, number: i.number, at: DateTime.parse(i.m['created_at'] as String).toLocal(),
          totalCents: i.totalCents, status: i.status,
        ),
    ]..sort((a, b) => b.at.compareTo(a.at));
    return out.take(limit).toList();
  }

  /// Everything the Business stats page draws, for one period.
  Future<BusinessStats> stats(DateTime from, DateTime to) async {
    final a = from.toUtc().toIso8601String(), b = to.toUtc().toIso8601String();
    final d1 = _dayKey(from), d2 = _dayKey(to);
    final byDay = <DateTime, int>{};
    for (var d = DateTime(from.year, from.month, from.day); d.isBefore(to); d = DateTime(d.year, d.month, d.day + 1)) {
      byDay[d] = 0;
    }
    final byHour = List.filled(24, 0);
    var bills = 0;
    final customers = <String, int>{};
    void day(DateTime at, int cents) {
      final k = DateTime(at.year, at.month, at.day);
      byDay[k] = (byDay[k] ?? 0) + cents;
    }

    for (final r in await db.rawQuery(
        "SELECT s.created_at, s.total_cents, s.status, c.name AS customer FROM sales s LEFT JOIN customers c ON c.id = s.customer_id WHERE s.created_at >= ? AND s.created_at < ? AND s.status != 'voided'",
        [a, b])) {
      final at = DateTime.parse(r['created_at'] as String).toLocal();
      final cents = r['total_cents'] as int;
      day(at, cents);
      byHour[at.hour] += cents;
      if (r['status'] == 'completed') bills++;
      final c = r['customer'] as String?;
      if (c != null) customers[c] = (customers[c] ?? 0) + cents;
    }
    for (final r in await db.rawQuery(
        "SELECT kind, issue_date, total_cents, customer_name FROM invoices WHERE kind IN ('invoice','receipt','creditNote') AND status != 'cancelled' AND issue_date >= ? AND issue_date < ?",
        [d1, d2])) {
      final back = r['kind'] == 'creditNote';
      final cents = (back ? -1 : 1) * (r['total_cents'] as int);
      day(DateTime.parse(r['issue_date'] as String), cents);
      if (!back) bills++;
      final c = r['customer_name'] as String;
      customers[c] = (customers[c] ?? 0) + cents;
    }
    // What was left after the cost of each item. Typed prices have no known cost, so they are left out.
    final items = await db.rawQuery(
        'SELECT name, SUM(t) t, SUM(t - c) p FROM ('
        "SELECT i.name AS name, i.line_total_cents AS t, CAST(ROUND(i.cost_cents * i.qty) AS INTEGER) AS c, i.cost_cents AS k FROM sale_items i JOIN sales s ON s.id = i.sale_id WHERE s.created_at >= ? AND s.created_at < ? AND s.status != 'voided' "
        'UNION ALL '
        "SELECT it.description, it.line_total_cents, CAST(ROUND(it.cost_cents * it.qty) AS INTEGER), it.cost_cents FROM invoice_items it JOIN invoices v ON v.id = it.invoice_id WHERE v.kind IN ('invoice','receipt') AND v.status != 'cancelled' AND v.issue_date >= ? AND v.issue_date < ?"
        ') WHERE k > 0 GROUP BY name ORDER BY p DESC LIMIT 5',
        [a, b, d1, d2]);
    final best = customers.entries.where((e) => e.value > 0).map((e) => (e.key, e.value)).toList()..sort((x, y) => y.$2.compareTo(x.$2));
    return BusinessStats(
      accounts: await accounts(from, to), bills: bills, byDay: byDay, byHour: byHour,
      topItems: await topProducts(from, to), topProfit: [for (final r in items) (r['name'] as String, (r['p'] as num).toInt())],
      topCustomers: best.take(5).toList(),
    );
  }

  /// Best sellers by money taken, from the till and from invoices.
  Future<List<(String, int)>> topProducts(DateTime from, DateTime to, {int limit = 5}) async {
    final rows = await db.rawQuery(
        'SELECT name, SUM(t) t FROM ('
        "SELECT i.name AS name, i.line_total_cents AS t FROM sale_items i JOIN sales s ON s.id = i.sale_id WHERE s.created_at >= ? AND s.created_at < ? AND s.status != 'voided' "
        'UNION ALL '
        "SELECT it.description, it.line_total_cents FROM invoice_items it JOIN invoices v ON v.id = it.invoice_id WHERE v.kind IN ('invoice','receipt') AND v.status != 'cancelled' AND v.issue_date >= ? AND v.issue_date < ?"
        ') GROUP BY name ORDER BY t DESC LIMIT ?',
        [from.toUtc().toIso8601String(), to.toUtc().toIso8601String(), _dayKey(from), _dayKey(to), limit]);
    return [for (final r in rows) (r['name'] as String, (r['t'] as num).toInt())];
  }

  /// Who owes the most on unpaid invoices, biggest first.
  Future<List<(String, int)>> topDebtors({int limit = 5}) async {
    final out = <String, int>{};
    for (final i in await invoices(kind: InvoiceKind.invoice)) {
      if (!i.cancelled && i.balanceCents > 0) out[i.customerName] = (out[i.customerName] ?? 0) + i.balanceCents;
    }
    final list = out.entries.map((e) => (e.key, e.value)).toList()..sort((a, b) => b.$2.compareTo(a.$2));
    return list.take(limit).toList();
  }

  /// Unpaid invoice money by how long it has been waiting since the invoice date.
  Future<Map<String, int>> receivablesAgeing() async {
    final out = {'0-30 days': 0, '31-60 days': 0, '61-90 days': 0, 'Over 90 days': 0};
    final now = DateTime.now();
    for (final i in await invoices(kind: InvoiceKind.invoice)) {
      if (i.cancelled || i.balanceCents <= 0) continue;
      final age = now.difference(i.issueDate).inDays;
      final k = age <= 30 ? '0-30 days' : age <= 60 ? '31-60 days' : age <= 90 ? '61-90 days' : 'Over 90 days';
      out[k] = out[k]! + i.balanceCents;
    }
    return out;
  }

  /// What each customer still owes on unpaid invoices, by customer id.
  Future<Map<String, int>> invoiceBalancesByCustomer() async {
    final out = <String, int>{};
    for (final i in await invoices(kind: InvoiceKind.invoice)) {
      final id = i.customerId;
      if (id != null && !i.cancelled && i.balanceCents > 0) out[id] = (out[id] ?? 0) + i.balanceCents;
    }
    return out;
  }

  /// Orders from shops not yet turned into invoices.
  Future<List<Invoice>> ordersToDeliver() async =>
      (await invoices(kind: InvoiceKind.salesOrder)).where((o) => !o.cancelled && o.convertedTo == null).toList();

  // ---------------- Backup ----------------

  /// The whole shop as one JSON document, for saving to Google Drive, WhatsApp or a computer.
  Future<String> exportBackup({bool stamp = true}) async {
    final out = <String, Object?>{'app': 'kade_pos', 'format': 1, if (stamp) 'exported_at': nowIso()};
    for (final t in AppDb.tables) {
      out[t] = await db.query(t);
    }
    return jsonEncode(out);
  }

  /// Replaces everything on this phone with a backup file.
  Future<void> importBackup(String json) async {
    final Map<String, dynamic> data;
    try {
      data = jsonDecode(json) as Map<String, dynamic>;
    } catch (_) {
      throw PosException('That file is not a Mudalali backup');
    }
    if (data['app'] != 'kade_pos') throw PosException('That file is not a Mudalali backup');
    await db.transaction((t) async {
      for (final table in AppDb.tables.reversed) {
        await t.delete(table);
      }
      for (final table in AppDb.tables) {
        final batch = t.batch();
        for (final row in (data[table] as List? ?? const [])) {
          batch.insert(table, Map<String, Object?>.from(row as Map));
        }
        await batch.commit(noResult: true);
      }
    });
  }

  Future<void> wipe() async {
    await db.transaction((t) async {
      for (final table in AppDb.tables.reversed) {
        await t.delete(table);
      }
    });
  }

  /// Counts the Home screen needs for its getting-started guide and alerts.
  Future<({int products, int sales, int docs, int lowStock, int expenses})> dashboardCounts() async {
    Future<int> n(String sql) async => Sqflite.firstIntValue(await db.rawQuery(sql)) ?? 0;
    final ps = (await products()).where((p) => p.active || p.isMaterial).toList();
    final levels = await stockLevels();
    final usage = await dailyUsage();
    final cfg = await config();
    final low = ps.where((p) => p.trackStock && StockAlert.of(p, levels[p.id] ?? 0, usage[p.id] ?? 0, cfg).status != StockStatus.ok).length;
    return (
      products: ps.length,
      sales: await n("SELECT COUNT(*) FROM sales WHERE status != 'voided'"),
      docs: await n('SELECT COUNT(*) FROM invoices'),
      expenses: await n('SELECT COUNT(*) FROM expenses'),
      lowStock: low,
    );
  }
}

/// One line in "Latest bills": a till bill or an invoice.
class RecentBill {
  final String id, party, number, status;
  final bool till;
  final DateTime at;
  final int totalCents;
  RecentBill({required this.id, required this.till, required this.party, required this.number, required this.at, required this.totalCents, required this.status});
}

class BusinessStats {
  final Accounts accounts;
  final int bills;
  final Map<DateTime, int> byDay;

  /// Till sales by hour of the day, 0 to 23. Invoices have no time.
  final List<int> byHour;
  final List<(String, int)> topItems, topProfit, topCustomers;
  BusinessStats({required this.accounts, required this.bills, required this.byDay, required this.byHour, required this.topItems, required this.topProfit, required this.topCustomers});
  int get sales => accounts.income + accounts.vat;
  int get averageCents => bills == 0 ? 0 : (sales / bills).round();

  /// Average sales for each day of the week, Monday first.
  List<int> get byWeekday {
    final sum = List.filled(7, 0), n = List.filled(7, 0);
    final now = DateTime.now();
    for (final e in byDay.entries) {
      if (e.key.isAfter(now)) continue;
      sum[e.key.weekday - 1] += e.value;
      n[e.key.weekday - 1]++;
    }
    return [for (var i = 0; i < 7; i++) n[i] == 0 ? 0 : (sum[i] / n[i]).round()];
  }
}

enum StockStatus { out, low, soon, ok }

class StockAlert {
  final Product product;
  final double level, perDay;
  final StockStatus status;

  /// Days until it runs out at the current pace; infinite if it is not selling.
  final double daysLeft;

  /// Enough to cover [ShopConfig.orderDays] of sales and stay above the "Low stock at" level.
  final double suggestOrder;
  StockAlert(this.product, this.level, this.perDay, this.status, this.daysLeft, this.suggestOrder);

  factory StockAlert.of(Product p, double level, double perDay, ShopConfig? c) {
    final planDays = c?.planDays ?? 7, orderDays = c?.orderDays ?? 30;
    final daysLeft = perDay > 0 ? level.clamp(0, double.infinity) / perDay : double.infinity;
    final status = level <= 0
        ? StockStatus.out
        : level <= p.reorderLevel
            ? StockStatus.low
            : (planDays > 0 && daysLeft <= planDays)
                ? StockStatus.soon
                : StockStatus.ok;
    final target = p.reorderLevel + perDay * orderDays;
    var suggest = target - level.clamp(0, double.infinity);
    if (suggest < 0) suggest = 0;
    suggest = p.soldByWeight ? (suggest * 10).ceil() / 10 : suggest.ceilToDouble();
    return StockAlert(p, level, perDay, status, daysLeft, suggest);
  }

  String get label => switch (status) {
        StockStatus.out => 'None left',
        StockStatus.low => 'Running low',
        StockStatus.soon => 'Runs out in ${daysLeft.ceil()} ${daysLeft.ceil() == 1 ? 'day' : 'days'}',
        StockStatus.ok => 'OK',
      };
}

class Report {
  final int totalCents, bills, discountCents, returnsCents, serviceCents, profitCents;
  final int expensesCents, invoicePaidCents, invoicedCents, invoiceProfitCents;
  final Map<String, int> byDay;
  final List<Map<String, Object?>> top, methods, byStaff, expenses;
  Report({
    required this.totalCents, required this.bills, required this.discountCents, required this.returnsCents,
    required this.serviceCents, required this.profitCents, required this.byDay, required this.top, required this.methods,
    required this.byStaff, this.expenses = const [], this.expensesCents = 0, this.invoicePaidCents = 0,
    this.invoicedCents = 0, this.invoiceProfitCents = 0,
  });
  int get averageCents => bills == 0 ? 0 : (totalCents / bills).round();

  /// Gross profit on bills and invoices, less expenses.
  int get netProfitCents => profitCents + invoiceProfitCents - expensesCents;
}

class Accounts {
  final DateTime from, to;
  final int tillSales, tillCogs, docSales, docCogs, vat, purchased, toCollectCredit, toCollectInvoices, toPay, stockValue;
  final Map<String, int> expenses, moneyIn, moneyOut;
  Accounts({
    required this.from, required this.to, required this.tillSales, required this.tillCogs, required this.docSales, required this.docCogs,
    required this.vat, required this.expenses, required this.purchased, required this.moneyIn, required this.moneyOut,
    required this.toCollectCredit, required this.toCollectInvoices, required this.toPay, required this.stockValue,
  });
  int get income => tillSales + docSales;
  int get cogs => tillCogs + docCogs;
  int get grossProfit => income - cogs;
  int get expenseTotal => expenses.values.fold(0, (s, v) => s + v);
  int get netProfit => grossProfit - expenseTotal;
  int get inTotal => moneyIn.values.fold(0, (s, v) => s + v);
  int get outTotal => moneyOut.values.fold(0, (s, v) => s + v);
  int get toCollect => toCollectCredit + toCollectInvoices;
}
