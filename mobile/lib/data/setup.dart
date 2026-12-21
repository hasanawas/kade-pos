import 'dart:math';

import 'models.dart';
import 'repo.dart';

/// First-run setup: creates the shop, its owner, and (optionally) sample products and sales.
Future<void> setupShop(Repo repo, {required BusinessType type, required String shopName, String address = '', String phone = '', String email = '', String taxNo = '', String currency = 'Rs', required String ownerName, String? ownerPin, bool demo = false}) async {
  await repo.wipe();
  await repo.saveConfig(ShopConfig(
    type: type,
    features: Features.preset(type),
    shopName: shopName,
    address: address,
    phone: phone,
    email: email,
    taxNo: taxNo,
    currency: currency,
    ownerName: ownerName,
    pinLock: ownerPin != null && ownerPin.isNotEmpty,
    tableCount: type == BusinessType.restaurant ? 10 : 0,
    servicePct: 0,
    receiptFooter: type == BusinessType.restaurant ? 'Thank you! Come again.' : 'Thank you, come again!',
  ));
  await repo.saveStaff(name: ownerName, role: Role.owner, pin: ownerPin, active: true, maxDiscountPct: 100);
  if (demo) await _loadDemo(repo, type);
}

typedef _Item = (String name, String local, String cat, String unit, bool weight, int cost, int price, double stock);

const _grocery = <_Item>[
  ('Samba rice', 'සම්බා සහල්', 'Rice & grains', 'kg', true, 230, 260, 120),
  ('Nadu rice', 'නාඩු සහල්', 'Rice & grains', 'kg', true, 205, 230, 150),
  ('Red raw rice', 'රතු කැකුළු', 'Rice & grains', 'kg', true, 200, 225, 80),
  ('Wheat flour', 'තිරිඟු පිටි', 'Rice & grains', 'kg', true, 175, 200, 70),
  ('White sugar', 'සුදු සීනි', 'Rice & grains', 'kg', true, 245, 270, 90),
  ('Red dhal', 'රතු පරිප්පු', 'Dhal & pulses', 'kg', true, 290, 330, 60),
  ('Green gram', 'මුං ඇට', 'Dhal & pulses', 'kg', true, 720, 820, 20),
  ('Chilli powder 100g', 'මිරිස් කුඩු', 'Spices', 'each', false, 135, 160, 50),
  ('Curry powder 100g', 'තුනපහ කුඩු', 'Spices', 'each', false, 150, 180, 50),
  ('Turmeric 50g', 'කහ කුඩු', 'Spices', 'each', false, 110, 130, 40),
  ('Salt 400g', 'ලුණු', 'Spices', 'each', false, 60, 75, 80),
  ('Milk powder 400g', 'කිරි පිටි', 'Dairy & eggs', 'each', false, 1080, 1200, 40),
  ('Fresh milk 1L', 'දියර කිරි', 'Dairy & eggs', 'each', false, 480, 540, 24),
  ('Yoghurt 80g', 'යෝගට්', 'Dairy & eggs', 'each', false, 70, 85, 60),
  ('Eggs', 'බිත්තර', 'Dairy & eggs', 'each', false, 38, 45, 300),
  ('Tea leaves 200g', 'තේ කොළ', 'Tea & drinks', 'each', false, 390, 450, 40),
  ('Cola 1L', 'කෝලා', 'Tea & drinks', 'each', false, 280, 330, 36),
  ('Water 1.5L', 'බෝතල් වතුර', 'Tea & drinks', 'each', false, 110, 140, 60),
  ('Cream crackers 190g', 'ක්‍රීම් ක්‍රැකර්', 'Biscuits & snacks', 'each', false, 210, 240, 60),
  ('Marie biscuits 80g', 'මාරි බිස්කට්', 'Biscuits & snacks', 'each', false, 85, 100, 80),
  ('Potato chips 50g', 'චිප්ස්', 'Biscuits & snacks', 'each', false, 130, 150, 50),
  ('Coconut oil 1L', 'පොල් තෙල්', 'Oils & sauces', 'each', false, 780, 880, 30),
  ('Coconut', 'පොල් ගෙඩිය', 'Vegetables', 'each', false, 110, 140, 80),
  ('Big onions', 'ලොකු ළූණු', 'Vegetables', 'kg', true, 250, 300, 40),
  ('Potatoes', 'අර්තාපල්', 'Vegetables', 'kg', true, 280, 330, 40),
  ('Tomatoes', 'තක්කාලි', 'Vegetables', 'kg', true, 260, 320, 15),
  ('Green chillies', 'අමු මිරිස්', 'Vegetables', 'kg', true, 600, 720, 5),
  ('Bread loaf', 'පාන්', 'Bakery', 'each', false, 130, 150, 25),
  ('Laundry soap', 'රෙදි සබන්', 'Household', 'each', false, 85, 100, 60),
  ('Washing powder 1kg', 'රෙදි සෝදන කුඩු', 'Household', 'each', false, 580, 650, 20),
  ('Toilet soap', 'නාන සබන්', 'Personal care', 'each', false, 135, 160, 50),
  ('Toothpaste 120g', 'දත් බෙහෙත්', 'Personal care', 'each', false, 260, 300, 30),
];

