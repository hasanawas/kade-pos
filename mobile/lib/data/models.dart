import 'dart:convert';
import 'dart:math';

import 'industries.dart';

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

/// Details are kept as plain lines, "Size: M", so they also read well where they are printed.
String encodeDetails(Map<String, String> d) => [for (final e in d.entries) if (e.value.trim().isNotEmpty) '${e.key}: ${e.value.trim().replaceAll('\n', ' ')}'].join('\n');

Map<String, String> decodeDetails(String? s) => {
      for (final l in (s ?? '').split('\n'))
        if (l.indexOf(': ') case final i when i > 0) l.substring(0, i): l.substring(i + 2),
    };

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

  /// Price for shops and other businesses buying in bulk. 0 means use [priceCents].
  final int wholesaleCents;

  /// A raw material or packing item: used in production, not sold at the counter.
  final bool isMaterial;

  /// What this kind of business writes down about it, such as size or best before. See industries.dart.
  final Map<String, String> details;

  Product({
    required this.id, required this.name, this.nameLocal = '', this.barcode = '', this.categoryId, this.unit = 'each',
    this.soldByWeight = false, this.costCents = 0, required this.priceCents, this.trackStock = true, this.reorderLevel = 0,
    this.active = true, required this.createdAt, this.wholesaleCents = 0, this.isMaterial = false, this.details = const {},
  });

  int priceFor(String tier) => tier == 'wholesale' && wholesaleCents > 0 ? wholesaleCents : priceCents;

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
        wholesaleCents: (m['wholesale_cents'] as int?) ?? 0,
        isMaterial: _b(m['is_material'] ?? 0),
        details: decodeDetails(m['details'] as String?),
      );

  Map<String, Object?> toMap() => {
        'id': id, 'name': name, 'name_local': nameLocal, 'barcode': barcode, 'category_id': categoryId, 'unit': unit,
        'sold_by_weight': soldByWeight ? 1 : 0, 'cost_cents': costCents, 'price_cents': priceCents,
        'track_stock': trackStock ? 1 : 0, 'reorder_level': reorderLevel, 'active': active ? 1 : 0, 'created_at': createdAt,
        'wholesale_cents': wholesaleCents, 'is_material': isMaterial ? 1 : 0, 'details': encodeDetails(details),
      };
}

class Customer {
  final String id;
  final String name;
  final String phone;
  final String email;
  final String address;
  final int creditLimitCents;
  final String createdAt;

  /// 'retail' or 'wholesale' (a shop or business that gets price for shops).
  final String priceTier;

  /// Delivery route or area, for suppliers with vans and sales reps.
  final String route;

  /// Who to talk to at a shop or business, its VAT/BR number, how many days it gets to pay (0 = the business default), and notes.
  final String contactPerson, taxNo, note;
  final int payDays;

  /// In [payDays]: pays the last bill when the next one is brought.
  static const billToBill = -1;
  Customer({required this.id, required this.name, this.phone = '', this.email = '', this.address = '', this.creditLimitCents = 0, required this.createdAt, this.priceTier = 'retail', this.route = '',
      this.contactPerson = '', this.taxNo = '', this.payDays = 0, this.note = ''});
  bool get isShop => priceTier == 'wholesale';
  factory Customer.fromMap(Map<String, Object?> m) => Customer(
      id: m['id'] as String, name: m['name'] as String, phone: m['phone'] as String,
      email: (m['email'] as String?) ?? '', address: (m['address'] as String?) ?? '',
      creditLimitCents: m['credit_limit_cents'] as int, createdAt: m['created_at'] as String,
      priceTier: (m['price_tier'] as String?) ?? 'retail', route: (m['route'] as String?) ?? '',
      contactPerson: (m['contact_person'] as String?) ?? '', taxNo: (m['tax_no'] as String?) ?? '', payDays: (m['pay_days'] as int?) ?? 0, note: (m['note'] as String?) ?? '');
  Map<String, Object?> toMap() => {
        'id': id, 'name': name, 'phone': phone, 'email': email, 'address': address,
        'credit_limit_cents': creditLimitCents, 'created_at': createdAt, 'price_tier': priceTier, 'route': route,
        'contact_person': contactPerson, 'tax_no': taxNo, 'pay_days': payDays, 'note': note,
      };
}

