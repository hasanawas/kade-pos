import 'package:intl/intl.dart';

import 'industry_list.dart';
import 'models.dart';

/// Something worth writing down about a product (size, best before) or a bill (vehicle number).
class Detail {
  final String label, hint;

  /// A date, chosen from a calendar and kept as yyyy-MM-dd.
  final bool date;

  /// Shown after the item's name, on bills too: "Shirt (M, Blue)".
  final bool onName;

  /// Several can be typed for a new item, such as "S, M, L", which adds one item for each.
  final bool many;
  const Detail(this.label, {this.hint = '', this.date = false, this.onName = false, this.many = false});
}

/// One line in an industry's ready list. The photo is the owner's own, in base64, or '' for the usual picture.
typedef ReadyItem = ({String name, String local, String unit, bool counted, bool material, String photo});

extension ReadyItemChange on ReadyItem {
  ReadyItem change({required String photo}) => (name: name, local: local, unit: unit, counted: counted, material: material, photo: photo);
}

/// One line of business the owner can pick when setting up. It decides the kind of business ([type]) the app
/// sets itself up for, and everything that is special to it: units, product and bill details, and a ready list.
class Industry {
  final String id, group, label, hint;
  final BusinessType type;
  final Set<BusinessRole> roles;

  /// What it calls the things it sells, or '' for the usual word of its type.
  final String word;

  /// How it sells: each (a piece), kg, L, pack and so on. The first is the usual one.
  final List<String> units;
  final List<Detail> details, bill;

  /// Parts of the app switched on or off for it, by their names in [Features].
  final Set<String> on, off;

  /// Warns this many days before "Best before". Only for things that go bad.
  final int freshDays;

  /// Warn when this many are left, to begin with.
  final double low;

  /// How far ahead to look when working out what will run out.
  final int planDays;

  /// Each thing it sells is one of a kind and costs a lot, such as a car: new ones start with a count of 1,
  /// and shops don't pay for them bill to bill.
  final bool single;

  /// Common products: "# Group", then "Name|Sinhala name|unit". "-" in front: made when ordered, so not counted.
  /// "~" in front: something it buys to make its products.
  final String items;

  const Industry(this.id, this.type, this.group, this.label, this.hint, this.roles,
      {this.word = '', this.units = const ['each'], this.details = const [], this.bill = const [], this.on = const {}, this.off = const {}, this.freshDays = 0, this.low = 10, this.planDays = 7, this.single = false, this.items = ''});

  /// The ready list in its groups. Materials come last, only when [materials] is wanted.
  List<(String, List<ReadyItem>)> readyList({bool materials = false}) {
    final out = <(String, List<ReadyItem>)>[];
    final buy = <ReadyItem>[];
    for (final raw in items.split('\n')) {
      final line = raw.trim();
      if (line.isEmpty) continue;
      if (line.startsWith('# ')) {
        out.add((line.substring(2), []));
        continue;
      }
      final material = line.startsWith('~'), ordered = line.startsWith('-');
      final p = (material || ordered ? line.substring(1) : line).split('|');
      final item = (name: p[0], local: p.length > 1 ? p[1] : '', unit: p.length > 2 ? p[2] : 'each', counted: !ordered, material: material, photo: '');
      material ? buy.add(item) : out.last.$2.add(item);
    }
    return [...out, if (materials && buy.isNotEmpty) (materialsGroup, buy)];
  }
}

const materialsGroup = 'What you buy to make them';

Industry industryById(String id) => industries.firstWhere((i) => i.id == id);

/// What to choose from for each kind of owner.
List<Industry> industriesFor(BusinessRole role) => [for (final i in industries) if (i.roles.contains(role == BusinessRole.home ? BusinessRole.shop : role)) i];

/// On an invoice's details: how it will be paid, when that is not by a date.
const howToPay = 'How to pay';

extension ShopIndustry on ShopConfig {
  /// The costs to fill in each month: the owner's own list, or the usual ones for this industry.
  List<String> get costNames => monthlyCosts ?? usualCosts(line);

  /// The ready list as the owner changed it, or the industry's own. Materials are always in it, last.
  List<(String, List<ReadyItem>)> get ownReadyList => readyList == null
      ? line.readyList(materials: true)
      : [
          for (final g in readyList!)
            (
              g['group'] as String,
              [
                for (final i in (g['items'] as List).cast<Map<String, dynamic>>())
                  (name: i['name'] as String, local: (i['local'] ?? '') as String, unit: (i['unit'] ?? 'each') as String, counted: (i['counted'] ?? true) as bool, material: (i['material'] ?? false) as bool, photo: (i['photo'] ?? '') as String),
              ],
            ),
        ];
  set ownReadyList(List<(String, List<ReadyItem>)> l) => readyList = [
        for (final (g, items) in l)
          {
            'group': g,
            'items': [for (final i in items) <String, dynamic>{'name': i.name, 'local': i.local, 'unit': i.unit, 'counted': i.counted, 'material': i.material, if (i.photo.isNotEmpty) 'photo': i.photo}],
          },
      ];

