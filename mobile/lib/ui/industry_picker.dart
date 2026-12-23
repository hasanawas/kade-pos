import '../data/industries.dart';
import '../data/models.dart';
import 'common.dart';
import 'setup_screen.dart' show industryIcon;
import 'ui.dart';

/// Soft background and strong icon colour for the tiles.
const _tints = [
  (Color(0xFFDDF5F1), Color(0xFF0B6B62)),
  (Color(0xFFE3EDFD), Color(0xFF2459A8)),
  (Color(0xFFFFF0D9), Color(0xFF9A5B00)),
  (Color(0xFFFCE6EA), Color(0xFFA83250)),
  (Color(0xFFECE8FB), Color(0xFF5B45A8)),
];

/// Every line of business for [role] under its heading, with a search that also finds what each one sells.
class IndustryPicker extends StatefulWidget {
  final BusinessRole role;
  final Industry? selected;
  final void Function(Industry) onPick;
  const IndustryPicker({super.key, required this.role, this.selected, required this.onPick});
  @override
  State<IndustryPicker> createState() => _IndustryPickerState();
}

class _IndustryPickerState extends State<IndustryPicker> {
  String q = '', group = '';

  bool _match(Industry i, String s) => '${i.label} ${tr(i.label)} ${i.hint} ${tr(i.hint)} ${i.items}'.toLowerCase().contains(s);

  @override
  Widget build(BuildContext context) {
    final s = q.trim().toLowerCase();
    final all = industriesFor(widget.role);
    final heads = {for (final i in all) i.group};
    var shown = s.isEmpty ? all.where((i) => group.isEmpty || i.group == group).toList() : all.where((i) => _match(i, s)).toList();
    // Nobody is stuck: "Something else" is always there.
    if (shown.isEmpty) shown = all.where((i) => i.id == 'other' || i.id == 'makeOther').toList();
    final groups = <String, List<Industry>>{};
    for (final i in shown) {
      (groups[s.isEmpty ? i.group : ''] ??= []).add(i);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(
        decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: tr('Search, for example milk')),
        onChanged: (v) => setState(() => q = v),
      ),
      // With so many to choose from, a heading can be picked to see only what is under it.
      if (s.isEmpty) ...[
        const SizedBox(height: 14),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(children: [
            for (final h in ['', ...heads])
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  showCheckmark: false,
                  label: Text(h.isEmpty ? 'All' : h),
                  selected: group == h,
                  onSelected: (_) => setState(() => group = h),
                ),
              ),
          ]),
        ),
      ],
      for (final g in groups.entries) ...[
        Padding(padding: const EdgeInsets.fromLTRB(4, 18, 4, 10), child: Text(g.key.isEmpty ? 'What we found' : g.key, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: inkNavy))),
        for (var i = 0; i < g.value.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final (n, line) in g.value.skip(i).take(2).indexed) ...[
                  if (n > 0) const SizedBox(width: 12),
                  Expanded(child: _Tile(line: line, tint: _tints[all.indexOf(line) % _tints.length], selected: widget.selected == line, onTap: () => widget.onPick(line))),
                ],
                if (g.value.length - i == 1) ...const [SizedBox(width: 12), Spacer()],
              ]),
            ),
          ),
      ],
    ]);
  }
}

class _Tile extends StatelessWidget {
  final Industry line;
  final (Color, Color) tint;
  final bool selected;
  final VoidCallback onTap;
  const _Tile({required this.line, required this.tint, required this.selected, required this.onTap});
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: selected ? brandSecondary : hairline, width: selected ? 2 : 1),
          boxShadow: softShadow,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(13),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: appDark ? tint.$2.withValues(alpha: 0.4) : tint.$1, borderRadius: BorderRadius.circular(14)),
                  child: Icon(industryIcon(line), color: appDark ? tint.$1 : tint.$2, size: 25),
                ),
                const SizedBox(height: 10),
                Text(line.label, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, height: 1.2, color: ink)),
                const SizedBox(height: 3),
                Text(line.hint, style: TextStyle(color: inkSoft, fontSize: 13, height: 1.25)),
              ]),
            ),
          ),
        ),
      );
}

/// The same choice as a page of its own, for changing it later. Returns the industry picked.
class IndustryPage extends StatelessWidget {
  final BusinessRole role;
  final Industry selected;
  const IndustryPage({super.key, required this.role, required this.selected});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Business type')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: IndustryPicker(role: role, selected: selected, onPick: (i) => Navigator.pop(context, i)))),
        ]),
      );
}
