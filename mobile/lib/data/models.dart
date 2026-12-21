import 'dart:convert';

/// Money is always whole cents (int) so totals never drift.
int toCents(String s) => ((double.tryParse(s.trim().replaceAll(',', '')) ?? 0) * 100).round();
String fromCents(int c) => (c / 100).toStringAsFixed(2);
double round3(double v) => (v * 1000).round() / 1000;

bool _b(Object? v) => v == 1 || v == true;

enum Role { cashier, manager, owner }

extension RoleX on Role {
  int get rank => index + 1;
  String get label => switch (this) { Role.cashier => 'Cashier', Role.manager => 'Manager', Role.owner => 'Owner' };
}

class Staff {
  final String id;
  final String name;
  final Role role;
  final String pinHash;
  final bool active;
  final double maxDiscountPct;
  final String createdAt;

  Staff({required this.id, required this.name, required this.role, required this.pinHash, this.active = true, this.maxDiscountPct = 0, required this.createdAt});

  bool atLeast(Role r) => role.rank >= r.rank;

  factory Staff.fromMap(Map<String, Object?> m) => Staff(
        id: m['id'] as String,
        name: m['name'] as String,
        role: Role.values.byName(m['role'] as String),
        pinHash: m['pin_hash'] as String,
        active: _b(m['active']),
        maxDiscountPct: (m['max_discount_pct'] as num).toDouble(),
        createdAt: m['created_at'] as String,
      );

  Map<String, Object?> toMap() => {
        'id': id, 'name': name, 'role': role.name, 'pin_hash': pinHash,
        'active': active ? 1 : 0, 'max_discount_pct': maxDiscountPct, 'created_at': createdAt,
      };
}

class Category {
  final String id;
  final String name;
  final int sort;
  final int color;
  Category({required this.id, required this.name, this.sort = 0, this.color = 0});
  factory Category.fromMap(Map<String, Object?> m) =>
      Category(id: m['id'] as String, name: m['name'] as String, sort: m['sort'] as int, color: m['color'] as int);
  Map<String, Object?> toMap() => {'id': id, 'name': name, 'sort': sort, 'color': color};
}

class Product {
  final String id;
  final String name;
  final String nameLocal;
  final String barcode;
  final String? categoryId;
  final String unit;
  final bool soldByWeight;
  final int costCents;
  final int priceCents;
  final bool trackStock;
  final double reorderLevel;
  final bool active;
  final String createdAt;

  Product({
    required this.id, required this.name, this.nameLocal = '', this.barcode = '', this.categoryId, this.unit = 'each',
    this.soldByWeight = false, this.costCents = 0, required this.priceCents, this.trackStock = true, this.reorderLevel = 0,
    this.active = true, required this.createdAt,
  });

  factory Product.fromMap(Map<String, Object?> m) => Product(
        id: m['id'] as String,
        name: m['name'] as String,
        nameLocal: m['name_local'] as String,
        barcode: m['barcode'] as String,
        categoryId: m['category_id'] as String?,
        unit: m['unit'] as String,
        soldByWeight: _b(m['sold_by_weight']),
        costCents: m['cost_cents'] as int,
        priceCents: m['price_cents'] as int,
        trackStock: _b(m['track_stock']),
        reorderLevel: (m['reorder_level'] as num).toDouble(),
        active: _b(m['active']),
        createdAt: m['created_at'] as String,
      );

  Map<String, Object?> toMap() => {
        'id': id, 'name': name, 'name_local': nameLocal, 'barcode': barcode, 'category_id': categoryId, 'unit': unit,
        'sold_by_weight': soldByWeight ? 1 : 0, 'cost_cents': costCents, 'price_cents': priceCents,
        'track_stock': trackStock ? 1 : 0, 'reorder_level': reorderLevel, 'active': active ? 1 : 0, 'created_at': createdAt,
      };
}

class Customer {
  final String id;
  final String name;
  final String phone;
  final int creditLimitCents;
  final String createdAt;
  Customer({required this.id, required this.name, this.phone = '', this.creditLimitCents = 0, required this.createdAt});
  factory Customer.fromMap(Map<String, Object?> m) => Customer(
      id: m['id'] as String, name: m['name'] as String, phone: m['phone'] as String,
      creditLimitCents: m['credit_limit_cents'] as int, createdAt: m['created_at'] as String);
  Map<String, Object?> toMap() =>
      {'id': id, 'name': name, 'phone': phone, 'credit_limit_cents': creditLimitCents, 'created_at': createdAt};
}

class Sale {
  final Map<String, Object?> m;
  Sale(this.m);
  String get id => m['id'] as String;
  String get billNo => m['bill_no'] as String;
  DateTime get createdAt => DateTime.parse(m['created_at'] as String).toLocal();
  String get staffId => m['staff_id'] as String;
  String? get customerId => m['customer_id'] as String?;
  String get tableName => m['table_name'] as String;
  int get subtotalCents => m['subtotal_cents'] as int;
  int get discountCents => m['discount_cents'] as int;
  int get serviceCents => m['service_cents'] as int;
  int get totalCents => m['total_cents'] as int;
  String get status => m['status'] as String;
  String? get originalSaleId => m['original_sale_id'] as String?;
  String? get voidReason => m['void_reason'] as String?;
}