class Supplier {
  final String id, name, phone, email, address, note;
  Supplier({required this.id, required this.name, this.phone = '', this.email = '', this.address = '', this.note = ''});
  factory Supplier.fromMap(Map<String, Object?> m) => Supplier(
      id: m['id'] as String, name: m['name'] as String, phone: (m['phone'] as String?) ?? '',
      email: (m['email'] as String?) ?? '', address: (m['address'] as String?) ?? '', note: (m['note'] as String?) ?? '');
  Map<String, Object?> toMap() => {'id': id, 'name': name, 'phone': phone, 'email': email, 'address': address, 'note': note};
}

const expenseCategories = [
  'Goods', 'Rent', 'Electricity', 'Water', 'Gas', 'Salaries', 'Transport', 'Phone and internet',
  'Repairs', 'Packaging', 'Cleaning', 'Bank charges', 'Taxes and fees', 'Other',
];

class Expense {
  final Map<String, Object?> m;
  Expense(this.m);
  String get id => m['id'] as String;
  DateTime get createdAt => DateTime.parse(m['created_at'] as String).toLocal();
  String get category => m['category'] as String;
  String get description => m['description'] as String;
  int get amountCents => m['amount_cents'] as int;
  String get method => m['method'] as String;
  String? get supplierId => m['supplier_id'] as String?;
}

/// The kinds of document the app can make. Each can be switched on or off in Settings.
enum InvoiceKind { invoice, quotation, receipt, proforma, delivery, creditNote, purchaseOrder, salesOrder }

extension InvoiceKindX on InvoiceKind {
  String get label => switch (this) {
        InvoiceKind.invoice => 'Invoice',
        InvoiceKind.quotation => 'Quotation',
        InvoiceKind.receipt => 'Cash receipt',
        InvoiceKind.proforma => 'Proforma invoice',
        InvoiceKind.delivery => 'Delivery note',
        InvoiceKind.creditNote => 'Credit note',
        InvoiceKind.purchaseOrder => 'Purchase order',
        InvoiceKind.salesOrder => 'Order',
      };
  String get plural => switch (this) {
        InvoiceKind.delivery => 'Delivery notes',
        InvoiceKind.creditNote => 'Credit notes',
        InvoiceKind.purchaseOrder => 'Purchase orders',
        InvoiceKind.proforma => 'Proforma',
        InvoiceKind.receipt => 'Receipts',
        _ => '${label}s',
      };
  String get hint => switch (this) {
        InvoiceKind.invoice => 'Bill a customer who pays later; track what is owed',
        InvoiceKind.quotation => 'A price offer; turn it into an invoice when accepted',
        InvoiceKind.receipt => 'Paid in full on the spot (for home businesses and orders)',
        InvoiceKind.proforma => 'An advance bill before delivery or for a bank or import',
        InvoiceKind.delivery => 'What was delivered, without prices',
        InvoiceKind.creditNote => 'Money or goods given back to a customer',
        InvoiceKind.purchaseOrder => 'An order you send to a supplier',
        InvoiceKind.salesOrder => "A shop's order: pack it, deliver it, then make the invoice",
      };
  String get defaultPrefix => switch (this) {
        InvoiceKind.invoice => 'INV-',
        InvoiceKind.quotation => 'QT-',
        InvoiceKind.receipt => 'RC-',
        InvoiceKind.proforma => 'PF-',
        InvoiceKind.delivery => 'DN-',
        InvoiceKind.creditNote => 'CN-',
        InvoiceKind.purchaseOrder => 'PO-',
        InvoiceKind.salesOrder => 'SO-',
      };

  /// Invoices collect payments over time, and orders can take an advance. Cash receipts are paid when made.
  bool get takesPayments => this == InvoiceKind.invoice || this == InvoiceKind.salesOrder;

  /// -1 takes goods out of stock, +1 puts them back, 0 leaves stock alone.
  int get stockSign => switch (this) {
        InvoiceKind.invoice || InvoiceKind.receipt => -1,
        InvoiceKind.creditNote => 1,
        _ => 0,
      };

  /// +1 counts as income in reports, -1 as money given back.
  int get salesSign => stockSign == 0 ? 0 : -stockSign;
  bool get showsPrices => this != InvoiceKind.delivery;
  String get partyLabel => switch (this) {
        InvoiceKind.quotation || InvoiceKind.proforma => 'Prepared for',
        InvoiceKind.delivery => 'Deliver to',
        InvoiceKind.purchaseOrder => 'Supplier',
        InvoiceKind.salesOrder => 'Order from',
        InvoiceKind.receipt => 'Received from',
        _ => 'Bill to',
      };
  String? get dueLabel => switch (this) {
        InvoiceKind.invoice => 'Due date',
        InvoiceKind.quotation || InvoiceKind.proforma => 'Valid until',
        InvoiceKind.purchaseOrder || InvoiceKind.salesOrder => 'Deliver by',
        _ => null,
      };
}

