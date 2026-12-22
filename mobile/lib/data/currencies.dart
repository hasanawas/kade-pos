/// A country whose money the app can show. Only currencies with two decimals are listed,
/// because amounts are kept in cents.
/// [dial] and [digits] (a mobile number without its 0; 0 when it varies) turn local numbers into WhatsApp ones.
typedef Country = ({String id, String name, String symbol, String code, String dial, int digits});

/// Sri Lanka first, then by name. The flags are in assets/flags.
const countries = <Country>[
  (id: 'lk', name: 'Sri Lanka', symbol: 'Rs', code: 'LKR', dial: '94', digits: 9),
  (id: 'au', name: 'Australia', symbol: r'A$', code: 'AUD', dial: '61', digits: 9),
  (id: 'bd', name: 'Bangladesh', symbol: 'Tk', code: 'BDT', dial: '880', digits: 10),
  (id: 'ca', name: 'Canada', symbol: r'C$', code: 'CAD', dial: '1', digits: 10),
  (id: 'cn', name: 'China', symbol: 'CN¥', code: 'CNY', dial: '86', digits: 11),
  (id: 'eu', name: 'Euro countries', symbol: '€', code: 'EUR', dial: '', digits: 0),
  (id: 'hk', name: 'Hong Kong', symbol: r'HK$', code: 'HKD', dial: '852', digits: 8),
  (id: 'in', name: 'India', symbol: '₹', code: 'INR', dial: '91', digits: 10),
  (id: 'ke', name: 'Kenya', symbol: 'KSh', code: 'KES', dial: '254', digits: 9),
  (id: 'my', name: 'Malaysia', symbol: 'RM', code: 'MYR', dial: '60', digits: 0),
  (id: 'mv', name: 'Maldives', symbol: 'Rf', code: 'MVR', dial: '960', digits: 7),
  (id: 'mu', name: 'Mauritius', symbol: 'Rs', code: 'MUR', dial: '230', digits: 8),
  (id: 'np', name: 'Nepal', symbol: 'Rs', code: 'NPR', dial: '977', digits: 10),
  (id: 'nz', name: 'New Zealand', symbol: r'NZ$', code: 'NZD', dial: '64', digits: 0),
  (id: 'ng', name: 'Nigeria', symbol: '₦', code: 'NGN', dial: '234', digits: 10),
  (id: 'pk', name: 'Pakistan', symbol: 'Rs', code: 'PKR', dial: '92', digits: 10),
  (id: 'ph', name: 'Philippines', symbol: '₱', code: 'PHP', dial: '63', digits: 10),
  (id: 'qa', name: 'Qatar', symbol: 'QAR', code: 'QAR', dial: '974', digits: 8),
  (id: 'sa', name: 'Saudi Arabia', symbol: 'SAR', code: 'SAR', dial: '966', digits: 9),
  (id: 'sg', name: 'Singapore', symbol: r'S$', code: 'SGD', dial: '65', digits: 8),
  (id: 'za', name: 'South Africa', symbol: 'R', code: 'ZAR', dial: '27', digits: 9),
  (id: 'ch', name: 'Switzerland', symbol: 'CHF', code: 'CHF', dial: '41', digits: 9),
  (id: 'th', name: 'Thailand', symbol: 'THB', code: 'THB', dial: '66', digits: 9),
  (id: 'ae', name: 'United Arab Emirates', symbol: 'AED', code: 'AED', dial: '971', digits: 9),
  (id: 'gb', name: 'United Kingdom', symbol: '£', code: 'GBP', dial: '44', digits: 10),
  (id: 'us', name: 'United States', symbol: r'$', code: 'USD', dial: '1', digits: 10),
];

/// The country with this [id], or null for "Other", where the owner types the symbol.
Country? countryById(String id) => countries.where((c) => c.id == id).firstOrNull;

/// The phone number as WhatsApp wants it: 077 123 4567 in Sri Lanka becomes 94771234567.
/// Numbers that already have a country code stay as they are.
String waNumber(String phone, String countryId) {
  var d = phone.replaceAll(RegExp(r'[^0-9]'), '');
  if (phone.trim().startsWith('+')) return d;
  if (d.startsWith('00')) return d.substring(2);
  final c = countryById(countryId);
  if (c == null || c.dial.isEmpty) return d;
  if (d.startsWith('0')) return '${c.dial}${d.substring(1)}';
  return d.length == c.digits ? '${c.dial}$d' : d;
}
