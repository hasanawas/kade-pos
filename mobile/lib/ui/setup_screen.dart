import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../state/app_state.dart';
import 'brand.dart';
import 'common.dart';
import 'currency_field.dart';
import 'language.dart';

IconData businessIcon(BusinessType t) => switch (t) {
      BusinessType.grocery => Icons.storefront,
      BusinessType.restaurant => Icons.restaurant,
      BusinessType.retail => Icons.handyman,
      BusinessType.services => Icons.content_cut,
      BusinessType.manufacturer => Icons.local_shipping,
      BusinessType.home => Icons.home_work,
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
          color: logo == null ? const Color(0xFFDDF5F1) : Colors.white,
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

/// The first page: only the business name and what it does. Logo, phone and address are asked for
/// when a detailed bill is wanted, and can be added in Settings.
/// No account or login: the app opens straight in. A PIN lock can be turned on in Settings.
/// Also used to add another business later.
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});
  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final name = TextEditingController();
  String country = 'lk', currency = 'Rs';
  bool pickCurrency = false;
  BusinessType type = BusinessType.restaurant;
  bool busy = false;

  Future<void> create() async {
    final app = context.read<AppState>();
    if (name.text.trim().isEmpty) return toast(context, 'Enter the business name', error: true);
    if (currency.isEmpty) return toast(context, 'Enter the currency symbol', error: true);
    setState(() => busy = true);
    try {
      await app.createBusiness(type: type, name: name.text.trim(), currency: currency, country: country, ownerName: 'Owner', role: switch (type) { BusinessType.manufacturer => BusinessRole.supplier, BusinessType.home => BusinessRole.home, _ => BusinessRole.shop },
          // With few things to sell nobody needs to scan. It can be switched on in Features.
          barcodes: false);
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
      // Always in sight, however small the phone.
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: Center(heightFactor: 1, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520), child: FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
                onPressed: busy ? null : create,
                icon: busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.arrow_forward),
                label: Text(adding ? 'Create business' : 'Start'),
              ))),
      ),
      body: ListView(padding: EdgeInsets.zero, children: [
        if (!adding) const _Hero(),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, adding ? 16 : 20, 20, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (!adding && context.read<AppState>().cloudAvailable) ...[
                const GoogleRestoreCard(),
                const SizedBox(height: 20),
              ],
              Text('What is your business called?', style: text.titleMedium!.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              TextField(controller: name, textCapitalization: TextCapitalization.words, style: const TextStyle(fontSize: 18), decoration: InputDecoration(labelText: tr('Business name'), prefixIcon: Icon(Icons.storefront))),
              const SizedBox(height: 22),
              Text('What do you do?', style: text.titleMedium!.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              for (var i = 0; i < mainTypes.length; i += 2)
                IntrinsicHeight(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    for (final t in mainTypes.skip(i).take(2)) ...[
                      if (t != mainTypes[i]) const SizedBox(width: 10),
                      Expanded(child: _Choice(icon: businessIcon(t), title: t.label, hint: t.hint, selected: type == t, onTap: () => setState(() => type = t))),
                    ],
                  ]),
                ),
              const SizedBox(height: 4),
              if (pickCurrency)
                CurrencyField(country: country, symbol: currency, onChanged: (c, s) {
                  country = c;
                  currency = s;
                })
              else
                Row(children: [
                  const Expanded(child: Text('Money: Sri Lankan rupees (Rs)', style: TextStyle(color: Color(0xFF5B6B7E), fontSize: 14))),
                  TextButton(onPressed: () => setState(() => pickCurrency = true), child: const Text('Change', style: TextStyle(color: Color(0xFF0B5F58), fontWeight: FontWeight.w700))),
                ]),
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
        padding: EdgeInsets.fromLTRB(24, MediaQuery.paddingOf(context).top + 22, 24, 22),
        child: Column(children: [
          const LanguageBar(),
          const SizedBox(height: 14),
          const BrandMark(size: 52),
          const SizedBox(height: 10),
          const BrandName(),
          const SizedBox(height: 12),
          const Text(brandCaption, textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontFamily: 'Outfit', fontSize: 27, fontWeight: FontWeight.w700, height: 1.1)),
          const SizedBox(height: 8),
          Text(brandPromise, textAlign: TextAlign.center, style: TextStyle(color: Colors.white.withValues(alpha: 0.82), fontSize: 15, height: 1.35)),
          const SizedBox(height: 10),
          Text('Works without internet. No account needed.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 13)),
        ]),
      );
}


/// One selectable card in the choice of business.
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
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: selected ? brandSecondary : const Color(0xFFE1E8EF), width: selected ? 2 : 1),
          boxShadow: selected ? null : softShadow,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 11, 10, 11),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(gradient: selected ? tealCardGradient : navyCardGradient, borderRadius: BorderRadius.circular(11)),
                  child: Icon(selected ? Icons.check : icon, color: Colors.white, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, height: 1.2, color: brandText)),
                    const SizedBox(height: 3),
                    Text(hint, style: const TextStyle(color: Color(0xFF5B6B7E), fontSize: 12.5, height: 1.25)),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      );
}

/// "Used Mudalali before?" Signs in with Google and brings back the businesses saved there.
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
            const Text('Used Mudalali before, or got a new phone?', style: TextStyle(fontWeight: FontWeight.bold, color: brandPrimary)),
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
                          toast(context, 'Signed in as ${app.cloudEmail}. Nothing saved there yet: type your business name below and it will be saved to this account.');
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
