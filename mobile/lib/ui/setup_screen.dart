import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../data/setup.dart';
import '../state/app_state.dart';
import 'common.dart';

/// First run: pick the kind of business, then the shop and owner details.
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});
  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  BusinessType? type;
  final name = TextEditingController();
  final address = TextEditingController();
  final phone = TextEditingController();
  final owner = TextEditingController();
  final pin = TextEditingController();
  bool demo = true;
  bool busy = false;

  Future<void> create() async {
    final app = context.read<AppState>();
    if (name.text.trim().isEmpty || owner.text.trim().isEmpty) return toast(context, 'Enter the shop name and your name', error: true);
    if (!RegExp(r'^\d{4,6}$').hasMatch(pin.text)) return toast(context, 'Choose a PIN of 4 to 6 digits', error: true);
    setState(() => busy = true);
    await setupShop(app.repo, type: type!, shopName: name.text.trim(), address: address.text.trim(), phone: phone.text.trim(), ownerName: owner.text.trim(), ownerPin: pin.text, demo: demo);
    await app.load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(padding: const EdgeInsets.all(20), children: type == null ? _pickType(context) : _details(context)),
          ),
        ),
      ),
    );
  }

  List<Widget> _pickType(BuildContext context) => [
        const SizedBox(height: 24),
        const Icon(Icons.storefront, size: 56, color: brandGreen),
        const SizedBox(height: 12),
        Text('Welcome to Kadé POS', textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 6),
        const Text('A till that runs on this phone. No internet or account needed.', textAlign: TextAlign.center),
        const SizedBox(height: 28),
        Text('What kind of business is this?', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        for (final t in BusinessType.values)
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              leading: Icon(switch (t) { BusinessType.grocery => Icons.local_grocery_store, BusinessType.restaurant => Icons.restaurant, BusinessType.retail => Icons.store }, color: brandGreen, size: 32),
              title: Text(t.label, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(t.hint),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => setState(() => type = t),
            ),
          ),
        const SizedBox(height: 8),
        const Text('You can switch features on or off later in Settings.', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey)),
      ];

  List<Widget> _details(BuildContext context) => [
        Row(children: [
          IconButton(onPressed: () => setState(() => type = null), icon: const Icon(Icons.arrow_back)),
          Expanded(child: Text(type!.label, style: Theme.of(context).textTheme.titleLarge)),
        ]),
        const SizedBox(height: 12),
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Business name')),
        TextField(controller: address, decoration: const InputDecoration(labelText: 'Address (printed on receipts)')),
        TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone')),
        TextField(controller: owner, decoration: const InputDecoration(labelText: 'Your name (owner)')),
        TextField(controller: pin, keyboardType: TextInputType.number, obscureText: true, inputFormatters: digitsOnly, maxLength: 6, decoration: const InputDecoration(labelText: 'Your PIN (4 to 6 digits)')),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: demo,
          onChanged: (v) => setState(() => demo = v),
          title: const Text('Add sample items and sales'),
          subtitle: Text(type == BusinessType.restaurant
              ? 'A Sri Lankan hotel menu and two weeks of orders. Good for a demo. Extra staff PINs: manager 1111, cashier 0000.'
              : 'Sample products, customers and two weeks of sales. Good for a demo. Extra staff PINs: manager 1111, cashier 0000.'),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: busy ? null : create,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          child: Text(busy ? 'Setting up…' : 'Start'),
        ),
      ];
}