/// How invoices look. Every part can be switched on or off.
class InvoiceStyle {
  String template; // modern, classic, side, elegant, simple
  int color;
  String paper; // a4, a5, letter
  bool showLogo, showSignature, showItemNo, showDiscount, showBank, showTerms, showTaxNo, showQr, showPhotos;
  String footer;
  InvoiceStyle({
    this.template = 'modern', this.color = 0xFF15304B, this.paper = 'a4', this.showLogo = true, this.showSignature = true,
    this.showItemNo = true, this.showDiscount = true, this.showBank = true, this.showTerms = true, this.showTaxNo = true,
    this.showQr = false, this.footer = 'Thank you for your business.', this.showPhotos = true,
  });
  Map<String, Object?> toJson() => {
        'template': template, 'color': color, 'paper': paper, 'showLogo': showLogo, 'showSignature': showSignature,
        'showItemNo': showItemNo, 'showDiscount': showDiscount, 'showBank': showBank, 'showTerms': showTerms,
        'showTaxNo': showTaxNo, 'showQr': showQr, 'footer': footer, 'showPhotos': showPhotos,
      };
  factory InvoiceStyle.fromJson(Map<String, dynamic> j) {
    final d = InvoiceStyle();
    bool b(String k, bool v) => (j[k] as bool?) ?? v;
    return InvoiceStyle(
      template: (j['template'] as String?) ?? d.template, color: (j['color'] as int?) ?? d.color, paper: (j['paper'] as String?) ?? d.paper,
      showLogo: b('showLogo', d.showLogo), showSignature: b('showSignature', d.showSignature), showItemNo: b('showItemNo', d.showItemNo),
      showDiscount: b('showDiscount', d.showDiscount), showBank: b('showBank', d.showBank), showTerms: b('showTerms', d.showTerms),
      showTaxNo: b('showTaxNo', d.showTaxNo), showQr: b('showQr', d.showQr), footer: (j['footer'] as String?) ?? d.footer,
      showPhotos: b('showPhotos', d.showPhotos),
    );
  }
}

/// A line on an invoice or quotation, from a product or typed in.
class InvoiceLine {
  String? productId;
  String description;
  double qty;
  String unit;
  int unitPriceCents, costCents, discountCents;
  InvoiceLine({this.productId, required this.description, this.qty = 1, this.unit = 'each', required this.unitPriceCents, this.costCents = 0, this.discountCents = 0});
  int get totalCents => (qty * unitPriceCents).round() - discountCents;
  factory InvoiceLine.fromMap(Map<String, Object?> m) => InvoiceLine(
        productId: m['product_id'] as String?,
        description: m['description'] as String,
        qty: (m['qty'] as num).toDouble(),
        unit: m['unit'] as String,
        unitPriceCents: m['unit_price_cents'] as int,
        costCents: m['cost_cents'] as int,
        discountCents: m['discount_cents'] as int,
      );
  InvoiceLine copy() => InvoiceLine(productId: productId, description: description, qty: qty, unit: unit, unitPriceCents: unitPriceCents, costCents: costCents, discountCents: discountCents);
}

class Invoice {
  final Map<String, Object?> m;
  final int paidCents;
  Invoice(this.m, {this.paidCents = 0});
  String get id => m['id'] as String;
  InvoiceKind get kind => InvoiceKind.values.byName(m['kind'] as String);
  String get number => m['number'] as String;
  String get rawStatus => m['status'] as String;
  String? get customerId => m['customer_id'] as String?;
  String get customerName => m['customer_name'] as String;
  String get customerPhone => m['customer_phone'] as String;
  String get customerEmail => m['customer_email'] as String;
  String get customerAddress => m['customer_address'] as String;
  DateTime get issueDate => DateTime.parse(m['issue_date'] as String);
  DateTime? get dueDate => m['due_date'] == null ? null : DateTime.parse(m['due_date'] as String);
  int get subtotalCents => m['subtotal_cents'] as int;
  int get discountCents => m['discount_cents'] as int;
  double get taxPct => (m['tax_pct'] as num).toDouble();
  int get taxCents => m['tax_cents'] as int;
  int get totalCents => m['total_cents'] as int;
  String get notes => m['notes'] as String;
  Map<String, String> get details => decodeDetails(m['details'] as String?);
  String? get convertedTo => m['converted_to'] as String?;
  int get balanceCents => totalCents - paidCents;
  bool get cancelled => rawStatus == 'cancelled';

