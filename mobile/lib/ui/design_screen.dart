import 'package:provider/provider.dart';

import '../data/models.dart';
import '../state/app_state.dart';
import 'bill_slip.dart';
import 'dashboard.dart';
import 'common.dart';
import 'invoice_settings.dart';
import 'receipt.dart';
import 'ui.dart';

const _colors = [0xFF15304B, 0xFF14B8A6, 0xFF3B82F6, 0xFF111827, 0xFF166534, 0xFF7F1D1D, 0xFF6D28D9, 0xFFC2410C];

/// The looks an invoice can have: id, name and what it is good for.
const invoiceDesigns = [
  ('modern', 'Modern', 'Colour band on top with your logo'),
  ('classic', 'Classic', 'White page, coloured table'),
  ('side', 'Side stripe', 'Colour down the side, soft boxes'),
  ('elegant', 'Elegant', 'Name in the middle, thin lines'),
  ('simple', 'Simple', 'Black and white, saves ink'),
];

/// This bill in the shop's design, colour and logo.
BillSlip billSlip(AppState app, ReceiptData r, {bool copy = false}) =>
    BillSlip(r, design: r.cfg.billDesign, color: Color(r.cfg.style.color), logo: r.cfg.style.showLogo ? app.logo : null, copy: copy);

/// A bill on the page, as a sheet of paper.
class BillPaper extends StatelessWidget {
  final ReceiptData r;
  final bool copy;
  const BillPaper(this.r, {super.key, this.copy = false});
  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), boxShadow: softShadow),
          clipBehavior: Clip.antiAlias,
          child: billSlip(context.watch<AppState>(), r, copy: copy),
        ),
      );
}

/// Opens the designs from a bill.
class DesignButton extends StatelessWidget {
  const DesignButton({super.key});
  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: tr('Bill design'),
        icon: const Icon(Icons.palette_outlined),
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DesignScreen())),
      );
}

/// Pick how bills and invoices look, from pictures with the shop's own name on them. A tap saves it.
class DesignScreen extends StatelessWidget {
  /// Opens on the invoices, for a business with no till.
  final bool invoices;
  const DesignScreen({super.key, this.invoices = false});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = app.config!;
    Future<void> set(void Function() change) async {
      change();
      c.keepCountersFrom((await app.repo.config())!);
      await app.saveConfig(c);
    }

    void open(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    final bill = sampleBill(c);
    BillSlip slip(String design) => BillSlip(bill, design: design, color: Color(c.style.color), logo: c.style.showLogo ? app.logo : null);
    final color = DesignColors(color: c.style.color, onPick: (v) => set(() => c.style.color = v));
    Widget big(VoidCallback onTap) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: OutlinedButton.icon(style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)), onPressed: onTap, icon: const Icon(Icons.zoom_in), label: const Text('See it big')),
        );

    return DefaultTabController(
      length: 2,
      initialIndex: invoices ? 1 : 0,
      child: Scaffold(
        appBar: AppBar(title: const Text('Bill design'), bottom: TabBar(tabs: [Tab(text: tr('Bills')), Tab(text: tr('Invoices'))])),
        body: TabBarView(children: [
          ListView(padding: const EdgeInsets.only(top: 14, bottom: 24), children: [
            _Grid([
              for (final (id, name, hint) in billDesigns)
                _DesignCard(
                  name: name, hint: hint, selected: c.billDesign == id, onTap: () => set(() => c.billDesign = id),
                  picture: FittedBox(fit: BoxFit.fitWidth, alignment: Alignment.topCenter, child: slip(id)),
                ),
            ]),
            color,
            big(() => open(Scaffold(
                  appBar: AppBar(title: const Text('Preview')),
                  body: SingleChildScrollView(padding: const EdgeInsets.all(16), child: BillPaper(bill)),
                ))),
          ]),
          ListView(padding: const EdgeInsets.only(top: 14, bottom: 24), children: [
            InvoiceDesignPicker(cfg: c, onPick: (t) => set(() => c.style.template = t)),
            if (c.style.template != 'simple') color,
            big(() => previewInvoice(context, app, c)),
            ListTile(
              leading: const Icon(Icons.tune),
              title: const Text('Invoice details'),
              subtitle: const Text('Paper size, VAT, bank details, numbers'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => open(const InvoiceSettings()),
            ),
          ]),
        ]),
      ),
    );
  }
}

/// The five invoice designs as small pages.
class InvoiceDesignPicker extends StatelessWidget {
  final ShopConfig cfg;
  final void Function(String) onPick;
  const InvoiceDesignPicker({super.key, required this.cfg, required this.onPick});
  @override
  Widget build(BuildContext context) => _Grid([
        for (final (id, name, hint) in invoiceDesigns)
          _DesignCard(
            name: name, hint: hint, selected: cfg.style.template == id, onTap: () => onPick(id),
            picture: FittedBox(fit: BoxFit.fitWidth, alignment: Alignment.topCenter, child: _InvoiceSketch(id, cfg.shopName, id == 'simple' ? Colors.black : Color(cfg.style.color))),
          ),
      ]);
}

