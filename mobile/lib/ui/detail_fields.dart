import '../data/industries.dart';
import 'common.dart';
import 'dashboard.dart';
import 'ui.dart';

/// Boxes for the details one kind of business writes down. [values] is changed as they are typed.
class DetailFields extends StatefulWidget {
  final List<Detail> fields;
  final Map<String, String> values;
  final VoidCallback? onChanged;

  /// Whether several sizes can be typed at once.
  final bool many;
  const DetailFields({super.key, required this.fields, required this.values, this.onChanged, this.many = false});
  @override
  State<DetailFields> createState() => _DetailFieldsState();
}

class _DetailFieldsState extends State<DetailFields> {
  late final ctl = {for (final d in widget.fields) if (!d.date) d.label: TextEditingController(text: widget.values[d.label])};

  @override
  void dispose() {
    for (final c in ctl.values) {
      c.dispose();
    }
    super.dispose();
  }

  void put(String k, String v) {
    v.trim().isEmpty ? widget.values.remove(k) : widget.values[k] = v.trim();
    widget.onChanged?.call();
  }

  Future<void> pick(Detail d) async {
    final now = DateTime.now();
    final v = await showDatePicker(context: context, initialDate: DateTime.tryParse(widget.values[d.label] ?? '') ?? now, firstDate: DateTime(now.year - 2), lastDate: DateTime(now.year + 20));
    if (v == null || !mounted) return;
    setState(() => put(d.label, '${v.year}-${v.month.toString().padLeft(2, '0')}-${v.day.toString().padLeft(2, '0')}'));
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (n, d) in widget.fields.indexed) ...[
          if (n > 0) const SizedBox(height: 12),
          if (d.date)
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => pick(d),
              child: InputDecorator(
                isEmpty: widget.values[d.label] == null,
                decoration: InputDecoration(
                  labelText: tr(d.label),
                  suffixIcon: widget.values[d.label] == null
                      ? const Icon(Icons.event)
                      : IconButton(tooltip: tr('Clear'), icon: const Icon(Icons.close), onPressed: () => setState(() => put(d.label, ''))),
                ),
                child: widget.values[d.label] == null ? null : Text(detailText(d.label, widget.values[d.label]!)),
              ),
            )
          else
            TextField(
              controller: ctl[d.label],
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: tr(d.label), hintText: d.hint.isEmpty ? null : tr(d.hint), helperText: widget.many && d.many ? tr('Type more than one with commas to add them all') : null),
              onChanged: (v) => put(d.label, v),
            ),
        ],
      ]);
}

/// A slim row that shows the bill's details, or asks for them. Tap to fill them in.
class BillDetailsRow extends StatelessWidget {
  final List<Detail> fields;
  final Map<String, String> values;
  final VoidCallback onChanged;
  const BillDetailsRow({super.key, required this.fields, required this.values, required this.onChanged});

  Future<void> edit(BuildContext context) async {
    final v = Map.of(values);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Bill details'),
        content: SizedBox(width: 420, child: SingleChildScrollView(child: Padding(padding: const EdgeInsets.only(top: 6), child: DetailFields(fields: fields, values: v)))),
        actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Save'))],
      ),
    );
    if (ok != true) return;
    values
      ..clear()
      ..addAll(v);
    onChanged();
  }

  @override
  Widget build(BuildContext context) => Material(
        color: mint,
        child: InkWell(
          onTap: () => edit(context),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 9, 10, 9),
            child: Row(children: [
              const Icon(Icons.edit_note, size: 21, color: inkTeal),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  values.isEmpty ? [for (final f in fields) tr(f.label)].join(', ') : [for (final e in values.entries) '${tr(e.key)}: ${detailText(e.key, e.value)}'].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: brandText, fontWeight: FontWeight.w600, fontSize: 14),
                ),
              ),
              const Icon(Icons.chevron_right, color: inkTeal),
            ]),
          ),
        ),
      );
}

/// "Size: M" lines for a bill, in English like the rest of it.
List<String> detailLines(Map<String, String> d) => [for (final e in d.entries) '${e.key}: ${detailText(e.key, e.value)}'];
