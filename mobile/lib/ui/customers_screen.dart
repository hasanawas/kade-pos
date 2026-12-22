import 'ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'send.dart';
import 'invoices_screen.dart';
import 'payment_picker.dart';

class CustomersScreen extends StatefulWidget {
  /// Opens as the credit book: only who owes money, the biggest first.
  final bool owing;
  const CustomersScreen({super.key, this.owing = false});
  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  String q = '';
  late String show = widget.owing ? 'owing' : 'all'; // all, shops, public, owing
  String? route;
  late bool byOwed = widget.owing;
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final wholesale = app.features.wholesale;
    return Scaffold(
      appBar: AppBar(title: Text(widget.owing ? 'Credit book' : (wholesale ? 'Customers and shops' : 'Customers')), actions: [
        IconButton(
          tooltip: tr(byOwed ? 'Sort by name' : 'Who owes most first'),
          icon: Icon(byOwed ? Icons.sort_by_alpha : Icons.trending_down),
          onPressed: () => setState(() => byOwed = !byOwed),
        ),
      ]),
      floatingActionButton: FloatingActionButton(onPressed: () => edit(app, null), child: const Icon(Icons.person_add)),
      body: FutureBuilder(
        key: ValueKey(app.rev),
        future: Future.wait([app.repo.customers(), app.repo.customerBalances(), app.repo.invoiceBalancesByCustomer()]),
        builder: (_, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final list = snap.data![0] as List<Customer>;
          final credit = snap.data![1] as Map<String, int>;
          final invs = snap.data![2] as Map<String, int>;
          final bal = {for (final c in list) c.id: (credit[c.id] ?? 0) + (invs[c.id] ?? 0)};
          final owed = bal.values.where((v) => v > 0).fold(0, (s, v) => s + v);
          final routes = {for (final c in list) if (c.route.isNotEmpty) c.route}.toList()..sort();
          final shown = list.where((c) {
            if (q.isNotEmpty && !(c.name.toLowerCase().contains(q.toLowerCase()) || c.phone.contains(q))) return false;
            if (route != null && c.route != route) return false;
            return switch (show) {
              'shops' => c.isShop,
              'public' => !c.isShop,
              'owing' => (bal[c.id] ?? 0) > 0,
              _ => true,
            };
          }).toList();
          if (byOwed) shown.sort((a, b) => (bal[b.id] ?? 0).compareTo(bal[a.id] ?? 0));
          return ListView(children: [
            Padding(padding: const EdgeInsets.all(8), child: Kpi('Customers owe you', app.money(owed))),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: TextField(decoration: InputDecoration(prefixIcon: Icon(Icons.search), hintText: tr('Name or phone')), onChanged: (v) => setState(() => q = v))),
            SizedBox(
              height: 48,
              child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8), children: [
                for (final o in [('all', 'All'), if (wholesale) ('shops', 'Shops'), if (wholesale) ('public', 'Public'), ('owing', 'Owes money')])
                  Padding(padding: const EdgeInsets.all(4), child: FilterChip(label: Text(o.$2), selected: show == o.$1, onSelected: (_) => setState(() => show = o.$1))),
                for (final r in routes)
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: FilterChip(avatar: const Icon(Icons.route, size: 16), label: Text(r), selected: route == r, onSelected: (v) => setState(() => route = v ? r : null)),
                  ),
              ]),
            ),
            if (shown.isEmpty)
              EmptyState(Icons.menu_book, list.isEmpty ? 'No customers yet.' : (show == 'owing' && q.isEmpty ? 'Nobody owes you money.' : 'Nobody found.'),
                  action: list.isEmpty ? 'Add a customer' : null, onAction: () => edit(app, null)),
            for (final c in shown)
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: (c.isShop ? brandSecondary : brandPrimary).withValues(alpha: 0.12),
                  child: Icon(c.isShop ? Icons.storefront : Icons.person, color: c.isShop ? brandSecondary : brandPrimary),
                ),
                title: Text(c.name),
                subtitle: Text([if (c.phone.isNotEmpty) c.phone, if (c.route.isNotEmpty) c.route, if (c.isShop) 'price for shops'].join(' · ')),
                trailing: Text(amount(bal[c.id] ?? 0), style: TextStyle(fontWeight: FontWeight.bold, color: (bal[c.id] ?? 0) > 0 ? Colors.red.shade700 : null)),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CustomerDetail(customer: c))),
              ),
            const SizedBox(height: 80),
          ]);
        },
      ),
    );
  }

  Future<void> edit(AppState app, Customer? c) => editCustomer(context, app, c);
}