  /// How much of an order has been paid, in words.
  String get payStatus => totalCents > 0 && balanceCents <= 0 ? 'Fully paid' : (paidCents > 0 ? 'Advance paid' : 'Not paid');

  /// An open order whose date has passed.
  bool get late {
    final d = dueDate, n = DateTime.now();
    return d != null && !cancelled && convertedTo == null && d.isBefore(DateTime(n.year, n.month, n.day));
  }

  /// What to show: Paid, Part paid, Overdue, Unpaid; for quotations Open or Accepted.
  String get status {
    if (cancelled) return 'Cancelled';
    if (kind == InvoiceKind.quotation || kind == InvoiceKind.proforma) return convertedTo != null ? 'Accepted' : 'Open';
    if (kind == InvoiceKind.salesOrder) return convertedTo != null ? 'Invoiced' : 'To deliver';
    if (kind == InvoiceKind.receipt) return 'Paid';
    if (kind == InvoiceKind.delivery) return 'Delivered';
    if (kind == InvoiceKind.creditNote) return 'Issued';
    if (kind == InvoiceKind.purchaseOrder) return 'Ordered';
    if (balanceCents <= 0) return 'Paid';
    final due = dueDate;
    final today = DateTime.now();
    if (due != null && due.isBefore(DateTime(today.year, today.month, today.day))) return 'Late';
    return paidCents > 0 ? 'Part paid' : 'Unpaid';
  }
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

  /// What this kind of business writes on a bill, such as the vehicle number.
  Map<String, String> get details => decodeDetails(m['note'] as String?);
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

/// Lines on a till bill that are only a price, with no item behind them. Each has its own id so returns can tell them apart.
const typedPrefix = 'typed:';
bool isTypedPrice(String productId) => productId.startsWith(typedPrefix);

class Cart {
  List<CartLine> lines;
  int _discountFixed;

  /// A discount on the whole bill as a percentage. It follows the bill as items are added. 0 means an amount is used.
  double billDiscountPct;
  String? customerId;
  String tableName;

  /// What the shop calls this bill while it is open, such as "Bill 2" or "lady in blue".
  String name;

  /// What this kind of business writes on a bill, such as the vehicle number.
  Map<String, String> details = {};

  /// The open order this cart came from, so it can be closed when paid.
  String? openOrderId;

  Cart({List<CartLine>? lines, int billDiscountCents = 0, this.billDiscountPct = 0, this.customerId, this.tableName = '', this.name = '', this.openOrderId})
      : lines = lines ?? [],
        _discountFixed = billDiscountCents;

  /// What the bill discount is taken from.
  int get discountBaseCents => subtotalCents - lineDiscountCents;
  int get billDiscountCents => billDiscountPct > 0 ? (discountBaseCents * billDiscountPct / 100).round() : _discountFixed.clamp(0, discountBaseCents < 0 ? 0 : discountBaseCents);
  set billDiscountCents(int cents) {
    _discountFixed = cents;
    billDiscountPct = 0;
  }

  bool get isEmpty => lines.isEmpty;
  int get subtotalCents => lines.fold(0, (s, l) => s + l.grossCents);
  int get lineDiscountCents => lines.fold(0, (s, l) => s + l.discountCents);
  int get discountCents => lineDiscountCents + billDiscountCents;
  int serviceCents(double pct) => pct <= 0 ? 0 : (((subtotalCents - discountCents) * pct) / 100).round();
  int totalCents(double servicePct) => max(0, subtotalCents - discountCents + serviceCents(servicePct));
  double get itemCount => lines.fold(0.0, (s, l) => s + (l.soldByWeight ? 1 : l.qty));

  String encode() => jsonEncode({
        'lines': lines.map((l) => l.toJson()).toList(), 'billDiscountCents': _discountFixed, 'billDiscountPct': billDiscountPct,
        'customerId': customerId, 'tableName': tableName, 'name': name, 'details': details,
      });