const _restaurant = <_Item>[
  ('Rice & curry (chicken)', 'කුකුල් මස් බත්', 'Rice & curry', 'each', false, 280, 550, 0),
  ('Rice & curry (fish)', 'මාළු බත්', 'Rice & curry', 'each', false, 250, 500, 0),
  ('Rice & curry (veg)', 'එළවළු බත්', 'Rice & curry', 'each', false, 150, 350, 0),
  ('Egg fried rice', 'බිත්තර ෆ්‍රයිඩ් රයිස්', 'Rice & curry', 'each', false, 300, 750, 0),
  ('Chicken kottu', 'චිකන් කොත්තු', 'Kottu', 'each', false, 350, 900, 0),
  ('Cheese kottu', 'චීස් කොත්තු', 'Kottu', 'each', false, 450, 1200, 0),
  ('Egg kottu', 'බිත්තර කොත්තු', 'Kottu', 'each', false, 250, 700, 0),
  ('String hoppers (10)', 'ඉඳිආප්ප', 'Hoppers & roti', 'each', false, 80, 200, 0),
  ('Egg hopper', 'බිත්තර ආප්ප', 'Hoppers & roti', 'each', false, 45, 120, 0),
  ('Plain hopper', 'ආප්ප', 'Hoppers & roti', 'each', false, 15, 50, 0),
  ('Pol roti', 'පොල් රොටි', 'Hoppers & roti', 'each', false, 25, 80, 0),
  ('Parata', 'පරාටා', 'Hoppers & roti', 'each', false, 30, 90, 0),
  ('Chicken curry', 'කුකුල් මස් කරි', 'Curries', 'each', false, 200, 450, 0),
  ('Dhal curry', 'පරිප්පු', 'Curries', 'each', false, 40, 150, 0),
  ('Fish ambul thiyal', 'ඇඹුල් තියල්', 'Curries', 'each', false, 250, 550, 0),
  ('Fish bun', 'මාළු පාන්', 'Short eats', 'each', false, 40, 100, 0),
  ('Vegetable roti', 'එළවළු රොටි', 'Short eats', 'each', false, 35, 90, 0),
  ('Chicken roll', 'චිකන් රෝල්', 'Short eats', 'each', false, 50, 130, 0),
  ('Ulundu vadai', 'උළුඳු වඩේ', 'Short eats', 'each', false, 25, 70, 0),
  ('Plain tea', 'තේ', 'Drinks', 'each', false, 15, 60, 0),
  ('Milk tea', 'කිරි තේ', 'Drinks', 'each', false, 35, 120, 0),
  ('Coffee', 'කෝපි', 'Drinks', 'each', false, 40, 150, 0),
  ('Lime juice', 'දෙහි යුෂ', 'Drinks', 'each', false, 50, 200, 0),
  ('Faluda', 'ෆලූඩා', 'Drinks', 'each', false, 120, 350, 0),
  ('Watalappan', 'වටලප්පන්', 'Desserts', 'each', false, 80, 250, 0),
  ('Curd & treacle', 'මී කිරි පැණි', 'Desserts', 'each', false, 150, 400, 0),
];

