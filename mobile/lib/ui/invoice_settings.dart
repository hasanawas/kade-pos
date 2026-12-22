import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'invoice_pdf.dart';
import 'settings_screen.dart';

const _colors = [0xFF15304B, 0xFF14B8A6, 0xFF3B82F6, 0xFF111827, 0xFF166534, 0xFF7F1D1D, 0xFF6D28D9, 0xFFC2410C];

/// Which documents the business uses, how they look and how they are numbered.
class InvoiceSettings extends StatefulWidget {
  const InvoiceSettings({super.key});
  @override
  State<InvoiceSettings> createState() => _InvoiceSettingsState();
}

class _InvoiceSettingsState extends State<InvoiceSettings> {
  late final ShopConfig c = ShopConfig.fromJson(context.read<AppState>().config!.toJson());
  late final tax = TextEditingController(text: c.taxPct == 0 ? '' : '${c.taxPct}');
  late final days = TextEditingController(text: '${c.dueDays}');
  late final bank = TextEditingController(text: c.bankDetails);
  late final terms = TextEditingController(text: c.invoiceTerms);
  late final footer = TextEditingController(text: c.style.footer);
  late final prefixes = {for (final k in InvoiceKind.values) k: TextEditingController(text: c.prefixFor(k))};
  late final notes = {for (final k in InvoiceKind.values) k: TextEditingController(text: c.docNotes[k.name] ?? '')};

  void apply() {
    c
      ..taxPct = double.tryParse(tax.text.trim()) ?? 0
      ..dueDays = int.tryParse(days.text.trim()) ?? 14
      ..bankDetails = bank.text.trim()
      ..invoiceTerms = terms.text.trim();
    c.style.footer = footer.text.trim();
    for (final k in InvoiceKind.values) {
      final p = prefixes[k]!.text.trim();
      switch (k) {
        case InvoiceKind.invoice:
          c.invoicePrefix = p;
        case InvoiceKind.quotation:
          c.quotePrefix = p;
        default:
          c.docPrefixes[k.name] = p;
      }
      final n = notes[k]!.text.trim();
      if (n.isEmpty) {
        c.docNotes.remove(k.name);
      } else {
        c.docNotes[k.name] = n;
      }
    }
  }

  Future<void> save(AppState app) async {
    apply();
    c.keepCountersFrom((await app.repo.config())!);
    await app.saveConfig(c);
    if (mounted) {
      toast(context, 'Saved');
      Navigator.pop(context);
    }
  }