  factory Cart.decode(String s, {String? openOrderId}) {
    final j = jsonDecode(s) as Map<String, dynamic>;
    return Cart(
      lines: (j['lines'] as List).map((e) => CartLine.fromJson(e as Map<String, dynamic>)).toList(),
      billDiscountCents: (j['billDiscountCents'] ?? 0) as int,
      billDiscountPct: ((j['billDiscountPct'] ?? 0) as num).toDouble(),
      customerId: j['customerId'] as String?,
      tableName: (j['tableName'] ?? '') as String,
      name: (j['name'] ?? '') as String,
      openOrderId: openOrderId,
    )..details = {for (final e in ((j['details'] ?? const {}) as Map).entries) e.key as String: e.value as String};
  }
}

class PaymentInput {
  final String method; // cash, card, credit, qr, bank
  final int amountCents;
  final String reference;
  PaymentInput(this.method, this.amountCents, {this.reference = ''});
}

const paymentLabels = {
  'cash': 'Cash', 'card': 'Card', 'credit': 'Credit (pay later)', 'qr': 'QR / LankaQR', 'bank': 'Bank transfer',
  'cheque': 'Cheque', 'wallet': 'eZ Cash / mobile wallet', 'other': 'Other',
};

/// Ways money can come in or go out (credit is only for till sales to known customers).
const payMethods = ['cash', 'card', 'qr', 'bank', 'cheque', 'wallet', 'other'];

/// What to ask for after choosing a payment method.
String referenceLabel(String method) => switch (method) {
      'card' => 'Approval code on the slip (optional)',
      'qr' || 'wallet' => 'Transaction ID (optional)',
      'bank' => 'Transfer reference (optional)',
      'other' => 'How was it paid?',
      _ => 'Reference (optional)',
    };

class Purchase {
  final Map<String, Object?> m;
  final int paidCents;
  Purchase(this.m, {this.paidCents = 0});
  String get id => m['id'] as String;
  String get number => m['number'] as String;
  String? get supplierId => m['supplier_id'] as String?;
  String get supplierName => m['supplier_name'] as String;
  String get billRef => m['bill_ref'] as String;
  DateTime get date => DateTime.parse(m['purchase_date'] as String);
  int get totalCents => m['total_cents'] as int;
  int get discountCents => m['discount_cents'] as int;
  String get notes => m['notes'] as String;
  bool get cancelled => m['status'] == 'cancelled';
  int get balanceCents => totalCents - paidCents;
  String get status => cancelled ? 'Cancelled' : (balanceCents <= 0 ? 'Paid' : (paidCents > 0 ? 'Part paid' : 'To pay'));
}

class PurchaseLine {
  final Product? product;
  String description;
  double qty;
  String unit;
  int unitCostCents;
  PurchaseLine({this.product, required this.description, this.qty = 1, this.unit = 'each', this.unitCostCents = 0});
  int get totalCents => (qty * unitCostCents).round();
}

// ---------------- Shop configuration: what kind of business and which features are on ----------------

enum BusinessType { grocery, restaurant, retail, services, manufacturer, home }

extension BusinessTypeX on BusinessType {
  String get label => switch (this) {
        BusinessType.grocery => 'Shop',
        BusinessType.restaurant => 'Hotel',
        BusinessType.retail => 'Shop',
        BusinessType.services => 'Services',
        BusinessType.manufacturer => 'Supplier',
        BusinessType.home => 'Home business',
      };

  /// What this business calls the things it sells.
  String get items => switch (this) { BusinessType.restaurant => 'Menu', BusinessType.services => 'Services', BusinessType.home || BusinessType.manufacturer => 'Products', _ => 'Items' };
  bool get isSupplier => this == BusinessType.manufacturer;
  bool get sellsServices => this == BusinessType.restaurant || this == BusinessType.services;
}

/// What the business does: runs a shop, supplies shops (makes, wholesales or distributes), both,
/// or makes things to order at home.
enum BusinessRole { shop, supplier, both, home }

extension BusinessRoleX on BusinessRole {
  String get short => switch (this) { BusinessRole.shop => 'Sell to customers', BusinessRole.supplier => 'Supply shops', BusinessRole.both => 'Both', BusinessRole.home => 'Home business' };
  bool get hasShop => this == BusinessRole.shop || this == BusinessRole.both;
  bool get hasSupplier => this == BusinessRole.supplier || this == BusinessRole.both;
}

/// The first page and menus each kind of business gets. A business that does both can switch between shop and supplier.
enum Portal { shop, supplier, home }

class Features {
  bool barcode, weighed, stock, credit, shifts, discounts, tables, kitchenTickets, menuGrid, localNames, invoices, expenses, suppliers;

  /// Supplier side: recipes and production runs; price for shops for shops; orders from shops.
  bool production, wholesale, orders;