const _retail = <_Item>[
  ('Paracetamol 500mg (strip)', '', 'Pharmacy', 'each', false, 25, 40, 200),
  ('Vitamin C (strip)', '', 'Pharmacy', 'each', false, 90, 130, 80),
  ('Plaster pack', '', 'Pharmacy', 'each', false, 120, 180, 40),
  ('Exercise book 120p', '', 'Stationery', 'each', false, 140, 180, 100),
  ('Blue pen', '', 'Stationery', 'each', false, 25, 40, 200),
  ('A4 paper ream', '', 'Stationery', 'each', false, 1650, 1950, 20),
  ('Phone charger cable', '', 'Phone accessories', 'each', false, 350, 650, 30),
  ('Earphones', '', 'Phone accessories', 'each', false, 450, 850, 25),
  ('Reload card Rs 100', '', 'Phone accessories', 'each', false, 96, 100, 200),
  ('AA batteries (2)', '', 'Hardware', 'each', false, 160, 220, 60),
  ('LED bulb 9W', '', 'Hardware', 'each', false, 320, 450, 40),
  ('Extension cord', '', 'Hardware', 'each', false, 1100, 1500, 10),
];

const _services = <_Item>[
  ('Haircut (men)', 'කොණ්ඩය කැපීම', 'Hair', 'each', false, 0, 800, 0),
  ('Haircut (ladies)', '', 'Hair', 'each', false, 0, 1500, 0),
  ('Hair colour', '', 'Hair', 'each', false, 900, 4500, 0),
  ('Beard trim', '', 'Hair', 'each', false, 0, 500, 0),
  ('Facial', '', 'Beauty', 'each', false, 600, 3500, 0),
  ('Manicure', '', 'Beauty', 'each', false, 200, 2000, 0),
  ('Threading', '', 'Beauty', 'each', false, 0, 400, 0),
  ('Bridal dressing', '', 'Packages', 'each', false, 8000, 45000, 0),
  ('Phone screen replacement', '', 'Repairs', 'each', false, 4500, 8500, 0),
  ('Battery replacement', '', 'Repairs', 'each', false, 2200, 4000, 0),
  ('Software service', '', 'Repairs', 'each', false, 0, 1500, 0),
  ('Labour per hour', '', 'Repairs', 'each', false, 0, 1200, 0),
];