Future<void> editCustomer(BuildContext context, AppState app, Customer? c) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => CustomerForm(customer: c)));

/// Everything about a customer or a shop you supply: contact, address, VAT number, credit terms.
/// It all goes on their invoices, so it is typed once.
class CustomerForm extends StatefulWidget {
  final Customer? customer;
  const CustomerForm({super.key, this.customer});
  @override
  State<CustomerForm> createState() => _CustomerFormState();
}

class _CustomerFormState extends State<CustomerForm> {
  late final c = widget.customer;
  late final name = TextEditingController(text: c?.name);
  late final contact = TextEditingController(text: c?.contactPerson);
  late final phone = TextEditingController(text: c?.phone);
  late final email = TextEditingController(text: c?.email);
  late final address = TextEditingController(text: c?.address);
  late final taxNo = TextEditingController(text: c?.taxNo);
  late final route = TextEditingController(text: c?.route);
  late final limit = TextEditingController(text: c == null || c!.creditLimitCents == 0 ? '' : fromCents(c!.creditLimitCents));
  late final payDays = TextEditingController(text: c == null || c!.payDays <= 0 ? '' : '${c!.payDays}');
  late final note = TextEditingController(text: c?.note);
  late bool shop;
  late bool billToBill = c?.payDays == Customer.billToBill || ((c?.payDays ?? 0) == 0 && context.read<AppState>().config!.billToBill);

  @override
  void initState() {
    super.initState();
    final app = context.read<AppState>();
    shop = c?.isShop ?? (app.features.wholesale && app.portal == Portal.supplier);
  }

  Future<void> save() async {
    final app = context.read<AppState>();
    if (name.text.trim().isEmpty) return toast(context, 'Enter the name', error: true);
    await app.repo.saveCustomer(
      id: c?.id, name: name.text.trim(), phone: phone.text.trim(), email: email.text.trim(), address: address.text.trim(),
      creditLimitCents: toCents(limit.text), priceTier: shop ? 'wholesale' : 'retail', route: route.text.trim(),
      contactPerson: contact.text.trim(), taxNo: taxNo.text.trim(), payDays: billToBill ? Customer.billToBill : (int.tryParse(payDays.text.trim()) ?? (app.config!.billToBill ? app.config!.dueDays : 0)), note: note.text.trim(),
    );
    app.changed();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final supplier = app.portal == Portal.supplier || app.features.wholesale;
    Widget field(TextEditingController ctl, String label, IconData icon, {TextInputType? type, int lines = 1, String? hint, bool words = false}) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(
            controller: ctl,
            keyboardType: type,
            maxLines: lines,
            minLines: 1,
            textCapitalization: words ? TextCapitalization.words : TextCapitalization.none,
            decoration: InputDecoration(labelText: tr(label), hintText: hint == null ? null : tr(hint), prefixIcon: Icon(icon)),
          ),
        );
    Widget section(String title) => Padding(
          padding: const EdgeInsets.fromLTRB(2, 10, 0, 10),
          child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, color: brandPrimary, fontSize: 15)),
        );
    return Scaffold(
      appBar: AppBar(title: Text(c == null ? (supplier ? 'New customer or shop' : 'New customer') : 'Edit ${c!.name}')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 100), children: [
        section('Contact'),
        field(name, supplier ? 'Shop or customer name *' : 'Name *', Icons.storefront, words: true),
        if (supplier || shop) field(contact, 'Contact person', Icons.person, words: true, hint: 'Owner or buyer you deal with'),
        field(phone, 'Phone / WhatsApp', Icons.phone, type: TextInputType.phone),
        field(email, 'Email (for invoices)', Icons.email, type: TextInputType.emailAddress),
        field(address, 'Address (for invoices and delivery)', Icons.place, lines: 3, words: true),
        if (app.features.wholesale) ...[
          section('Business'),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: shop,
            onChanged: (v) => setState(() => shop = v),
            title: const Text('Shop or business'),
            subtitle: const Text('Gets the price for shops'),
          ),
          const SizedBox(height: 8),
          field(taxNo, 'VAT / BR number', Icons.badge, hint: 'Printed on their invoices'),
          field(route, 'Route or area', Icons.route, words: true, hint: 'e.g. Kandy'),
        ] else
          field(taxNo, 'VAT / BR number (if a business)', Icons.badge),
        section('Credit'),
        if (supplier)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: billToBill,
            onChanged: (v) => setState(() => billToBill = v),
            title: const Text('Bill to bill'),
            subtitle: const Text('Pays the last bill when you bring the next one'),
          ),
        Row(children: [
          Expanded(child: field(limit, 'Credit limit', Icons.account_balance_wallet, type: const TextInputType.numberWithOptions(decimal: true), hint: 'Empty = no limit')),
          if (!billToBill) const SizedBox(width: 12),
          if (!billToBill) Expanded(child: field(payDays, 'Days to pay', Icons.event, type: TextInputType.number, hint: 'Default ${app.config!.dueDays}')),
        ]),
        section('Notes'),
        field(note, 'Notes', Icons.notes, lines: 3, hint: 'Delivery times, preferred items, anything to remember'),
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)), onPressed: save, icon: const Icon(Icons.check), label: const Text('Save')),
        ),
      ),
    );
  }
}