class SaleItem {
  final Map<String, Object?> m;
  SaleItem(this.m);
  String get id => m['id'] as String;
  String get productId => m['product_id'] as String;
  String get name => m['name'] as String;
  String get nameLocal => m['name_local'] as String;
  double get qty => (m['qty'] as num).toDouble();
  String get unit => m['unit'] as String;
  int get unitPriceCents => m['unit_price_cents'] as int;
  int get costCents => m['cost_cents'] as int;
  int get discountCents => m['discount_cents'] as int;
  int get lineTotalCents => m['line_total_cents'] as int;
  String get note => m['note'] as String;
}

class Payment {
  final Map<String, Object?> m;
  Payment(this.m);
  String get method => m['method'] as String;
  int get amountCents => m['amount_cents'] as int;
  int get tenderedCents => m['tendered_cents'] as int;
  int get changeCents => m['change_cents'] as int;
  String get reference => m['reference'] as String;
}

class Shift {
  final Map<String, Object?> m;
  Shift(this.m);
  String get id => m['id'] as String;
  String get staffId => m['staff_id'] as String;
  DateTime get openedAt => DateTime.parse(m['opened_at'] as String).toLocal();
  DateTime? get closedAt => m['closed_at'] == null ? null : DateTime.parse(m['closed_at'] as String).toLocal();
  int get openingFloatCents => m['opening_float_cents'] as int;
  int? get expectedCashCents => m['expected_cash_cents'] as int?;
  int? get countedCashCents => m['counted_cash_cents'] as int?;
  int? get differenceCents => m['difference_cents'] as int?;
}

// ---------------- Cart (a bill being made, or an open table order) ----------------

class CartLine {
  final String key;
  final String productId;
  final String name;
  final String nameLocal;
  final String unit;
  final bool soldByWeight;
  double qty;
  final int unitPriceCents;
  final int costCents;
  int discountCents;
  String note;
  /// How much of this line has already gone to the kitchen.
  double sentQty;

  CartLine({
    required this.key, required this.productId, required this.name, this.nameLocal = '', required this.unit,
    this.soldByWeight = false, required this.qty, required this.unitPriceCents, this.costCents = 0,
    this.discountCents = 0, this.note = '', this.sentQty = 0,
  });

  int get grossCents => (unitPriceCents * qty).round();
  int get totalCents => grossCents - discountCents;

  Map<String, Object?> toJson() => {
        'key': key, 'productId': productId, 'name': name, 'nameLocal': nameLocal, 'unit': unit, 'soldByWeight': soldByWeight,
        'qty': qty, 'unitPriceCents': unitPriceCents, 'costCents': costCents, 'discountCents': discountCents,
        'note': note, 'sentQty': sentQty,
      };

  factory CartLine.fromJson(Map<String, dynamic> j) => CartLine(
        key: j['key'] as String, productId: j['productId'] as String, name: j['name'] as String,
        nameLocal: (j['nameLocal'] ?? '') as String, unit: j['unit'] as String, soldByWeight: j['soldByWeight'] as bool,
        qty: (j['qty'] as num).toDouble(), unitPriceCents: j['unitPriceCents'] as int, costCents: (j['costCents'] ?? 0) as int,
        discountCents: (j['discountCents'] ?? 0) as int, note: (j['note'] ?? '') as String,
        sentQty: ((j['sentQty'] ?? 0) as num).toDouble(),
      );
}

class Cart {
  List<CartLine> lines;
  int billDiscountCents;
  String? customerId;
  String tableName;
  /// The open order this cart came from, so it can be closed when paid.
  String? openOrderId;

  Cart({List<CartLine>? lines, this.billDiscountCents = 0, this.customerId, this.tableName = '', this.openOrderId})
      : lines = lines ?? [];

  bool get isEmpty => lines.isEmpty;
  int get subtotalCents => lines.fold(0, (s, l) => s + l.grossCents);
  int get lineDiscountCents => lines.fold(0, (s, l) => s + l.discountCents);
  int get discountCents => lineDiscountCents + billDiscountCents;
  int serviceCents(double pct) => pct <= 0 ? 0 : (((subtotalCents - discountCents) * pct) / 100).round();
  int totalCents(double servicePct) => (subtotalCents - discountCents + serviceCents(servicePct)).clamp(0, 1 << 52);
  double get itemCount => lines.fold(0.0, (s, l) => s + (l.soldByWeight ? 1 : l.qty));

  String encode() => jsonEncode({
        'lines': lines.map((l) => l.toJson()).toList(), 'billDiscountCents': billDiscountCents,
        'customerId': customerId, 'tableName': tableName,
      });

