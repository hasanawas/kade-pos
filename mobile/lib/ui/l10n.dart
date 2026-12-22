import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import 'words.dart';

/// The languages the app can show. Bills, PDFs and messages to customers stay in English.
enum AppLang {
  en('English'),
  si('සිංහල'),
  ta('தமிழ்');

  /// The language's own name, so people find it whatever is showing now.
  final String label;
  const AppLang(this.label);
}

AppLang _lang = AppLang.en;
AppLang get appLang => _lang;
set appLang(AppLang l) {
  _lang = l;
  _cache.clear();
  if (l != AppLang.en) initializeDateFormatting(l.name);
}

/// A date for the screen, in the app's language.
DateFormat uiDate(String pattern) => DateFormat(pattern, _lang == AppLang.en ? null : _lang.name);

class _Pattern {
  final String key;
  final RegExp match;
  _Pattern(this.key) : match = RegExp('^${RegExp.escape(key).replaceAll(RegExp(r'\\\{\d\\\}'), '(.+?)')}\$', dotAll: true);
}

final Map<String, List<String>> _words = {
  for (final line in appWords.split('\n'))
    if (line.contains('|')) line.split('|').first: line.split('|').sublist(1),
};

/// Sentences with a number or name in them, most exact first.
final List<_Pattern> _patterns = [
  for (final k in _words.keys.where((k) => k.contains('{0}')).toList()..sort((a, b) => b.length - a.length)) _Pattern(k),
];

final _cache = <String, String>{};
final _letters = RegExp('[A-Za-z]{2}');

/// The app's own words in the chosen language. Anything not in the list, such as a customer's name, is returned as it is.
String tr(String s) {
  if (_lang == AppLang.en || !_letters.hasMatch(s)) return s;
  if (_cache.length > 2000) _cache.clear();
  return _cache[s] ??= _translate(s);
}

String? _exact(String s) {
  if (s.isEmpty) return null;
  return (_words[s] ?? _words[s[0].toUpperCase() + s.substring(1)])?[_lang.index - 1];
}

String _translate(String s) {
  final t = s.trim();
  if (t.isEmpty) return s;
  if (t.length != s.length) {
    final i = s.indexOf(t);
    return s.substring(0, i) + tr(t) + s.substring(i + t.length);
  }
  final e = _exact(s);
  if (e != null) return e;
  for (final cut in const ['\n', ' · ']) {
    if (s.contains(cut)) return s.split(cut).map(tr).join(cut);
  }
  for (final p in _patterns) {
    final m = p.match.firstMatch(s);
    if (m == null) continue;
    // "New milk" is somebody's item, "New order" is ours.
    if (p.key == 'New {0}' && _exact(m[1]!) == null) continue;
    var out = _words[p.key]![_lang.index - 1];
    for (var i = 1; i <= m.groupCount; i++) {
      out = out.replaceAll('{${i - 1}}', tr(m[i]!));
    }
    return out;
  }
  return s;
}
