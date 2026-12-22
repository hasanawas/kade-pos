import '../data/models.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'dashboard.dart';
import 'payment_picker.dart';
import 'ui.dart';

/// Bill to bill: the bills a customer has not paid yet, with one button to collect them before giving the next one.
/// Shows nothing when everything is paid.
class OldBillsCard extends StatelessWidget {
  final AppState app;
  final String? customerId;

  /// The bill on screen. Only older ones are shown.
  final Invoice? before;
  const OldBillsCard({super.key, required this.app, required this.customerId, this.before});

  @override
  Widget build(BuildContext context) => customerId == null
      ? const SizedBox.shrink()
      : FutureBuilder<List<Invoice>>(
          key: ValueKey('${app.rev}-$customerId'),
          future: app.repo.unpaidBills(customerId!, before: before),
          builder: (context, snap) {
            final bills = snap.data ?? const <Invoice>[];
            if (bills.isEmpty) return const SizedBox.shrink();
            final due = bills.fold(0, (s, b) => s + b.balanceCents);
            return FlatCard(
              margin: const EdgeInsets.symmetric(vertical: 8),
              color: const Color(0xFFFFF7E8),
              border: const Color(0xFFF3DDB0),
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(child: Text(bills.length == 1 ? 'Last bill is not paid' : '${bills.length} old bills are not paid', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: brandText))),
                  Text(app.money(due), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: inkAmber)),
                ]),
                const SizedBox(height: 4),
                for (final b in bills.take(3)) Text('${b.number} · ${uiDate('d MMM').format(b.issueDate)} · ${amount(b.balanceCents)}', style: const TextStyle(color: inkSoft)),
                if (bills.length > 3) Text('and ${bills.length - 3} more', style: const TextStyle(color: inkSoft)),
                const SizedBox(height: 10),
                FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                  onPressed: () => collectOldBills(context, app, bills),
                  icon: const Icon(Icons.payments),
                  label: const Text('Collect it now'),
                ),
              ]),
            );
          },
        );
}

/// Asks how much was paid for the old bills and records it, the oldest bill first.
Future<void> collectOldBills(BuildContext context, AppState app, List<Invoice> bills) async {
  final due = bills.fold(0, (s, b) => s + b.balanceCents);
  final amt = TextEditingController(text: fromCents(due));
  final pay = PaymentChoice();
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => StatefulBuilder(
      builder: (d, set) => AlertDialog(
        title: Text('Collect from ${bills.first.customerName}'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('They have to pay ${app.money(due)}. Change it if they paid less.'),
            const SizedBox(height: 14),
            TextField(controller: amt, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: moneyInput, decoration: InputDecoration(labelText: tr('How much did they pay?'), prefixText: '${app.config!.currency} ')),
            const SizedBox(height: 14),
            const Text('Paid by'),
            const SizedBox(height: 6),
            PaymentPicker(value: pay, onChanged: () => set(() {})),
          ]),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Paid'))],
      ),
    ),
  );
  if (ok != true) return;
  try {
    await app.repo.payOldBills(bills, toCents(amt.text), method: pay.method, note: pay.reference, shiftId: app.shift?.id, staffId: app.staff!.id);
    app.changed();
    if (context.mounted) toast(context, 'Payment saved');
  } catch (e) {
    if (context.mounted) toast(context, '$e', error: true);
  }
}
