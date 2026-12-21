import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../state/app_state.dart';
import 'common.dart';

/// Take payment for the bill on screen. Pops with the saved Sale.
class PayScreen extends StatefulWidget {
  const PayScreen({super.key});
  @override
  State<PayScreen> createState() => _PayScreenState();
}

class _PayScreenState extends State<PayScreen> {
  final payments = <PaymentInput>[];
  String method = 'cash';
  final amountCtl = TextEditingController();
  final refCtl = TextEditingController();
  String? error;
  bool busy = false;
  int balance = 0;
  Customer? customer;

  @override
  void initState() {
    super.initState();
    final app = context.read<AppState>();
    final id = app.cart.customerId;
    if (id != null) {
      app.repo.customers().then((cs) async {
        final c = cs.where((x) => x.id == id).firstOrNull;
        final b = await app.repo.customerBalance(id);
        if (!mounted) return;
        setState(() {
          customer = c;
          balance = b;
        });
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final f = app.features;
    final total = app.cart.totalCents(app.config!.servicePct);
    final paid = payments.fold(0, (s, p) => s + p.amountCents);
    final remaining = (total - paid).clamp(0, total);
    final typed = amountCtl.text.trim().isEmpty ? remaining : toCents(amountCtl.text);
    final methods = ['cash', 'card', 'qr', 'bank', if (f.credit) 'credit'];
    final quick = <int>{remaining, for (final n in [50000, 100000, 500000]) if (n > remaining) n}.take(4).toList();

    Future<void> addPayment(int cents) async {
      setState(() => error = null);
      if (cents <= 0) return setState(() => error = 'Enter an amount');
      if (method != 'cash' && cents > remaining) return setState(() => error = 'Only cash can be more than the amount due');
      if (method == 'credit') {
        if (customer == null) return setState(() => error = 'Choose a customer on the bill before selling on credit');
        if (customer!.creditLimitCents > 0 && balance + cents > customer!.creditLimitCents) {
          return setState(() => error = '${customer!.name} would owe ${app.money(balance + cents)}, above the limit of ${app.money(customer!.creditLimitCents)}');
        }
      }
      payments.add(PaymentInput(method, cents, reference: refCtl.text.trim()));
      amountCtl.clear();
      refCtl.clear();
      setState(() {});
      if (payments.fold(0, (s, p) => s + p.amountCents) >= total) await finish();
    }

    return Scaffold(
      appBar: AppBar(title: Text('Pay ${app.money(total)}')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final m in methods)
            ChoiceChip(label: Text(paymentLabels[m]!), selected: method == m, onSelected: (_) => setState(() => method = m)),
        ]),
        const SizedBox(height: 16),
        if (payments.isNotEmpty) ...[
          for (final p in payments)
            ListTile(dense: true, title: Text(paymentLabels[p.method]!), subtitle: p.reference.isEmpty ? null : Text('#${p.reference}'), trailing: Text(amount(p.amountCents))),
          ListTile(dense: true, title: const Text('Still to pay', style: TextStyle(fontWeight: FontWeight.bold)), trailing: Text(amount(remaining), style: const TextStyle(fontWeight: FontWeight.bold))),
          const Divider(),
        ],
        TextField(
          controller: amountCtl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: moneyInput,
          style: const TextStyle(fontSize: 22),
          decoration: InputDecoration(labelText: method == 'cash' ? 'Cash received' : 'Amount', hintText: amount(remaining), prefixText: '${app.config!.currency} '),
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => addPayment(typed),
        ),
        if (method == 'cash') ...[
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            for (var i = 0; i < quick.length; i++) ActionChip(label: Text(i == 0 ? 'Exact' : amount(quick[i])), onPressed: () => addPayment(quick[i])),
          ]),
        ],
        if (method == 'card' || method == 'qr' || method == 'bank') ...[
          const SizedBox(height: 12),
          TextField(controller: refCtl, decoration: const InputDecoration(labelText: 'Reference (optional)', hintText: 'Approval code on the slip')),
        ],
        if (method == 'credit' && customer != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text('${customer!.name} owes ${app.money(balance)} now.')),
        const SizedBox(height: 16),
        if (method == 'cash' && typed > remaining)
          Text('Change: ${app.money(typed - remaining)}', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold, color: brandPrimary)),
        if (error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(error!, style: TextStyle(color: Colors.red.shade700))),
        const SizedBox(height: 16),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
          onPressed: busy ? null : () => addPayment(typed),
          child: Text(typed >= remaining ? 'Complete sale' : 'Add part payment', style: const TextStyle(fontSize: 18)),
        ),
      ]),
    );
  }

  Future<void> finish() async {
    final app = context.read<AppState>();
    setState(() => busy = true);
    try {
      final sale = await app.repo.completeSale(app.cart, payments, staffId: app.staff!.id, shiftId: app.shift?.id, servicePct: app.config!.servicePct);
      if (mounted) Navigator.pop(context, sale);
    } catch (e) {
      setState(() {
        busy = false;
        error = e.toString();
        payments.clear();
      });
    }
  }
}