class CustomerDetail extends StatelessWidget {
  final Customer customer;
  const CustomerDetail({super.key, required this.customer});
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: Text(customer.name), actions: [IconButton(onPressed: () => editCustomer(context, app, customer), icon: const Icon(Icons.edit))]),
      body: FutureBuilder<List<Map<String, Object?>>>(
        key: ValueKey(app.rev),
        future: app.repo.ledger(customer.id),
        builder: (_, snap) {
          final rows = snap.data ?? [];
          void newDoc(InvoiceKind k) => Navigator.push(context, MaterialPageRoute(builder: (_) => InvoiceEditor(kind: k, customer: customer)));
          var run = 0;
          final withBal = [for (final r in rows) (r, run += r['amount_cents'] as int)].reversed.toList();
          return ListView(children: [
            Padding(padding: const EdgeInsets.all(8), child: Kpi(app.features.invoices ? 'Owes you now' : 'Owes the shop', app.money(run), color: run > 0 ? Colors.orange.shade50 : null)),
            _Details(customer),
            _Remind(customer, creditCents: run),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: FilledButton.icon(
                icon: const Icon(Icons.payments),
                label: const Text('Record a repayment'),
                onPressed: () async {
                  final v = await askPayment(context, 'Repayment from ${customer.name}', suggestedCents: run, message: 'Owes ${app.money(run)}');
                  if (v == null) return;
                  try {
                    await app.repo.recordRepayment(customer.id, v.cents, app.staff!.id, customer.name, method: v.choice.method, reference: v.choice.reference);
                    app.changed();
                  } catch (e) {
                    if (context.mounted) toast(context, e.toString(), error: true);
                  }
                },
              ),
            ),
            if (app.features.invoices)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: Row(children: [
                  if (app.features.orders) Expanded(child: OutlinedButton.icon(icon: const Icon(Icons.assignment), label: const Text('New order'), onPressed: () => newDoc(InvoiceKind.salesOrder))),
                  if (app.features.orders) const SizedBox(width: 8),
                  Expanded(child: OutlinedButton.icon(icon: const Icon(Icons.description), label: const Text('New invoice'), onPressed: () => newDoc(InvoiceKind.invoice))),
                ]),
              ),
            if (app.features.invoices)
              FutureBuilder(
                future: app.repo.invoices(),
                builder: (_, s2) {
                  final mine = (s2.data ?? []).where((i) => i.customerId == customer.id).toList();
                  if (mine.isEmpty) return const SizedBox.shrink();
                  return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Padding(padding: EdgeInsets.fromLTRB(16, 16, 16, 4), child: Text('Invoices and orders', style: TextStyle(fontWeight: FontWeight.bold, color: brandPrimary))),
                    for (final i in mine.take(20))
                      ListTile(
                        dense: true,
                        leading: Icon(docIcon(i.kind), color: brandPrimary),
                        title: Text('${i.number} · ${app.money(i.totalCents)}'),
                        subtitle: Text(uiDate('d MMM yyyy').format(i.issueDate)),
                        trailing: StatusChip(i.status),
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => InvoiceDetail(id: i.id))),
                      ),
                  ]);
                },
              ),
            if (withBal.isNotEmpty) const Padding(padding: EdgeInsets.fromLTRB(16, 16, 16, 4), child: Text('Credit book', style: TextStyle(fontWeight: FontWeight.bold, color: brandPrimary))),
            for (final (r, bal) in withBal)
              ListTile(
                dense: true,
                title: Text(r['note'] as String),
                subtitle: Text(uiDate('d MMM yyyy').format(DateTime.parse(r['created_at'] as String).toLocal())),
                trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(amount(r['amount_cents'] as int), style: TextStyle(color: (r['amount_cents'] as int) < 0 ? brandPrimary : null, fontWeight: FontWeight.w600)),
                  Text('bal ${amount(bal)}', style: const TextStyle(fontSize: 11)),
                ]),
              ),
          ]);
        },
      ),
    );
  }
}