  Future<void> preview(AppState app) async {
    apply();
    final lines = [
      InvoiceLine(description: 'Sample item one', qty: 2, unitPriceCents: 125000),
      InvoiceLine(description: 'Sample service', qty: 1, unitPriceCents: 350000, discountCents: 25000),
      InvoiceLine(description: 'Delivery', qty: 1, unitPriceCents: 50000),
    ];
    final sub = lines.fold<int>(0, (s, l) => s + l.totalCents);
    final taxCents = (sub * c.taxPct / 100).round();
    final now = DateTime.now();
    final d = InvoiceDoc(
      kind: InvoiceKind.invoice, number: '${c.invoicePrefix}0001', date: now, dueDate: DateTime(now.year, now.month, now.day + c.dueDays),
      customerName: 'Sample Customer', customerPhone: '077 123 4567', customerAddress: 'No. 1, Main Street, Colombo',
      lines: lines, subtotalCents: sub, taxCents: taxCents, taxPct: c.taxPct, totalCents: sub + taxCents, paidCents: 100000,
      notes: c.docNotes['invoice'] ?? '',
      payments: [(label: 'Cash', cents: 100000, at: now)],
    );
    final bytes = await invoicePdf(c, d, logo: await app.repo.logo());
    if (!mounted) return;
    await Navigator.push(context, MaterialPageRoute(builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Preview')),
          body: PdfPreview(build: (_) async => bytes, canChangeOrientation: false, canChangePageFormat: false, canDebug: false, allowPrinting: false, allowSharing: false),
        )));
  }

  @override
  Widget build(BuildContext context) {
    final app = context.read<AppState>();
    final st = c.style;
    final text = Theme.of(context).textTheme;
    Widget head(String t, [String? sub]) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t, style: text.titleMedium),
            if (sub != null) Text(sub, style: const TextStyle(color: Colors.grey)),
          ]),
        );
    Widget sw(String t, bool v, void Function(bool) on, [String? sub]) =>
        SwitchListTile(dense: true, title: Text(t), subtitle: sub == null ? null : Text(sub), value: v, onChanged: (x) => setState(() => on(x)));
    Widget field(TextEditingController ctl, String label, {int lines = 1, TextInputType? kb}) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
          child: TextField(controller: ctl, maxLines: lines, minLines: 1, keyboardType: kb, decoration: InputDecoration(labelText: label)),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('Invoices and other bills'), actions: [
        TextButton(onPressed: () => preview(app), style: TextButton.styleFrom(foregroundColor: Colors.white), child: const Text('Preview')),
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton(style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)), onPressed: () => save(app), child: const Text('Save')),
        ),
      ),
      body: ListView(children: [
        head('Documents you use', 'Only these show up when you tap "New"'),
        for (final k in InvoiceKind.values)
          CheckboxListTile(
            dense: true,
            title: Text(k.label),
            subtitle: Text(k.hint),
            value: k == InvoiceKind.invoice || c.enabledDocs.contains(k.name),
            onChanged: k == InvoiceKind.invoice
                ? null
                : (v) => setState(() => v == true ? c.enabledDocs.add(k.name) : c.enabledDocs.remove(k.name)),
          ),

        head('Design'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'modern', label: Text('Modern'), icon: Icon(Icons.view_agenda)),
              ButtonSegment(value: 'classic', label: Text('Classic'), icon: Icon(Icons.article)),
              ButtonSegment(value: 'simple', label: Text('Simple'), icon: Icon(Icons.notes)),
            ],
            selected: {st.template},
            onSelectionChanged: (s) => setState(() => st.template = s.first),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Text(switch (st.template) {
            'modern' => 'Coloured header band with your logo. Looks great on WhatsApp.',
            'classic' => 'White page with a coloured title and table.',
            _ => 'Black and white. Best for cheap printers and photocopies.',
          }, style: const TextStyle(color: Colors.grey)),
        ),
        if (st.template != 'simple')
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Wrap(spacing: 10, runSpacing: 10, children: [
              for (final col in _colors)
                GestureDetector(
                  onTap: () => setState(() => st.color = col),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: Color(col),
                      shape: BoxShape.circle,
                      border: Border.all(color: st.color == col ? brandSecondary : Colors.white, width: 3),
                      boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 2)],
                    ),
                    child: st.color == col ? const Icon(Icons.check, color: Colors.white, size: 18) : null,
                  ),
                ),
            ]),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Row(children: [
            const Text('Paper'),
            const SizedBox(width: 12),
            for (final p in const [('a4', 'A4'), ('a5', 'A5'), ('letter', 'Letter')])
              Padding(padding: const EdgeInsets.only(right: 6), child: ChoiceChip(label: Text(p.$2), selected: st.paper == p.$1, onSelected: (_) => setState(() => st.paper = p.$1))),
          ]),
        ),
        const Padding(padding: EdgeInsets.fromLTRB(16, 8, 16, 0), child: LogoPicker()),
        sw('Show logo', st.showLogo, (v) => st.showLogo = v),
        sw('Show VAT / BR number', st.showTaxNo, (v) => st.showTaxNo = v),
        sw('Number the lines', st.showItemNo, (v) => st.showItemNo = v),
        sw('Discount column', st.showDiscount, (v) => st.showDiscount = v),
        sw('Bank details', st.showBank, (v) => st.showBank = v),
        sw('Terms', st.showTerms, (v) => st.showTerms = v),
        sw('Signature line', st.showSignature, (v) => st.showSignature = v),
        sw('Product photos', st.showPhotos, (v) => st.showPhotos = v, 'A small picture next to each item that has a photo'),
        sw('Payment QR code', st.showQr, (v) => st.showQr = v, 'A QR code with the amount and your bank details'),
        field(footer, 'Thank-you line at the bottom'),

        head('Money'),
        Row(children: [
          Expanded(child: field(tax, 'Default VAT / tax %', kb: const TextInputType.numberWithOptions(decimal: true))),
          Expanded(child: field(days, 'Days to pay an invoice', kb: TextInputType.number)),
        ]),
        field(bank, 'Bank details (bank, branch, account name and number)', lines: 4),
        field(terms, 'Terms and conditions', lines: 4),

        head('Numbering', 'Each type has its own number series, e.g. INV-0001'),
        for (final k in c.docKinds) field(prefixes[k]!, '${k.label} prefix'),

        head('Default notes', 'Printed on every new document of that type. You can change it on each one.'),
        for (final k in c.docKinds) field(notes[k]!, k.label, lines: 2),
        const SizedBox(height: 24),
      ]),
    );
  }
}
