import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'ui.dart';
import 'package:provider/provider.dart';

import '../data/industries.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import 'brand.dart';
import 'common.dart';
import 'currency_field.dart';
import 'language.dart';
import 'setup_art.dart';

IconData businessIcon(BusinessType t) => switch (t) {
      BusinessType.grocery => Icons.shopping_basket,
      BusinessType.restaurant => Icons.restaurant,
      BusinessType.retail => Icons.storefront,
      BusinessType.services => Icons.handshake,
      BusinessType.manufacturer => Icons.local_shipping,
      BusinessType.home => Icons.home_work,
    };

IconData industryIcon(Industry i) => switch (i.id) {
      'salon' => Icons.content_cut,
      'food' => Icons.egg,
      'bakery' || 'makeBakery' => Icons.bakery_dining,
      'clothes' || 'makeClothes' => Icons.checkroom,
      'phones' => Icons.smartphone,
      'gifts' => Icons.local_florist,
      'repairs' => Icons.handyman,
      'makeFood' => Icons.cookie,
      'farm' => Icons.agriculture,
      'drinks' => Icons.local_drink,
      'cleaning' => Icons.soap,
      'other' || 'makeOther' => Icons.category,
      _ => businessIcon(i.type),
    };

/// The business logo in a rounded square, or an icon of what it does if there is no logo.
class BrandAvatar extends StatelessWidget {
  final Uint8List? logo;
  final ShopConfig config;
  final double size;
  const BrandAvatar({super.key, required this.logo, required this.config, this.size = 44});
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
        child: logo == null ? Icon(industryIcon(config.line), color: brandPrimary, size: size * 0.55) : Image.memory(logo!, fit: BoxFit.contain),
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

/// The first pages, one question on each: shop owner, supplier or both, then the industry, then the name.
/// Logo, phone and address are asked for when a detailed bill is wanted, and can be added in Settings.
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
  int step = 0;
  BusinessRole role = BusinessRole.shop;
  Industry? industry;
  bool busy = false;

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> create() async {
    final app = context.read<AppState>();
    if (name.text.trim().isEmpty) return toast(context, 'Enter the business name', error: true);
    if (currency.isEmpty) return toast(context, 'Enter the currency symbol', error: true);
    setState(() => busy = true);
    try {
      final line = industry!;
      await app.createBusiness(
        type: line.type, industry: line, name: name.text.trim(), currency: currency, country: country, ownerName: 'Owner',
        role: line.type == BusinessType.home ? BusinessRole.home : role,
        // With few things to sell nobody needs to scan. It can be switched on in Features.
        barcodes: false,
      );
    } catch (e) {
      if (mounted) {
        setState(() => busy = false);
        toast(context, '$e', error: true);
      }
    }
  }

  void back() {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => step--);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final adding = app.businesses.isNotEmpty;
    return PopScope(
      canPop: step == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && !busy) back();
      },
      child: Scaffold(
        // Always in sight, however small the phone.
        bottomNavigationBar: step < 2
            ? null
            : SafeArea(
                minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: Center(
                  heightFactor: 1,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
                      onPressed: busy ? null : create,
                      icon: busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.arrow_forward),
                      label: Text(adding ? 'Create business' : 'Start'),
                    ),
                  ),
                ),
              ),
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          child: KeyedSubtree(
            key: ValueKey(step),
            child: switch (step) {
              0 => _RolePage(
                  onClose: adding ? () => app.startAddingBusiness(false) : null,
                  onPick: (r) => setState(() {
                    if (r != role) industry = null;
                    role = r;
                    step = 1;
                  }),
                ),
              1 => _StepPage(
                  step: 1,
                  title: role == BusinessRole.shop ? 'What kind of business is it?' : 'What do you supply?',
                  line: 'The app sets itself up to suit you.',
                  onBack: back,
                  child: _industryGrid(),
                ),
              _ => _StepPage(step: 2, title: 'What is your business called?', line: 'This name goes on your bills.', onBack: busy ? null : back, child: _nameForm()),
            },
          ),
        ),
      ),
    );
  }

  Widget _industryGrid() {
    final all = industriesFor(role);
    return Column(children: [
      for (var i = 0; i < all.length; i += 2)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (n, line) in all.skip(i).take(2).indexed) ...[
                if (n > 0) const SizedBox(width: 12),
                Expanded(
                  child: _IndustryTile(
                    line: line,
                    tint: _tints[(i + n) % _tints.length],
                    selected: industry == line,
                    onTap: () => setState(() {
                      industry = line;
                      step = 2;
                    }),
                  ),
                ),
              ],
            ]),
          ),
        ),
    ]);
  }

  Widget _nameForm() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(gradient: tealCardGradient, borderRadius: BorderRadius.circular(16)),
            child: Icon(industryIcon(industry!), color: Colors.white, size: 28),
          ),
          const SizedBox(width: 14),
          Expanded(child: Text(industry!.label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17, color: brandText))),
        ]),
        const SizedBox(height: 20),
        TextField(
          controller: name,
          textCapitalization: TextCapitalization.words,
          style: const TextStyle(fontSize: 18),
          decoration: InputDecoration(labelText: tr('Business name'), prefixIcon: const Icon(Icons.storefront)),
        ),
        const SizedBox(height: 14),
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
      ]);
}

/// Soft background and strong icon colour for the industry tiles.
const _tints = [
  (Color(0xFFDDF5F1), Color(0xFF0B6B62)),
  (Color(0xFFE3EDFD), Color(0xFF2459A8)),
  (Color(0xFFFFF0D9), Color(0xFF9A5B00)),
  (Color(0xFFFCE6EA), Color(0xFFA83250)),
  (Color(0xFFECE8FB), Color(0xFF5B45A8)),
];