/// Contact details, VAT number and credit terms at the top of a customer's page.
class _Details extends StatelessWidget {
  final Customer c;
  const _Details(this.c);
  @override
  Widget build(BuildContext context) {
    final rows = <(IconData, String)>[
      if (c.contactPerson.isNotEmpty) (Icons.person, c.contactPerson),
      if (c.phone.isNotEmpty) (Icons.phone, c.phone),
      if (c.email.isNotEmpty) (Icons.email, c.email),
      if (c.address.isNotEmpty) (Icons.place, c.address),
      if (c.taxNo.isNotEmpty) (Icons.badge, 'VAT/BR ${c.taxNo}'),
      if (c.route.isNotEmpty) (Icons.route, '${c.route} route'),
      if (c.creditLimitCents > 0 || c.payDays != 0)
        (Icons.account_balance_wallet, [
          if (c.creditLimitCents > 0) 'Credit limit ${context.read<AppState>().money(c.creditLimitCents)}',
          if (c.payDays == Customer.billToBill) 'pays bill to bill',
          if (c.payDays > 0) 'pays in ${c.payDays} days',
        ].join(' · ')),
      if (c.note.isNotEmpty) (Icons.notes, c.note),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(children: [
          for (final (icon, text) in rows)
            ListTile(dense: true, visualDensity: VisualDensity.compact, leading: Icon(icon, size: 20), title: Text(text)),
        ]),
      ),
    );
  }
}

/// "Remind on WhatsApp" when the customer owes money on invoices or the credit book.
class _Remind extends StatelessWidget {
  final Customer c;
  final int creditCents;
  const _Remind(this.c, {required this.creditCents});
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return FutureBuilder<List<Invoice>>(
      future: app.repo.invoices(kind: InvoiceKind.invoice),
      builder: (_, snap) {
        final unpaid = (snap.data ?? []).where((i) => i.customerId == c.id && !i.cancelled && i.balanceCents > 0).toList();
        final total = creditCents + unpaid.fold<int>(0, (s, i) => s + i.balanceCents);
        if (total <= 0) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFF128C7E), minimumSize: const Size.fromHeight(46)),
            icon: const Icon(Icons.chat),
            label: Text('Remind on WhatsApp: owes ${app.money(total)}'),
            onPressed: () async {
              final phone = c.phone.isNotEmpty ? c.phone : await askPhone(context, title: "${c.name}'s WhatsApp number");
              if (phone == null || !context.mounted) return;
              await whatsappTo(context, phone, reminderText(app, c, creditCents: creditCents, unpaid: unpaid));
            },
          ),
        );
      },
    );
  }
}
