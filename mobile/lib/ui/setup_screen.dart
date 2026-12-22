import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'theme.dart';

IconData roleIcon(BusinessRole r) => switch (r) {
      BusinessRole.shop => Icons.storefront,
      BusinessRole.supplier => Icons.local_shipping,
      BusinessRole.both => Icons.compare_arrows,
    };

IconData businessIcon(BusinessType t) => switch (t) {
      BusinessType.grocery => Icons.local_grocery_store,
      BusinessType.restaurant => Icons.restaurant,
      BusinessType.retail => Icons.store,
      BusinessType.services => Icons.content_cut,
      BusinessType.manufacturer => Icons.factory,
    };

/// The business logo in a rounded square, or the business-type icon if there is no logo.
class BrandAvatar extends StatelessWidget {
  final Uint8List? logo;
  final BusinessType type;
  final double size;
  const BrandAvatar({super.key, required this.logo, required this.type, this.size = 44});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: logo == null ? brandSecondary.withValues(alpha: 0.15) : Colors.white,
          borderRadius: BorderRadius.circular(size * 0.22),
          border: Border.all(color: Colors.black12),
        ),
        child: logo == null ? Icon(businessIcon(type), color: brandPrimary, size: size * 0.55) : Image.memory(logo!, fit: BoxFit.contain),
      );
}

/// Picks a logo picture from the phone. Returns null if cancelled or too big.
Future<Uint8List?> pickLogo(BuildContext context) async {
  final f = await FilePicker.pickFile(type: FileType.image);
  if (f == null) return null;
  final bytes = await f.readAsBytes();
  if (bytes.length > 1500000) {
    if (context.mounted) toast(context, 'That picture is too big. Pick one under 1.5 MB.', error: true);
    return null;
  }
  return bytes;
}

/// The first page: the business name and details and the kind of business.
/// No account or login: the app opens straight in. A PIN lock can be turned on in Settings.
/// Also used to add another business later.
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});
  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  BusinessType type = BusinessType.grocery;
  final name = TextEditingController();
  final owner = TextEditingController();
  final phone = TextEditingController();
  final email = TextEditingController();
  final address = TextEditingController();
  final taxNo = TextEditingController();
  final currency = TextEditingController(text: 'Rs');
  bool demo = false;
  BusinessRole role = BusinessRole.shop;
  Uint8List? logo;
  bool busy = false;

  Future<void> create() async {
    final app = context.read<AppState>();
    if (name.text.trim().isEmpty) return toast(context, 'Enter the business name', error: true);
    setState(() => busy = true);
    try {
      await app.createBusiness(
        logo: logo, type: type, name: name.text.trim(), address: address.text.trim(), phone: phone.text.trim(), email: email.text.trim(),
        taxNo: taxNo.text.trim(), currency: currency.text.trim().isEmpty ? 'Rs' : currency.text.trim(),
        ownerName: owner.text.trim().isEmpty ? 'Owner' : owner.text.trim(), demo: demo,
        role: role,
      );
    } catch (e) {
      if (mounted) {
        setState(() => busy = false);
        toast(context, '$e', error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final adding = app.businesses.isNotEmpty;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: adding
          ? AppBar(
              title: const Text('Add a business'),
              leading: IconButton(icon: const Icon(Icons.close), onPressed: busy ? null : () => app.startAddingBusiness(false)),
            )
          : null,
      body: ListView(padding: EdgeInsets.zero, children: [
        if (!adding) const _Hero(),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, adding ? 16 : 20, 20, 32 + MediaQuery.paddingOf(context).bottom),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (!adding && context.read<AppState>().cloudAvailable) ...[
                const GoogleRestoreCard(),
                const SizedBox(height: 20),
              ],
              Text('What do you do?', style: text.titleMedium),
              const SizedBox(height: 8),
              for (final r in BusinessRole.values)
                _Choice(icon: roleIcon(r), title: r.label, hint: r.hint, selected: role == r, onTap: () => setState(() => role = r)),
              const SizedBox(height: 20),
              Text('Business details', style: text.titleMedium),
              const SizedBox(height: 10),
              Row(children: [
                GestureDetector(
                  onTap: () async {
                    final b = await pickLogo(context);
                    if (b != null) setState(() => logo = b);
                  },
                  child: logo == null
                      ? Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: brandSecondary, width: 2),
                          ),
                          child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Icon(Icons.add_a_photo, color: brandSecondary),
                            Text('Logo', style: TextStyle(fontSize: 12, color: brandSecondary)),
                          ]),
                        )
                      : BrandAvatar(logo: logo, type: role == BusinessRole.supplier ? BusinessType.manufacturer : type, size: 72),
                ),
                const SizedBox(width: 14),
                const Expanded(child: Text('Add your logo or shop photo. It appears in the app and on every invoice and receipt you send.')),
              ]),
              const SizedBox(height: 14),
              TextField(controller: name, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Business name *', prefixIcon: Icon(Icons.storefront))),
              const SizedBox(height: 12),
              TextField(controller: owner, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Owner name', prefixIcon: Icon(Icons.person))),
              const SizedBox(height: 12),
              TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone', prefixIcon: Icon(Icons.phone))),
              const SizedBox(height: 12),
              TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.email))),
              const SizedBox(height: 12),
              TextField(controller: address, textCapitalization: TextCapitalization.words, maxLines: 2, minLines: 1, decoration: const InputDecoration(labelText: 'Address', prefixIcon: Icon(Icons.place))),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(flex: 3, child: TextField(controller: taxNo, decoration: const InputDecoration(labelText: 'VAT / BR number', prefixIcon: Icon(Icons.badge)))),
                const SizedBox(width: 12),
                Expanded(child: TextField(controller: currency, decoration: const InputDecoration(labelText: 'Currency'))),
              ]),
              const SizedBox(height: 24),
              if (role.hasShop) ...[
                Text(role == BusinessRole.both ? 'What kind of shop do you run?' : 'What kind of shop is it?', style: text.titleMedium),
                const SizedBox(height: 8),
                for (final t in BusinessType.values)
                  if (!t.isSupplier) _Choice(icon: businessIcon(t), title: t.label, hint: t.hint, selected: type == t, onTap: () => setState(() => type = t)),
              ],
              const Padding(
                padding: EdgeInsets.only(top: 4, left: 4),
                child: Text('Every feature can be switched on or off later in Settings.', style: TextStyle(color: Colors.grey)),
              ),
              const SizedBox(height: 16),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: demo,
                onChanged: (v) => setState(() => demo = v),
                title: const Text('Add sample items and sales'),
                subtitle: const Text('Good for trying the app or showing it to someone'),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                onPressed: busy ? null : create,
                icon: busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.arrow_forward),
                label: Text(adding ? 'Create business' : 'Start'),
              ),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

