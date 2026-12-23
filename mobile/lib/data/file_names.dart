/// The name of a file that leaves the app, with the business first, as companies do:
/// `Lanka_Mini_Mart_Invoice_INV-0001_2026-12-23`. Sinhala and Tamil names are kept.
String businessFileName(String business, String what, {String number = '', DateTime? date}) {
  // Only what phones, computers and email all accept in a file name.
  String clean(String s) => s
      .replaceAll(RegExp(r'[\\/:*?"<>|#%&{}$!@+`=.,;()\[\]\x00-\x1F' "'" r']'), ' ')
      .trim()
      .replaceAll(RegExp(r'[\s_]+'), '_');
  var shop = clean(business);
  if (shop.runes.length > 40) shop = String.fromCharCodes(shop.runes.take(40)).replaceAll(RegExp(r'_+$'), '');
  final day = date == null ? '' : '${date.year}-${'${date.month}'.padLeft(2, '0')}-${'${date.day}'.padLeft(2, '0')}';
  return [shop, clean(what), clean(number), day].where((p) => p.isNotEmpty).join('_');
}
