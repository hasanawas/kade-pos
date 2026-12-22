import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models.dart';

/// The method and its details (cheque number, bank and date; slip or transfer reference).
class PaymentChoice {
  String method;
  String reference = '';
  PaymentChoice([this.method = 'cash']);
}

IconData paymentIcon(String m) => switch (m) {
      'cash' => Icons.payments,
      'card' => Icons.credit_card,
      'qr' => Icons.qr_code_2,
      'bank' => Icons.account_balance,
      'cheque' => Icons.edit_note,
      'wallet' => Icons.phone_android,
      'credit' => Icons.menu_book,
      _ => Icons.more_horiz,
    };

/// Chips for how the money was paid, plus the details that method needs.
class PaymentPicker extends StatefulWidget {
  final PaymentChoice value;
  final List<String> methods;
  final VoidCallback? onChanged;
  const PaymentPicker({super.key, required this.value, this.methods = payMethods, this.onChanged});
  @override
  State<PaymentPicker> createState() => _PaymentPickerState();
}

class _PaymentPickerState extends State<PaymentPicker> {
  final ref = TextEditingController();
  final chequeNo = TextEditingController();
  final bank = TextEditingController();
  DateTime chequeDate = DateTime.now();

  void _update() {
    final v = widget.value;
    if (v.method == 'cheque') {
      v.reference = [
        if (chequeNo.text.trim().isNotEmpty) 'No. ${chequeNo.text.trim()}',
        if (bank.text.trim().isNotEmpty) bank.text.trim(),
        'dated ${DateFormat('d MMM yyyy').format(chequeDate)}',
      ].join(' · ');
    } else {
      v.reference = ref.text.trim();
    }
    widget.onChanged?.call();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _update());
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.value;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final m in widget.methods)
          ChoiceChip(
            avatar: Icon(paymentIcon(m), size: 18),
            label: Text(paymentLabels[m] ?? m),
            selected: v.method == m,
            onSelected: (_) {
              setState(() => v.method = m);
              _update();
            },
          ),
      ]),
      if (v.method == 'cheque') ...[
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: TextField(controller: chequeNo, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Cheque number'), onChanged: (_) => _update())),
          const SizedBox(width: 10),
          Expanded(child: TextField(controller: bank, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Bank', hintText: 'e.g. BOC'), onChanged: (_) => _update())),
        ]),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () async {
            final d = await showDatePicker(context: context, initialDate: chequeDate, firstDate: DateTime(2020), lastDate: DateTime(2100));
            if (d == null) return;
            setState(() => chequeDate = d);
            _update();
          },
          icon: const Icon(Icons.event),
          label: Text('Cheque date ${DateFormat('d MMM yyyy').format(chequeDate)}'),
        ),
        const Padding(
          padding: EdgeInsets.only(top: 4),
          child: Text('Cheques are listed in Money report > Cheques until you mark them cleared.', style: TextStyle(color: Colors.grey, fontSize: 12)),
        ),
      ] else if (v.method != 'cash' && v.method != 'credit') ...[
        const SizedBox(height: 12),
        TextField(controller: ref, decoration: InputDecoration(labelText: referenceLabel(v.method)), onChanged: (_) => _update()),
      ],
    ]);
  }
}

/// Asks how much was paid and how. Returns null if cancelled.
Future<({int cents, PaymentChoice choice})?> askPayment(BuildContext context, String title,
    {int? suggestedCents, String? message, String amountLabel = 'Amount received', List<String> methods = payMethods}) async {
  final amt = TextEditingController(text: suggestedCents == null || suggestedCents <= 0 ? '' : fromCents(suggestedCents));
  final choice = PaymentChoice();
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (message != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(message)),
          TextField(
            controller: amt,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
            decoration: InputDecoration(labelText: amountLabel),
          ),
          const SizedBox(height: 14),
          const Text('How was it paid?'),
          const SizedBox(height: 6),
          PaymentPicker(value: choice, methods: methods),
        ]),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Save'))],
    ),
  );
  if (ok != true) return null;
  return (cents: toCents(amt.text), choice: choice);
}