  /// The shop counter (Sell tab). A supplier switches it on when they also sell to the public.
  bool retail;
  Features({
    this.barcode = true, this.weighed = false, this.stock = true, this.credit = true, this.shifts = false,
    this.discounts = true, this.tables = false, this.kitchenTickets = false, this.menuGrid = false, this.localNames = false,
    this.invoices = true, this.expenses = true, this.suppliers = true,
    this.production = false, this.wholesale = false, this.orders = false, this.retail = true,
  });

  /// Supplying shops means making things or a price for shops. A counter that takes orders (a tailor,
  /// a garage) is still a shop; orders alone without a counter is a supplier.
  bool get supplierSide => production || wholesale || (orders && !retail);
  BusinessRole get role => !supplierSide ? BusinessRole.shop : (retail ? BusinessRole.both : BusinessRole.supplier);

  /// Turns the shop counter and the supplier tools on or off to match [r].
  void applyRole(BusinessRole r) {
    retail = r.hasShop;
    production = wholesale = r.hasSupplier;
    orders = r.hasSupplier || r == BusinessRole.home;
  }

  factory Features.preset(BusinessType t) => switch (t) {
        BusinessType.grocery => Features(weighed: true, localNames: true),
        BusinessType.restaurant => Features(barcode: false, menuGrid: true, localNames: true),
        BusinessType.retail => Features(),
        BusinessType.services => Features(barcode: false, stock: false, menuGrid: true),
        BusinessType.manufacturer => Features(barcode: false, production: true, wholesale: true, orders: true, retail: false),
        BusinessType.home => Features(orders: true, retail: false),
      };

  Map<String, Object?> toJson() => {
        'barcode': barcode, 'weighed': weighed, 'stock': stock, 'credit': credit, 'shifts': shifts, 'discounts': discounts,
        'tables': tables, 'kitchenTickets': kitchenTickets, 'menuGrid': menuGrid, 'localNames': localNames,
        'invoices': invoices, 'expenses': expenses, 'suppliers': suppliers,
        'production': production, 'wholesale': wholesale, 'orders': orders, 'retail': retail,
      };

  factory Features.fromJson(Map<String, dynamic> j, BusinessType t) {
    final d = Features.preset(t);
    bool g(String k, bool def) => (j[k] as bool?) ?? def;
    return Features(
      barcode: g('barcode', d.barcode), weighed: g('weighed', d.weighed), stock: g('stock', d.stock), credit: g('credit', d.credit),
      shifts: g('shifts', d.shifts), discounts: g('discounts', d.discounts), tables: g('tables', d.tables),
      kitchenTickets: g('kitchenTickets', d.kitchenTickets), menuGrid: g('menuGrid', d.menuGrid), localNames: g('localNames', d.localNames),
      invoices: g('invoices', d.invoices), expenses: g('expenses', d.expenses), suppliers: g('suppliers', d.suppliers),
      production: g('production', d.production), wholesale: g('wholesale', d.wholesale), orders: g('orders', d.orders), retail: g('retail', d.retail),
    );
  }
}

class ShopConfig {
  BusinessType type;
  Features features;
  String shopName, address, phone, receiptHeader, receiptFooter, currency, billPrefix;

  /// The country picked for the currency (an id in currencies.dart), or '' when the symbol was typed by hand.
  String country;
  String ownerName, email, taxNo, invoicePrefix, quotePrefix, invoiceTerms, bankDetails;
  int tableCount;
  double servicePct, taxPct;
  bool managerApproval, pinLock, hideGuide = false;
  String lastBackupAt;

  /// Stock alerts: the "Low stock at" level new products start with, how many days ahead to warn
  /// (from how fast each item sells; 0 = off), and how many days of stock a suggested order covers.
  double lowStockDefault = 10;
  int planDays = 7, orderDays = 30;

  /// The portal last open, for a business that both supplies shops and sells to the public.
  Portal lastPortal = Portal.supplier;
  BusinessRole get role => type == BusinessType.home ? BusinessRole.home : features.role;

  /// The portal to show: the last one used when the business does both, otherwise its only one.
  Portal get portal => switch (role) {
        BusinessRole.shop => Portal.shop,
        BusinessRole.supplier => Portal.supplier,
        BusinessRole.home => Portal.home,
        BusinessRole.both => lastPortal == Portal.shop ? Portal.shop : Portal.supplier,
      };
  int nextBillNo, nextInvoiceNo, nextQuoteNo, dueDays;
  Map<String, String> docPrefixes;
  Map<String, int> docNext;
  List<String> enabledDocs;
  InvoiceStyle style;
  Map<String, String> docNotes;