  factory Cart.decode(String s, {String? openOrderId}) {
    final j = jsonDecode(s) as Map<String, dynamic>;
    return Cart(
      lines: (j['lines'] as List).map((e) => CartLine.fromJson(e as Map<String, dynamic>)).toList(),
      billDiscountCents: (j['billDiscountCents'] ?? 0) as int,
      customerId: j['customerId'] as String?,
      tableName: (j['tableName'] ?? '') as String,
      openOrderId: openOrderId,
    );
  }
}

class PaymentInput {
  final String method; // cash, card, credit, qr, bank
  final int amountCents;
  final String reference;
  PaymentInput(this.method, this.amountCents, {this.reference = ''});
}

const paymentLabels = {'cash': 'Cash', 'card': 'Card', 'credit': 'Credit (pay later)', 'qr': 'QR / LankaQR', 'bank': 'Bank transfer'};

// ---------------- Shop configuration: what kind of business and which features are on ----------------

enum BusinessType { grocery, restaurant, retail }

extension BusinessTypeX on BusinessType {
  String get label => switch (this) {
        BusinessType.grocery => 'Grocery or mini mart',
        BusinessType.restaurant => 'Hotel, restaurant or café',
        BusinessType.retail => 'Other shop',
      };
  String get hint => switch (this) {
        BusinessType.grocery => 'Barcodes, loose goods by weight, stock, credit book',
        BusinessType.restaurant => 'Menu buttons, tables and open orders, kitchen tickets',
        BusinessType.retail => 'Pharmacy, hardware, clothing, phone shop and more',
      };
}

class Features {
  bool barcode, weighed, stock, credit, shifts, discounts, tables, kitchenTickets, menuGrid, localNames;
  Features({
    this.barcode = true, this.weighed = false, this.stock = true, this.credit = true, this.shifts = false,
    this.discounts = true, this.tables = false, this.kitchenTickets = false, this.menuGrid = false, this.localNames = false,
  });

  factory Features.preset(BusinessType t) => switch (t) {
        BusinessType.grocery => Features(weighed: true, localNames: true),
        BusinessType.restaurant => Features(barcode: false, stock: false, credit: false, tables: true, kitchenTickets: true, menuGrid: true, localNames: true),
        BusinessType.retail => Features(),
      };

  Map<String, Object?> toJson() => {
        'barcode': barcode, 'weighed': weighed, 'stock': stock, 'credit': credit, 'shifts': shifts, 'discounts': discounts,
        'tables': tables, 'kitchenTickets': kitchenTickets, 'menuGrid': menuGrid, 'localNames': localNames,
      };

  factory Features.fromJson(Map<String, dynamic> j, BusinessType t) {
    final d = Features.preset(t);
    bool g(String k, bool def) => (j[k] as bool?) ?? def;
    return Features(
      barcode: g('barcode', d.barcode), weighed: g('weighed', d.weighed), stock: g('stock', d.stock), credit: g('credit', d.credit),
      shifts: g('shifts', d.shifts), discounts: g('discounts', d.discounts), tables: g('tables', d.tables),
      kitchenTickets: g('kitchenTickets', d.kitchenTickets), menuGrid: g('menuGrid', d.menuGrid), localNames: g('localNames', d.localNames),
    );
  }
}

class ShopConfig {
  BusinessType type;
  Features features;
  String shopName, address, phone, receiptHeader, receiptFooter, currency, billPrefix;
  int tableCount;
  double servicePct;
  bool managerApproval;
  int nextBillNo;

  ShopConfig({
    required this.type, required this.features, required this.shopName, this.address = '', this.phone = '',
    this.receiptHeader = '', this.receiptFooter = 'Thank you, come again!', this.currency = 'Rs', this.billPrefix = 'A',
    this.tableCount = 0, this.servicePct = 0, this.managerApproval = true, this.nextBillNo = 1,
  });

  Map<String, Object?> toJson() => {
        'type': type.name, 'features': features.toJson(), 'shopName': shopName, 'address': address, 'phone': phone,
        'receiptHeader': receiptHeader, 'receiptFooter': receiptFooter, 'currency': currency, 'billPrefix': billPrefix,
        'tableCount': tableCount, 'servicePct': servicePct, 'managerApproval': managerApproval, 'nextBillNo': nextBillNo,
      };

  factory ShopConfig.fromJson(Map<String, dynamic> j) {
    final t = BusinessType.values.byName((j['type'] ?? 'grocery') as String);
    return ShopConfig(
      type: t,
      features: Features.fromJson((j['features'] ?? {}) as Map<String, dynamic>, t),
      shopName: (j['shopName'] ?? 'My shop') as String,
      address: (j['address'] ?? '') as String,
      phone: (j['phone'] ?? '') as String,
      receiptHeader: (j['receiptHeader'] ?? '') as String,
      receiptFooter: (j['receiptFooter'] ?? '') as String,
      currency: (j['currency'] ?? 'Rs') as String,
      billPrefix: (j['billPrefix'] ?? 'A') as String,
      tableCount: (j['tableCount'] ?? 0) as int,
      servicePct: ((j['servicePct'] ?? 0) as num).toDouble(),
      managerApproval: (j['managerApproval'] ?? true) as bool,
      nextBillNo: (j['nextBillNo'] ?? 1) as int,
    );
  }
}