/// The welcome banner on the first page.
class _Hero extends StatelessWidget {
  const _Hero();
  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(gradient: brandGradient, borderRadius: BorderRadius.vertical(bottom: Radius.circular(32))),
        padding: EdgeInsets.fromLTRB(24, MediaQuery.paddingOf(context).top + 28, 24, 30),
        child: Column(children: [
          const KadeMark(size: 72),
          const SizedBox(height: 16),
          const Text('Welcome to Kadé', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text('Run your shop or your supply business from one app: sales, invoices, stock and accounts.',
              textAlign: TextAlign.center, style: TextStyle(color: Colors.white.withValues(alpha: 0.78), fontSize: 15, height: 1.35)),
          const SizedBox(height: 16),
          Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
            for (final (icon, label) in const [(Icons.point_of_sale, 'Sell'), (Icons.description, 'Invoices'), (Icons.inventory_2, 'Stock'), (Icons.insights, 'Accounts')])
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(20)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(icon, size: 15, color: brandSecondary),
                  const SizedBox(width: 6),
                  Text(label, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                ]),
              ),
          ]),
          const SizedBox(height: 14),
          Text('No account needed. Your data stays on this phone.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 12.5)),
        ]),
      );
}


/// One selectable card in a list of choices.
class _Choice extends StatelessWidget {
  final IconData icon;
  final String title, hint;
  final bool selected;
  final VoidCallback onTap;
  const _Choice({required this.icon, required this.title, required this.hint, required this.selected, required this.onTap});
  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFEFFBF9) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: selected ? brandSecondary : const Color(0xFFE1E8EF), width: selected ? 2 : 1),
          boxShadow: selected ? null : softShadow,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
              child: Row(children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(gradient: selected ? tealCardGradient : navyCardGradient, borderRadius: BorderRadius.circular(14)),
                  child: Icon(icon, color: Colors.white, size: 24),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: brandText)),
                    const SizedBox(height: 3),
                    Text(hint, style: const TextStyle(color: Color(0xFF5B6B7E), fontSize: 13, height: 1.3)),
                  ]),
                ),
                const SizedBox(width: 8),
                Icon(selected ? Icons.check_circle : Icons.circle_outlined, color: selected ? brandSecondary : const Color(0xFFC3CEDA)),
              ]),
            ),
          ),
        ),
      );
}

/// "Used Kadé before?" Signs in with Google and brings back the businesses saved there.
class GoogleRestoreCard extends StatefulWidget {
  const GoogleRestoreCard({super.key});
  @override
  State<GoogleRestoreCard> createState() => _GoogleRestoreCardState();
}

class _GoogleRestoreCardState extends State<GoogleRestoreCard> {
  bool busy = false;

  @override
  Widget build(BuildContext context) => Card(
        color: brandSecondary.withValues(alpha: 0.08),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Used Kadé before, or got a new phone?', style: TextStyle(fontWeight: FontWeight.bold, color: brandPrimary)),
            const SizedBox(height: 4),
            const Text('Sign in with the Google account you used, and your businesses come back with all their data.'),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46), backgroundColor: Colors.white),
              icon: busy ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.cloud_download),
              label: const Text('Sign in with Google'),
              onPressed: busy
                  ? null
                  : () async {
                      final app = context.read<AppState>();
                      setState(() => busy = true);
                      try {
                        final n = await app.connectCloud();
                        if (!context.mounted) return;
                        if (n == 0) {
                          toast(context, 'Signed in as ${app.cloudEmail}. Nothing saved there yet: fill in your business below and it will be saved to this account.');
                        }
                      } catch (e) {
                        if (context.mounted) toast(context, e.toString(), error: true);
                      } finally {
                        if (mounted) setState(() => busy = false);
                      }
                    },
            ),
          ]),
        ),
      );
}
