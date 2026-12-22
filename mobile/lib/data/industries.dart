import 'models.dart';

/// One line of business the owner can pick when setting up. It decides which kind of business
/// ([type]) the app sets itself up for, and is offered to the [roles] it fits.
class Industry {
  final String id, label, hint;
  final BusinessType type;
  final Set<BusinessRole> roles;

  /// Whether the ready list of its [type] suits it: a bakery is no use with a list of vegetables.
  final bool readyList;

  /// Makes its own products. A distributor only passes them on.
  final bool makes;
  const Industry(this.id, this.type, this.label, this.hint, this.roles, {this.readyList = false, this.makes = true});
}

const _shop = {BusinessRole.shop};
const _supply = {BusinessRole.supplier, BusinessRole.both};

const industries = [
  Industry('hotel', BusinessType.restaurant, 'Hotel or restaurant', 'Rice and curry, kottu, tea', {BusinessRole.shop, BusinessRole.both}, readyList: true),
  Industry('salon', BusinessType.services, 'Salon', 'Hair, beauty, bridal', _shop, readyList: true),
  Industry('food', BusinessType.grocery, 'Food shop', 'Eggs, chicken, vegetables', {BusinessRole.shop, BusinessRole.both}, readyList: true),
  Industry('bakery', BusinessType.retail, 'Bakery', 'Bread, buns, cakes', _shop),
  Industry('clothes', BusinessType.retail, 'Clothes and shoes', 'Dresses, sarees, shoes', _shop),
  Industry('phones', BusinessType.retail, 'Phones and electronics', 'Phones, covers, chargers', _shop),
  Industry('gifts', BusinessType.retail, 'Flowers and gifts', 'Flowers, cards, toys', _shop),
  Industry('repairs', BusinessType.services, 'Repairs and services', 'Garage, tailor, laundry', _shop),
  Industry('home', BusinessType.home, 'Home business', 'Cakes, sewing, crafts', _shop),
  Industry('other', BusinessType.retail, 'Something else', 'Any other shop or work', _shop),
  Industry('makeBakery', BusinessType.manufacturer, 'Bakery products', 'Bread, buns, cakes', _supply),
  Industry('makeFood', BusinessType.manufacturer, 'Food and snacks', 'Short eats, sweets, spices', _supply),
  Industry('farm', BusinessType.manufacturer, 'Farm products', 'Eggs, chicken, milk', _supply),
  Industry('drinks', BusinessType.manufacturer, 'Drinks', 'Water, juice, yoghurt', _supply),
  Industry('makeClothes', BusinessType.manufacturer, 'Clothes', 'Garments, uniforms, bags', _supply),
  Industry('cleaning', BusinessType.manufacturer, 'Home and cleaning', 'Soap, brooms, candles', _supply),
  Industry('distributor', BusinessType.manufacturer, 'Distributor', 'Delivers other brands', _supply, makes: false),
  Industry('makeOther', BusinessType.manufacturer, 'Something else', 'Any other product', _supply),
];

/// What to choose from for each kind of owner.
List<Industry> industriesFor(BusinessRole role) => [for (final i in industries) if (i.roles.contains(role == BusinessRole.home ? BusinessRole.shop : role)) i];

extension ShopIndustry on ShopConfig {
  /// The industry picked. Businesses from before there was a choice get the one nearest to their type.
  Industry get line =>
      industries.where((i) => i.id == industry && i.type == type).firstOrNull ??
      switch (type) {
        BusinessType.retail => industries.firstWhere((i) => i.id == 'other'),
        BusinessType.manufacturer => industries.firstWhere((i) => i.id == 'makeOther'),
        _ => industries.firstWhere((i) => i.type == type),
      };
}