/// Step one: who you are, on the brand colours.
class _RolePage extends StatelessWidget {
  final void Function(BusinessRole) onPick;
  final VoidCallback? onClose;
  const _RolePage({required this.onPick, this.onClose});
  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [brandDeep, brandPrimary, brandOcean])),
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 18, 20, MediaQuery.paddingOf(context).bottom + 18),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: 520, minHeight: box.maxHeight - MediaQuery.paddingOf(context).vertical - 36),
                child: Column(mainAxisAlignment: onClose == null ? MainAxisAlignment.spaceEvenly : MainAxisAlignment.start, children: [
                  if (onClose != null)
                    Row(children: [
                      IconButton(tooltip: tr('Close'), icon: const Icon(Icons.close, color: Colors.white), onPressed: onClose),
                      const SizedBox(width: 6),
                      const Expanded(child: Text('Add a business', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700))),
                    ])
                  else
                    Column(children: [
                      const LanguageBar(),
                      const SizedBox(height: 24),
                      const BrandMark(size: 60),
                      const SizedBox(height: 10),
                      const BrandName(),
                      const SizedBox(height: 14),
                      const Text(brandCaption, textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontFamily: 'Outfit', fontSize: 28, fontWeight: FontWeight.w700, height: 1.1)),
                      const SizedBox(height: 8),
                      Text('Works without internet. No account needed.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white.withValues(alpha: 0.82), fontSize: 14)),
                    ]),
                  const SizedBox(height: 24),
                  Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const Text('Which one are you?', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 12),
                    _RoleCard(role: BusinessRole.shop, title: 'Shop owner', line: 'I sell to customers', onPick: onPick),
                    _RoleCard(role: BusinessRole.supplier, title: 'Supplier', line: 'I make or bring products for shops', onPick: onPick),
                    _RoleCard(role: BusinessRole.both, title: 'Both', line: 'I sell to customers and supply shops', onPick: onPick),
                    if (onClose == null && context.read<AppState>().cloudAvailable) ...[const SizedBox(height: 8), const GoogleRestoreCard()],
                  ]),
                ]),
              ),
            ),
          ),
        ),
      );
}

class _RoleCard extends StatelessWidget {
  final BusinessRole role;
  final String title, line;
  final void Function(BusinessRole) onPick;
  const _RoleCard({required this.role, required this.title, required this.line, required this.onPick});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => onPick(role),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
              child: Row(children: [
                RoleArt(role: role),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: const TextStyle(fontFamily: 'Outfit', fontWeight: FontWeight.w700, fontSize: 20, height: 1.2, color: brandPrimary)),
                    const SizedBox(height: 4),
                    Text(line, style: const TextStyle(color: Color(0xFF5B6B7E), fontSize: 14, height: 1.3)),
                  ]),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.arrow_forward_ios, size: 16, color: Color(0xFF1E7D86)),
              ]),
            ),
          ),
        ),
      );
}

/// Steps two and three: a banner with the question, and the answers under it.
class _StepPage extends StatelessWidget {
  final int step;
  final String title, line;
  final VoidCallback? onBack;
  final Widget child;
  const _StepPage({required this.step, required this.title, required this.line, required this.onBack, required this.child});
  @override
  Widget build(BuildContext context) => Column(children: [
        Container(
          width: double.infinity,
          decoration: const BoxDecoration(gradient: brandGradient, borderRadius: BorderRadius.vertical(bottom: Radius.circular(28))),
          padding: EdgeInsets.fromLTRB(12, MediaQuery.paddingOf(context).top + 10, 20, 22),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  IconButton(tooltip: tr('Back'), icon: const Icon(Icons.arrow_back, color: Colors.white), onPressed: onBack),
                  const SizedBox(width: 8),
                  for (var i = 0; i < 3; i++) ...[
                    if (i > 0) const SizedBox(width: 6),
                    Expanded(child: Container(height: 5, decoration: BoxDecoration(color: i <= step ? brandSecondary : Colors.white24, borderRadius: BorderRadius.circular(3)))),
                  ],
                ]),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 12, 0, 0),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: const TextStyle(color: Colors.white, fontFamily: 'Outfit', fontSize: 25, fontWeight: FontWeight.w700, height: 1.15)),
                    const SizedBox(height: 6),
                    Text(line, style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 15)),
                  ]),
                ),
              ]),
            ),
          ),
        ),
        Expanded(
          child: ListView(padding: EdgeInsets.fromLTRB(16, 18, 16, 16 + MediaQuery.paddingOf(context).bottom), children: [
            Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: child)),
          ]),
        ),
      ]);
}

class _IndustryTile extends StatelessWidget {
  final Industry line;
  final (Color, Color) tint;
  final bool selected;
  final VoidCallback onTap;
  const _IndustryTile({required this.line, required this.tint, required this.selected, required this.onTap});
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: selected ? brandSecondary : const Color(0xFFE7EDF3), width: selected ? 2 : 1),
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
                  decoration: BoxDecoration(color: tint.$1, borderRadius: BorderRadius.circular(14)),
                  child: Icon(industryIcon(line), color: tint.$2, size: 25),
                ),
                const SizedBox(height: 10),
                Text(line.label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, height: 1.2, color: brandText)),
                const SizedBox(height: 3),
                Text(line.hint, style: const TextStyle(color: Color(0xFF5B6B7E), fontSize: 13, height: 1.25)),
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
        color: const Color(0xFFEFFBF9),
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
                          toast(context, 'Signed in as ${app.cloudEmail}. Nothing saved there yet: set up your business here and it will be saved to this account.');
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