Future<void> _loadDemo(Repo repo, BusinessType type) async {
  final items = switch (type) {
    BusinessType.grocery => _grocery,
    BusinessType.restaurant => _restaurant,
    BusinessType.retail => _retail,
    BusinessType.services => _services,
  };
  final cats = <String, String>{};
  final products = <Product>[];
  var i = 1;
  for (final it in items) {
    cats[it.$3] ??= (await repo.saveCategory(name: it.$3, color: cats.length)).id;
    final p = Product(
      id: newId(),
      name: it.$1,
      nameLocal: it.$2,
      barcode: type.sellsServices ? '' : (it.$5 ? '2${(100 + i).toString().padLeft(4, '0')}' : _ean(i)),
      categoryId: cats[it.$3],
      unit: it.$4,
      soldByWeight: it.$5,
      costCents: it.$6 * 100,
      priceCents: it.$7 * 100,
      trackStock: !type.sellsServices,
      reorderLevel: type.sellsServices ? 0 : 10,
      createdAt: nowIso(),
    );
    products.add(await repo.saveProduct(p, openingStock: it.$8 * 5));
    i++;
  }
  if (type != BusinessType.restaurant) {
    for (final c in [('Mrs. Perera', '0771234567', 20000), ('Mr. Fernando', '0712345678', 10000), ('Fathima', '0764567890', 15000)]) {
      await repo.saveCustomer(name: c.$1, phone: c.$2, creditLimitCents: c.$3 * 100);
    }
  }
  await repo.saveStaff(name: 'Kamal (cashier)', role: Role.cashier, pin: '0000', active: true, maxDiscountPct: 5);
  await repo.saveStaff(name: 'Shanthi (manager)', role: Role.manager, pin: '1111', active: true, maxDiscountPct: 20);

  // Two weeks of sales so the reports have something to show.
  final staff = await repo.staff();
  final customers = await repo.customers();
  final rnd = Random(7);
  for (var day = 14; day >= 1; day--) {
    final bills = 8 + rnd.nextInt(10);
    for (var b = 0; b < bills; b++) {
      final now = DateTime.now();
      final at = DateTime(now.year, now.month, now.day - day, 7 + rnd.nextInt(13), rnd.nextInt(60));
      final cart = Cart(tableName: type == BusinessType.restaurant && rnd.nextBool() ? 'Table ${1 + rnd.nextInt(10)}' : '');
      for (var k = 0, n = 1 + rnd.nextInt(4); k < n; k++) {
        final p = products[rnd.nextInt(products.length)];
        final qty = p.soldByWeight ? ((0.25 + rnd.nextDouble() * 2.5) * 4).round() / 4 : (1 + rnd.nextInt(3)).toDouble();
        cart.lines.add(CartLine(key: newId(), productId: p.id, name: p.name, nameLocal: p.nameLocal, unit: p.unit, soldByWeight: p.soldByWeight, qty: qty, unitPriceCents: p.priceCents, costCents: p.costCents));
      }
      final total = cart.totalCents(0);
      final r = rnd.nextDouble();
      List<PaymentInput> pays;
      if (r < 0.1 && customers.isNotEmpty) {
        cart.customerId = customers[rnd.nextInt(customers.length)].id;
        pays = [PaymentInput('credit', total)];
      } else if (r < 0.25) {
        pays = [PaymentInput('card', total, reference: '${100000 + rnd.nextInt(899999)}')];
      } else {
        pays = [PaymentInput('cash', ((total / 50000).ceil()) * 50000)];
      }
      await repo.completeSale(cart, pays, staffId: staff[rnd.nextInt(staff.length)].id, at: at.toUtc().toIso8601String());
    }
  }

  // A few expenses, and an invoice and a quotation for the invoices screen.
  final owner = staff.firstWhere((s) => s.role == Role.owner);
  final now = DateTime.now();
  for (final e in [('Electricity', 'CEB bill', 4450), ('Rent', 'Store room rent', 12000), ('Transport', 'Three-wheeler to market', 1200), ('Packaging', 'Shopping bags', 2300)]) {
    await repo.addExpense(category: e.$1, description: e.$2, amountCents: e.$3 * 100, method: 'cash', staffId: owner.id,
        at: DateTime(now.year, now.month, now.day - 1 - rnd.nextInt(10), 10).toUtc().toIso8601String());
  }
  List<InvoiceLine> lines(int n) => [
        for (final p in products.take(n))
          InvoiceLine(productId: p.id, description: p.name, qty: (2 + rnd.nextInt(8)).toDouble(), unit: p.unit, unitPriceCents: p.priceCents, costCents: p.costCents),
      ];
  final buyer = type == BusinessType.restaurant ? 'ABC Company (Pvt) Ltd' : 'Green Leaf Hotel';
  final inv = await repo.saveInvoice(kind: InvoiceKind.invoice, customerName: buyer, customerPhone: '0112 345 678', customerAddress: 'No. 12, Main Street, Kandy',
      issueDate: DateTime(now.year, now.month, now.day - 3), dueDate: DateTime(now.year, now.month, now.day + 11), lines: lines(4), staffId: owner.id);
  await repo.addInvoicePayment(inv.id, method: 'bank', amountCents: (inv.totalCents / 2).round(), note: 'Advance', staffId: owner.id);
  await repo.saveInvoice(kind: InvoiceKind.quotation, customerName: 'Sunrise Events', customerPhone: '0777 111 222',
      issueDate: DateTime(now.year, now.month, now.day), dueDate: DateTime(now.year, now.month, now.day + 14), lines: lines(3), staffId: owner.id);
}

String _ean(int n) {
  final base = '479${(1000000 + n).toString().padLeft(9, '0')}'.substring(0, 12);
  var sum = 0;
  for (var i = 0; i < 12; i++) {
    sum += int.parse(base[i]) * (i.isOdd ? 3 : 1);
  }
  return '$base${(10 - sum % 10) % 10}';
}
