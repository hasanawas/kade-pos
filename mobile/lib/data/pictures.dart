import 'industry_list.dart';
import 'picture_words.dart';

String pictureAsset(String id) => 'assets/pictures/$id.webp';

String _single(String w) => w.length > 4 && w.endsWith('ies') ? '${w.substring(0, w.length - 3)}y' : (w.length > 3 && w.endsWith('s') && !w.endsWith('ss') ? w.substring(0, w.length - 1) : w);

List<String> _words(String s) => [for (final w in s.toLowerCase().replaceAll(RegExp(r"[^a-z0-9'&-]"), ' ').split(' ')) if (w.isNotEmpty) _single(w)];

final Map<String, String> _byWords = () {
  final out = <String, String>{};
  for (final (_, pictures) in pictureWords) {
    for (final p in pictures.entries) {
      for (final w in p.value.split(', ')) {
        out.putIfAbsent(_words(w).join(' '), () => p.key);
      }
    }
  }
  return out;
}();

/// The ready lists' Sinhala names, so an item typed in Sinhala finds its picture too.
final Map<String, String> _sinhala = {
  for (final i in industries)
    for (final (_, items) in i.readyList(materials: true))
      for (final x in items)
        if (x.local.isNotEmpty) x.local: x.name,
};

final _found = <String, String?>{};

/// The picture that suits an item's name, or null when none does. The longest run of words that has a picture
/// wins, and the last one of those: "Fish bun" is a bun, "Dog food" is for a dog. Words in brackets, such as a
/// size, count only when they belong to the longest run.
String? pictureFor(String name) => _found.putIfAbsent(name, () {
      final ascii = _words(name).isNotEmpty;
      final n = ascii ? name : (_sinhala[name.trim()] ?? '');
      final all = _words(n), main = _words(n.split('(').first);
      for (final ws in [all, main]) {
        for (var len = ws.length; len > 0; len--) {
          // One word on its own is looked for outside the brackets first.
          if (len == 1 && identical(ws, all) && all.length != main.length) continue;
          for (var i = ws.length - len; i >= 0; i--) {
            final id = _byWords[ws.sublist(i, i + len).join(' ')];
            if (id != null) return id;
          }
        }
      }
      return null;
    });