  /// The industry picked. Businesses from before there was a choice get the one nearest to their type.
  Industry get line =>
      industries.where((i) => i.id == industry && i.type == type).firstOrNull ??
      industryById(switch (type) {
        BusinessType.grocery => 'food',
        BusinessType.restaurant => 'hotel',
        BusinessType.retail => 'other',
        BusinessType.services => 'salon',
        BusinessType.manufacturer => 'makeOther',
        BusinessType.home => 'home',
      });

  /// Sets the app up for [i]: the switches, units and warnings that suit it. Keeps barcode scanning as it is.
  void useIndustry(Industry i, BusinessRole role) {
    final scan = features.barcode;
    type = i.type;
    if (industry != i.id) readyList = null;
    industry = i.id;
    final f = Features.preset(i.type)..applyRole(i.type == BusinessType.home ? BusinessRole.home : role);
    features = Features.fromJson({...f.toJson(), 'barcode': scan, for (final k in i.on) k: true, for (final k in i.off) k: false}, i.type);
    lowStockDefault = i.low;
    planDays = i.planDays;
    billToBill = features.supplierSide && i.type == BusinessType.manufacturer && !i.single;
    if (i.type == BusinessType.restaurant && tableCount == 0) tableCount = 10;
  }
}

// ---------------- Product and bill details ----------------

final Map<String, Detail> _byLabel = {for (final i in industries) for (final d in [...i.details, ...i.bill]) d.label: d};

/// "M, Blue": the details that belong to an item's name.
String _nameDetails(Map<String, String> details) => [for (final e in details.entries) if ((_byLabel[e.key]?.onName ?? false) && e.value.isNotEmpty) e.value].join(', ');

String nameWithDetails(String name, Map<String, String> details) {
  final d = _nameDetails(details);
  return d.isEmpty ? name : '$name ($d)';
}

/// The name as it was typed, without the size and colour after it.
String nameWithoutDetails(String name, Map<String, String> details) {
  final d = ' (${_nameDetails(details)})';
  return d.length > 3 && name.endsWith(d) ? name.substring(0, name.length - d.length) : name;
}

/// A detail as people read it: dates as "5 Jan 2027".
String detailText(String label, String value) => (_byLabel[label]?.date ?? false) ? (DateTime.tryParse(value) == null ? value : DateFormat('d MMM yyyy').format(DateTime.parse(value))) : value;

/// What the bill asks for that is already written down on the item, such as a car's chassis number.
Map<String, String> billDetailsFrom(Industry line, Map<String, String> product) => {for (final d in line.bill) if (product[d.label] != null) d.label: product[d.label]!};

const bestBefore = Detail('Best before', date: true);

extension ProductDetails on Product {
  DateTime? get bestBeforeDate => DateTime.tryParse(details[bestBefore.label] ?? '');

  /// Whole days until the best before date; below 0 once it has passed. Null when there is no date.
  int? get daysFresh {
    final d = bestBeforeDate, n = DateTime.now();
    return d == null ? null : DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(n.year, n.month, n.day)).inDays;
  }
}

// ---------------- Units ----------------

/// Sold by measure, so the amount is asked for each time and can be 1.25.
const measuredUnits = {'kg', 'g', 'L', 'ml', 'm', 'sq ft', 'km'};

/// Every unit any industry sells by, the common ones first, for "Other".
final Set<String> everyUnit = {'each', 'kg', 'g', 'L', 'pack', 'box', for (final i in industries) ...i.units};

/// The unit in words for a button.
String unitName(String u) => switch (u) { 'each' => 'Piece', 'L' => 'Litre', 'm' => 'Metre', 'kg' || 'sq ft' || 'km' => u, _ => u[0].toUpperCase() + u.substring(1) };

// ---------------- Costs that come every month ----------------

List<String> usualCosts(Industry i) => {
      if (i.type != BusinessType.home) 'Rent',
      'Electricity',
      'Water',
      if (i.type != BusinessType.home) 'Salaries',
      ...?industryCosts[i.id],
      'Phone and internet',
      if (i.type == BusinessType.manufacturer) ...['Fuel', 'Vehicle repairs'],
      if (i.type != BusinessType.home) 'Loan or lease',
      'Taxes and fees',
    }.toList();

/// "2 boxes", but "2 dozen" and "2 kg".
String unitWord(double q, String u) => u == 'person' && q != 1 ? 'people' : q == 1 || measuredUnits.contains(u) || u == 'dozen' ? u : (u.endsWith('x') || u.endsWith('ch') || u.endsWith('ss') ? '${u}es' : '${u}s');
