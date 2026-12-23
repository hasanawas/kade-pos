/// Material widgets, with a [Text] that shows the app's words in the chosen language.
/// Screens import this instead of material_ui.
library;

import 'package:material_ui/material_ui.dart' as m;
import 'package:material_ui/material_ui.dart' hide Text;

import 'l10n.dart';

export 'package:material_ui/material_ui.dart' hide Text;
export 'package:intl/intl.dart' show DateFormat;
export 'l10n.dart';
export 'colors.dart';

class Text extends StatelessWidget {
  final String? data;
  final InlineSpan? span;
  final TextStyle? style;
  final TextAlign? textAlign;
  final bool? softWrap;
  final TextOverflow? overflow;
  final int? maxLines;
  const Text(String this.data, {super.key, this.style, this.textAlign, this.softWrap, this.overflow, this.maxLines}) : span = null;
  const Text.rich(InlineSpan this.span, {super.key, this.style, this.textAlign, this.softWrap, this.overflow, this.maxLines}) : data = null;

  static InlineSpan _span(InlineSpan s) => s is! TextSpan || appLang == AppLang.en
      ? s
      : TextSpan(text: s.text == null ? null : tr(s.text!), style: s.style, recognizer: s.recognizer, children: s.children?.map(_span).toList());

  @override
  Widget build(BuildContext context) => data != null
      ? m.Text(tr(data!), style: style, textAlign: textAlign, softWrap: softWrap, overflow: overflow, maxLines: maxLines)
      : m.Text.rich(_span(span!), style: style, textAlign: textAlign, softWrap: softWrap, overflow: overflow, maxLines: maxLines);
}