  /// The owner's own word for what they sell, or '' for the usual one of this kind of business.
  String itemsName;
  String get itemsWord => itemsName.isNotEmpty ? itemsName : (line.word.isNotEmpty ? line.word : type.items);

  /// The costs this business has every month, such as rent. Null until the owner changes the usual ones.
  List<String>? monthlyCosts;

  /// The ready list of things to sell once the owner has changed it; null for the industry's own.
  List<Map<String, dynamic>>? readyList;

  /// Customers pay the last bill when the next one is brought, unless something else is set for them.
  bool billToBill;

  /// The line of business picked at setup (an id in industries.dart), or '' for older businesses.
  String industry;

  /// How till bills look: modern, table, elegant, big or plain.
  String billDesign;

  ShopConfig({
    required this.type, required this.features, required this.shopName, this.address = '', this.phone = '',
    this.receiptHeader = '', this.receiptFooter = 'Thank you, come again!', this.currency = 'Rs', this.country = 'lk', this.billPrefix = 'A',
    this.tableCount = 0, this.servicePct = 0, this.managerApproval = true, this.nextBillNo = 1,
    this.ownerName = '', this.email = '', this.taxNo = '', this.invoicePrefix = 'INV-', this.quotePrefix = 'QT-',
    this.invoiceTerms = 'Payment due within 14 days.', this.bankDetails = '', this.taxPct = 0,
    this.nextInvoiceNo = 1, this.nextQuoteNo = 1, this.dueDays = 14, this.pinLock = false, this.lastBackupAt = '',
    Map<String, String>? docPrefixes, Map<String, int>? docNext, List<String>? enabledDocs, InvoiceStyle? style, Map<String, String>? docNotes, this.billDesign = 'modern', this.itemsName = '', this.industry = '', this.monthlyCosts, this.readyList, this.billToBill = false,
  })  : docPrefixes = docPrefixes ?? {},
        docNext = docNext ?? {},
        enabledDocs = enabledDocs ?? ['invoice', 'quotation', 'receipt', 'delivery', 'creditNote'],
        style = style ?? InvoiceStyle(),
        docNotes = docNotes ?? {};

  String prefixFor(InvoiceKind k) => switch (k) {
        InvoiceKind.invoice => invoicePrefix,
        InvoiceKind.quotation => quotePrefix,
        _ => docPrefixes[k.name] ?? k.defaultPrefix,
      };

  /// Returns the next number for this kind of document and moves the counter on.
  String takeNumber(InvoiceKind k) {
    final int n;
    switch (k) {
      case InvoiceKind.invoice:
        n = nextInvoiceNo++;
      case InvoiceKind.quotation:
        n = nextQuoteNo++;
      default:
        n = docNext[k.name] ?? 1;
        docNext[k.name] = n + 1;
    }
    return '${prefixFor(k)}${n.toString().padLeft(4, '0')}';
  }

  /// The document types in use. Orders from shops come right after invoices, as suppliers use them most.
  List<InvoiceKind> get docKinds => [
        InvoiceKind.invoice,
        if (features.orders || enabledDocs.contains('salesOrder')) InvoiceKind.salesOrder,
        for (final k in InvoiceKind.values)
          if (k != InvoiceKind.invoice && k != InvoiceKind.salesOrder && enabledDocs.contains(k.name)) k,
      ];

  /// Keeps the counters that other screens may have moved on.
  void keepCountersFrom(ShopConfig now) {
    nextBillNo = now.nextBillNo;
    nextInvoiceNo = now.nextInvoiceNo;
    nextQuoteNo = now.nextQuoteNo;
    docNext = Map.of(now.docNext);
    lastBackupAt = now.lastBackupAt;
    lastPortal = now.lastPortal;
  }

