import 'package:material_ui/material_ui.dart';

import '../data/currencies.dart';

/// The country's flag, drawn from a picture so it looks the same on every phone.
class Flag extends StatelessWidget {
  final String id;
  const Flag(this.id, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        width: 30,
        height: 22,
        clipBehavior: Clip.antiAlias,
        foregroundDecoration: BoxDecoration(border: Border.all(color: Colors.black12), borderRadius: BorderRadius.circular(4)),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(4)),
        child: countryById(id) == null ? const Icon(Icons.public, size: 22, color: Colors.grey) : Image.asset('assets/flags/$id.png', fit: BoxFit.cover),
      );
}

/// A list of currencies with their flags. "Other" opens a box to type any symbol.
class CurrencyField extends StatefulWidget {
  final String country, symbol;
  final void Function(String country, String symbol) onChanged;
  const CurrencyField({super.key, required this.country, required this.symbol, required this.onChanged});
  @override
  State<CurrencyField> createState() => _CurrencyFieldState();
}

class _CurrencyFieldState extends State<CurrencyField> {
  late String id = widget.country;
  late final other = TextEditingController(text: countryById(id) == null ? widget.symbol : '');

  @override
  void dispose() {
    other.dispose();
    super.dispose();
  }

  Widget _row(String id, String name, String money) => Row(children: [
        Flag(id),
        const SizedBox(width: 12),
        Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis)),
        const SizedBox(width: 8),
        Text(money, style: const TextStyle(color: Color(0xFF5B6B7E), fontSize: 14)),
      ]);

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        DropdownButtonFormField<String>(
          initialValue: id,
          isExpanded: true,
          menuMaxHeight: 420,
          borderRadius: BorderRadius.circular(16),
          decoration: const InputDecoration(labelText: 'Currency'),
          items: [
            for (final c in countries)
              DropdownMenuItem(value: c.id, child: _row(c.id, c.name, c.symbol == c.code ? c.code : '${c.symbol}  ${c.code}')),
            DropdownMenuItem(value: '', child: _row('', 'Other currency', '')),
          ],
          onChanged: (v) {
            setState(() => id = v!);
            widget.onChanged(id, countryById(id)?.symbol ?? other.text.trim());
          },
        ),
        if (id.isEmpty) ...[
          const SizedBox(height: 12),
          TextField(
            controller: other,
            decoration: const InputDecoration(labelText: 'Currency symbol', hintText: 'For example kr'),
            onChanged: (v) => widget.onChanged('', v.trim()),
          ),
        ],
      ]);
}