/// The colour used on bills and invoices.
class DesignColors extends StatelessWidget {
  final int color;
  final void Function(int) onPick;
  const DesignColors({super.key, required this.color, required this.onPick});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Colour', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          const SizedBox(height: 10),
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (final v in _colors)
              GestureDetector(
                onTap: () => onPick(v),
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: Color(v),
                    shape: BoxShape.circle,
                    border: Border.all(color: color == v ? brandSecondary : Colors.white, width: 3),
                    boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 2)],
                  ),
                  child: color == v ? const Icon(Icons.check, color: Colors.white, size: 18) : null,
                ),
              ),
          ]),
        ]),
      );
}

class _Grid extends StatelessWidget {
  final List<Widget> cards;
  const _Grid(this.cards);
  @override
  Widget build(BuildContext context) => GridView(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 230, mainAxisExtent: 268, crossAxisSpacing: 10, mainAxisSpacing: 10),
        children: cards,
      );
}

class _DesignCard extends StatelessWidget {
  final String name, hint;
  final bool selected;
  final VoidCallback onTap;
  final Widget picture;
  const _DesignCard({required this.name, required this.hint, required this.selected, required this.onTap, required this.picture});
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        label: tr(name),
        child: Material(
          color: Colors.white,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: selected ? brandSecondary : const Color(0xFFDCE4EC), width: selected ? 2.5 : 1)),
          child: InkWell(
            onTap: onTap,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(
                child: Container(
                  color: const Color(0xFFE6ECF2),
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                  child: ClipRect(child: ExcludeSemantics(child: IgnorePointer(child: picture))),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 8, 9),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(hint, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, height: 1.2, color: inkSoft)),
                    ]),
                  ),
                  if (selected) const Icon(Icons.check_circle, color: brandSecondary, size: 22),
                ]),
              ),
            ]),
          ),
        ),
      );
}

/// A small drawing of each invoice design. "See it big" shows the real page.
class _InvoiceSketch extends StatelessWidget {
  final String id, shop;
  final Color c;
  const _InvoiceSketch(this.id, this.shop, this.c);

  Widget _bar(double w, {double h = 5, Color color = const Color(0xFFB9C4D0)}) => Container(width: w, height: h, margin: const EdgeInsets.symmetric(vertical: 2.5), color: color);

  @override
  Widget build(BuildContext context) {
    final modern = id == 'modern', side = id == 'side', elegant = id == 'elegant', simple = id == 'simple';
    final on = modern ? Colors.white : c;
    final name = Text(elegant ? shop.toUpperCase() : shop,
        maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: on, fontSize: 15, letterSpacing: elegant ? 2.5 : 0, fontWeight: elegant ? FontWeight.w500 : FontWeight.w800));
    final title = Text('INVOICE', style: TextStyle(color: on, fontSize: elegant ? 11 : 16, letterSpacing: elegant ? 3 : 0.5, fontWeight: elegant ? FontWeight.w500 : FontWeight.w800));
    final top = Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [name, _bar(86, color: on.withValues(alpha: 0.45)), _bar(62, color: on.withValues(alpha: 0.45))])),
      const SizedBox(width: 8),
      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [title, _bar(44, color: on.withValues(alpha: 0.45))]),
    ]);
    final headBg = switch (id) { 'modern' => brandSecondary, 'classic' => c, 'side' => c.withValues(alpha: 0.14), _ => null };
    final headInk = modern || id == 'classic' ? Colors.white : c;
    Widget cells(Widget Function(double) b) => Row(children: [b(110), const Spacer(), b(22), const SizedBox(width: 16), b(44)]);
    return MediaQuery.withNoTextScaling(
      child: Container(
        width: 300,
        height: 390,
        color: Colors.white,
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (side) Container(width: 13, color: c),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (modern) Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(4)), child: top),
                if (elegant) ...[
                  Center(child: name),
                  Center(child: _bar(150)),
                  const SizedBox(height: 6),
                  Container(padding: const EdgeInsets.symmetric(vertical: 5), decoration: BoxDecoration(border: Border.symmetric(horizontal: BorderSide(color: c, width: 0.8))), child: Row(children: [title, const Spacer(), _bar(44)])),
                ],
                if (side) top,
                if (id == 'classic' || simple) ...[top, const SizedBox(height: 8), Container(height: simple ? 1 : 4, color: simple ? Colors.black : brandSecondary)],
                const SizedBox(height: 12),
                Container(
                  padding: side ? const EdgeInsets.all(8) : null,
                  color: side ? c.withValues(alpha: 0.07) : null,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [_bar(40, h: 4), _bar(100, h: 7, color: const Color(0xFF6B7F94)), _bar(76)]),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                  decoration: BoxDecoration(color: headBg, border: headBg == null ? Border(bottom: BorderSide(color: c, width: 1)) : null),
                  child: cells((w) => _bar(w * 0.7, color: headInk)),
                ),
                for (var i = 0; i < 4; i++)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                    decoration: BoxDecoration(
                      color: (modern || id == 'classic') && i.isOdd ? const Color(0xFFF1F4F7) : null,
                      border: modern || id == 'classic' ? null : const Border(bottom: BorderSide(color: Color(0xFFDCE4EC), width: 0.8)),
                    ),
                    child: cells((w) => _bar(w)),
                  ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: Container(
                    width: 130,
                    padding: const EdgeInsets.all(7),
                    color: side ? c : (modern || id == 'classic' ? const Color(0xFFE6F7F5) : null),
                    child: Row(children: [_bar(34, h: 7, color: side ? Colors.white : c), const Spacer(), _bar(54, h: 7, color: side ? Colors.white : c)]),
                  ),
                ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