  Map<String, Object?> toJson() => {
        'type': type.name, 'features': features.toJson(), 'shopName': shopName, 'address': address, 'phone': phone,
        'receiptHeader': receiptHeader, 'receiptFooter': receiptFooter, 'currency': currency, 'country': country, 'billPrefix': billPrefix, 'billDesign': billDesign, 'itemsName': itemsName, 'industry': industry, 'monthlyCosts': monthlyCosts, if (readyList != null) 'readyList': readyList, 'billToBill': billToBill,
        'tableCount': tableCount, 'servicePct': servicePct, 'managerApproval': managerApproval, 'nextBillNo': nextBillNo,
        'ownerName': ownerName, 'email': email, 'taxNo': taxNo, 'invoicePrefix': invoicePrefix, 'quotePrefix': quotePrefix,
        'invoiceTerms': invoiceTerms, 'bankDetails': bankDetails, 'taxPct': taxPct, 'nextInvoiceNo': nextInvoiceNo,
        'nextQuoteNo': nextQuoteNo, 'dueDays': dueDays, 'pinLock': pinLock, 'hideGuide': hideGuide, 'lastBackupAt': lastBackupAt, 'lastPortal': lastPortal.name,
        'lowStockDefault': lowStockDefault, 'planDays': planDays, 'orderDays': orderDays,
        'docPrefixes': docPrefixes, 'docNext': docNext, 'enabledDocs': enabledDocs, 'style': style.toJson(), 'docNotes': docNotes,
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
      // Businesses made before the currency list: Rs meant Sri Lanka, anything else was typed by hand.
      country: (j['country'] ?? ((j['currency'] ?? 'Rs') == 'Rs' ? 'lk' : '')) as String,
      billPrefix: (j['billPrefix'] ?? 'A') as String,
      // Businesses from before there was a choice keep the bill they know.
      billDesign: (j['billDesign'] ?? 'plain') as String,
      itemsName: (j['itemsName'] ?? '') as String,
      industry: (j['industry'] ?? '') as String,
      monthlyCosts: (j['monthlyCosts'] as List?)?.cast<String>(),
      readyList: (j['readyList'] as List?)?.cast<Map<String, dynamic>>(),
      billToBill: (j['billToBill'] ?? false) as bool,
      tableCount: (j['tableCount'] ?? 0) as int,
      servicePct: ((j['servicePct'] ?? 0) as num).toDouble(),
      managerApproval: (j['managerApproval'] ?? true) as bool,
      nextBillNo: (j['nextBillNo'] ?? 1) as int,
      ownerName: (j['ownerName'] ?? '') as String,
      email: (j['email'] ?? '') as String,
      taxNo: (j['taxNo'] ?? '') as String,
      invoicePrefix: (j['invoicePrefix'] ?? 'INV-') as String,
      quotePrefix: (j['quotePrefix'] ?? 'QT-') as String,
      invoiceTerms: (j['invoiceTerms'] ?? 'Payment due within 14 days.') as String,
      bankDetails: (j['bankDetails'] ?? '') as String,
      taxPct: ((j['taxPct'] ?? 0) as num).toDouble(),
      nextInvoiceNo: (j['nextInvoiceNo'] ?? 1) as int,
      nextQuoteNo: (j['nextQuoteNo'] ?? 1) as int,
      dueDays: (j['dueDays'] ?? 14) as int,
      // Shops made by the first version always had PINs.
      pinLock: (j['pinLock'] ?? true) as bool,
      lastBackupAt: (j['lastBackupAt'] ?? '') as String,
      docPrefixes: ((j['docPrefixes'] ?? {}) as Map).map((k, v) => MapEntry(k as String, v as String)),
      docNext: ((j['docNext'] ?? {}) as Map).map((k, v) => MapEntry(k as String, v as int)),
      enabledDocs: (j['enabledDocs'] as List?)?.cast<String>(),
      style: j['style'] == null ? null : InvoiceStyle.fromJson(j['style'] as Map<String, dynamic>),
      docNotes: ((j['docNotes'] ?? {}) as Map).map((k, v) => MapEntry(k as String, v as String)),
    )
      ..hideGuide = (j['hideGuide'] ?? false) as bool
      ..lastPortal = Portal.values.asNameMap()[j['lastPortal']] ?? Portal.supplier
      ..lowStockDefault = ((j['lowStockDefault'] ?? 10) as num).toDouble()
      ..planDays = (j['planDays'] ?? 7) as int
      ..orderDays = (j['orderDays'] ?? 30) as int;
  }
}


/// One production run: raw materials go out of stock and finished goods come in.
class ProductionRun {
  final Map<String, Object?> m;
  ProductionRun(this.m);
  String get id => m['id'] as String;
  String get number => m['number'] as String;
  String get productId => m['product_id'] as String;
  String get productName => (m['product_name'] as String?) ?? '';
  double get qty => (m['qty'] as num).toDouble();
  int get materialCostCents => m['material_cost_cents'] as int;
  int get extraCostCents => m['extra_cost_cents'] as int;
  int get unitCostCents => m['unit_cost_cents'] as int;
  String get note => m['note'] as String;
  String get createdAt => m['created_at'] as String;
}
