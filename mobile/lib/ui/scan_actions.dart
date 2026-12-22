import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'invoices_screen.dart';
import 'photos.dart';
import 'products_screen.dart';
import 'scan_screen.dart';
import 'sell_screen.dart';

/// The item with this barcode. If it is new, offers to add it, with the barcode already filled in.
/// Returns null when there is no such item and it was not added.
Future<Product?> findOrAddItem(BuildContext context, AppState app, String code) async {
  final p = await app.repo.productByBarcode(code);
  if (p != null || !context.mounted) return p;
  if (!app.isManager) {
    toast(context, 'This item is not in your list. Ask the owner to add it.', error: true);
    return null;
  }
  if (!await confirm(context, 'This item is new', 'It is not in your items yet. Add it now? You only do this once.', ok: 'Add item') || !context.mounted) return null;
  return Navigator.push<Product>(context, MaterialPageRoute(builder: (_) => ProductForm(barcode: code)));
}

/// Scans items one after another straight into the current bill.
Future<void> scanToBill(BuildContext context, AppState app) => Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ScanScreen(
          title: 'Scan items to sell',
          onCode: (c, code) async {
            final p = await findOrAddItem(c, app, code);
            if (p == null || !c.mounted) return null;
            if (!p.active || p.isMaterial) {
              toast(c, '${p.name} is not for sale', error: true);
              return null;
            }
            if (!await addToCart(c, app, p)) return null;
            return '${p.name}  ·  ${app.money(p.priceCents)}${p.soldByWeight ? ' per ${p.unit}' : ''}';
          },
        ),
      ),
    );

/// The Scan button in the middle of the bottom bar: scan any item, then choose what to do with it.
Future<void> scanAnything(BuildContext context, AppState app, {required VoidCallback openSell}) async {
  String? done;
  while (true) {
    if (!context.mounted) return;
    final code = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => ScanScreen(title: 'Scan an item', done: done)));
    if (code == null || !context.mounted) return;
    final p = await findOrAddItem(context, app, code);
    if (p == null || !context.mounted) return;
    final stock = (await app.repo.stockLevels())[p.id] ?? 0;
    final photo = await app.repo.productPhoto(p.id);
    if (!context.mounted) return;
    final f = app.features;
    final shop = app.portal == Portal.shop;
    final sellable = p.active && !p.isMaterial;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) {
        Widget row(String id, IconData icon, String title, String hint) => ListTile(
              leading: CircleAvatar(backgroundColor: brandSecondary.withValues(alpha: 0.14), child: Icon(icon, color: brandPrimary)),
              title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(hint),
              onTap: () => Navigator.pop(c, id),
            );
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Row(children: [
                  ProductThumb(photo, size: 64),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(p.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text(
                        [
                          app.money(p.isMaterial ? p.costCents : (shop ? p.priceCents : p.priceFor('wholesale'))),
                          if (f.stock && p.trackStock) '${qtyText(stock, p.unit)} left',
                        ].join('  ·  '),
                        style: const TextStyle(fontSize: 16),
                      ),
                    ]),
                  ),
                ]),
              ),
              if (shop && f.retail && sellable) row('sell', Icons.point_of_sale, 'Sell it', 'Put it on the bill'),
              if (!shop && f.invoices && sellable) row('order', Icons.assignment, f.orders ? 'New order' : 'New invoice', 'Start one with this item'),
              if (app.isManager && f.stock && p.trackStock) row('stock', Icons.add_box, 'Add stock', 'More of this came in'),
              if (app.isManager) row('edit', Icons.edit, 'Change price or details', 'Name, price, photo and more'),
              row('again', Icons.qr_code_scanner, 'Scan another item', 'Leave this one as it is'),
              const SizedBox(height: 8),
            ]),
          ),
        );
      },
    );
    if (choice == null || !context.mounted) return;
    switch (choice) {
      case 'sell':
        if (await addToCart(context, app, p)) openSell();
        return;
      case 'order':
        await Navigator.push(context, MaterialPageRoute(builder: (_) => InvoiceEditor(kind: f.orders ? InvoiceKind.salesOrder : InvoiceKind.invoice, startWith: p)));
        return;
      case 'edit':
        await Navigator.push(context, MaterialPageRoute(builder: (_) => ProductForm(product: p)));
        return;
      case 'stock':
        final v = await askText(context, 'How many came in?', message: '${p.name}: you have ${qtyText(stock, p.unit)} now.', label: 'How many${p.unit == 'each' ? '' : ' (${p.unit})'}', number: true);
        final n = double.tryParse((v ?? '').trim()) ?? 0;
        if (n <= 0) return;
        await app.repo.receiveStock([(product: p, qty: n, costCents: 0)], '', '', app.staff!.id, updateCost: false);
        app.changed();
        done = '${p.name}: now ${qtyText(stock + n, p.unit)}';
      // Then straight back to the camera, for the next box.
    }
  }
}
