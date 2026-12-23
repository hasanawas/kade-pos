import 'industry_list.dart';
import 'photo_words.dart';
import 'picture_words.dart';

String pictureAsset(String id) => 'assets/pictures/$id.webp';
String photoAsset(int id) => 'assets/photos/$id.webp';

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

final Map<String, List<int>> _photosByWords = () {
  final out = <String, List<int>>{};
  for (final (_, rows) in photoWords) {
    for (final (what, ids) in rows) {
      for (final w in what.split(', ')) {
        (out[_words(w).join(' ')] ??= []).addAll(ids);
      }
    }
  }
  return out;
}();

final _found = <String, String?>{};

/// The picture that suits an item's name, or null when none does.
String? pictureFor(String name) => _found.putIfAbsent(name, () => _best(name, _byWords));

/// The real photos that suit an item's name.
List<int> photosFor(String name) => _best(name, _photosByWords) ?? const [];

/// The longest run of words that is in [of] wins, and the last one of those: "Fish bun" is a bun, "Dog food" is
/// for a dog. Words in brackets, such as a size, count only when they belong to the longest run.
T? _best<T>(String name, Map<String, T> of) {
  final ascii = _words(name).isNotEmpty;
  final n = ascii ? name : (_sinhala[name.trim()] ?? '');
  final all = _words(n), main = _words(n.split('(').first);
  for (final ws in [all, main]) {
    for (var len = ws.length; len > 0; len--) {
      // One word on its own is looked for outside the brackets first.
      if (len == 1 && identical(ws, all) && all.length != main.length) continue;
      for (var i = ws.length - len; i >= 0; i--) {
        final hit = of[ws.sublist(i, i + len).join(' ')];
        if (hit != null) return hit;
      }
    }
  }
  return null;
}

/// Whether every word typed starts a word of [what], so "ice" finds ice cream but not rice.
bool wordsMatch(String typed, String what) {
  final have = _words(what);
  return _words(typed).every((t) => have.any((w) => w.startsWith(t)));
}
