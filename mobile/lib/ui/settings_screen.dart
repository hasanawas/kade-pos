import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/industries.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import 'brand.dart';
import 'businesses_screen.dart';
import 'common.dart';
import 'currency_field.dart';
import 'stock_screen.dart';
import 'language.dart';
import 'invoice_settings.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = app.config!;
    void open(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(children: [
        if (app.isOwner) ...[
          ListTile(leading: const Icon(Icons.store), title: const Text('Business, receipts and invoices'), subtitle: Text(c.shopName), onTap: () => open(const BusinessSettings())),
          ListTile(leading: const Icon(Icons.swap_horiz), title: const Text('Your businesses'), subtitle: Text('${app.businesses.length} on this phone · add, switch or delete'), onTap: () => open(const BusinessesScreen(manage: true))),
          ListTile(leading: const Icon(Icons.description), title: const Text('Invoices and other bills'), subtitle: const Text('Bill types, design, numbers, VAT, bank details'), onTap: () => open(const InvoiceSettings())),
          if (app.features.stock)
            ListTile(leading: const Icon(Icons.notifications_active_outlined), title: const Text('Low item warnings'), subtitle: Text(c.planDays > 0 ? 'Warns ${c.planDays} days before items finish' : 'Warns when few are left'), onTap: () => open(const StockAlertSettings())),
          ListTile(leading: const Icon(Icons.tune), title: const Text('Features'), subtitle: Text('${tr(c.line.label)}: switch parts of the app on or off'), onTap: () => open(const FeatureSettings())),
          ListTile(leading: const Icon(Icons.badge), title: const Text('Staff and PIN lock'), subtitle: Text(c.pinLock ? 'PIN needed to open the app' : 'App opens without a PIN'), onTap: () => open(const StaffSettings())),
          ListTile(leading: const Icon(Icons.backup), title: const Text('Backup'), subtitle: Text(c.lastBackupAt.isEmpty ? 'No backup yet: save one to Google Drive or iCloud' : 'Last backup ${uiDate('d MMM, h:mm a').format(DateTime.parse(c.lastBackupAt).toLocal())}'), onTap: () => open(const BackupSettings())),
          ListTile(leading: const Icon(Icons.history), title: const Text('History of changes'), subtitle: const Text('Cancelled bills, returns, item changes'), onTap: () => open(const AuditScreen())),
        ] else
          const ListTile(leading: Icon(Icons.lock), title: Text('Only the owner can change settings')),
        ListTile(leading: const Icon(Icons.translate), title: const Text('Language'), subtitle: Text(appLang.label), onTap: () => chooseLanguage(context)),
        ListTile(leading: const Icon(Icons.info_outline), title: const Text('About Mudalali'), subtitle: const Text(brandCaption), onTap: () => open(const AboutScreen())),
      ]),
    );
  }
}

class BusinessSettings extends StatefulWidget {
  const BusinessSettings({super.key});
  @override
  State<BusinessSettings> createState() => _BusinessSettingsState();
}

class _BusinessSettingsState extends State<BusinessSettings> {
  late final ShopConfig c = ShopConfig.fromJson(context.read<AppState>().config!.toJson());
  late final ctl = {
    'shopName': TextEditingController(text: c.shopName),
    'address': TextEditingController(text: c.address),
    'phone': TextEditingController(text: c.phone),
    'ownerName': TextEditingController(text: c.ownerName),
    'email': TextEditingController(text: c.email),
    'taxNo': TextEditingController(text: c.taxNo),
    'receiptHeader': TextEditingController(text: c.receiptHeader),
    'receiptFooter': TextEditingController(text: c.receiptFooter),
    'billPrefix': TextEditingController(text: c.billPrefix),
    'servicePct': TextEditingController(text: c.servicePct == 0 ? '' : '${c.servicePct}'),
    'tableCount': TextEditingController(text: '${c.tableCount}'),
  };

  @override
  Widget build(BuildContext context) {
    final app = context.read<AppState>();
    Widget f(String k, String label, {TextInputType? kb, int lines = 1}) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(controller: ctl[k], keyboardType: kb, maxLines: lines, minLines: 1, decoration: InputDecoration(labelText: tr(label))),
        );
    Widget head(String t) => Padding(padding: const EdgeInsets.only(top: 8, bottom: 10), child: Text(t, style: Theme.of(context).textTheme.titleMedium));
    return Scaffold(
      appBar: AppBar(title: const Text('Business details')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        head('Business'),
        const LogoPicker(),
        const SizedBox(height: 12),
        f('shopName', 'Business name'),
        f('ownerName', 'Owner name'),
        f('address', 'Address', lines: 2),
        Row(children: [
          Expanded(child: f('phone', 'Phone', kb: TextInputType.phone)),
          const SizedBox(width: 12),
          Expanded(child: f('email', 'Email', kb: TextInputType.emailAddress)),
        ]),
        f('taxNo', 'VAT / BR number'),
        CurrencyField(country: c.country, symbol: c.currency, onChanged: (country, symbol) => c
          ..country = country
          ..currency = symbol),
        const Padding(
          padding: EdgeInsets.fromLTRB(4, 6, 4, 8),
          child: Text('This changes the sign on every price and bill. It does not convert the amounts.', style: TextStyle(color: Colors.grey, fontSize: 13)),
        ),
        head('Receipts'),
        f('receiptHeader', 'Extra line at the top of receipts'),
        f('receiptFooter', 'Message at the bottom of receipts'),
        f('billPrefix', 'Bill number letter'),
        if (c.features.tables)
          Row(children: [
            Expanded(child: f('tableCount', 'Number of tables', kb: TextInputType.number)),
            const SizedBox(width: 12),
            Expanded(child: f('servicePct', 'Service charge %', kb: const TextInputType.numberWithOptions(decimal: true))),
          ]),
        const SizedBox(height: 8),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
          onPressed: () async {
            if (ctl['shopName']!.text.trim().isEmpty) return toast(context, 'Enter the business name', error: true);
            if (c.currency.isEmpty) return toast(context, 'Enter the currency symbol', error: true);
            c
              ..ownerName = ctl['ownerName']!.text.trim()
              ..email = ctl['email']!.text.trim()
              ..taxNo = ctl['taxNo']!.text.trim()
              ..shopName = ctl['shopName']!.text.trim()
              ..address = ctl['address']!.text.trim()
              ..phone = ctl['phone']!.text.trim()
              ..receiptHeader = ctl['receiptHeader']!.text.trim()
              ..receiptFooter = ctl['receiptFooter']!.text.trim()
              ..billPrefix = ctl['billPrefix']!.text.trim().isEmpty ? 'A' : ctl['billPrefix']!.text.trim().toUpperCase()
              ..tableCount = int.tryParse(ctl['tableCount']!.text) ?? c.tableCount
              ..servicePct = double.tryParse(ctl['servicePct']!.text) ?? 0;
            // Keep the counters that sales and invoices have moved on since this screen opened.
            final now = (await app.repo.config())!;
            c.keepCountersFrom(now);
            await app.saveConfig(c);
            if (context.mounted) Navigator.pop(context);
          },
          child: const Text('Save'),
        ),
      ]),
    );
  }
}

class FeatureSettings extends StatelessWidget {
  const FeatureSettings({super.key});
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = app.config!;
    final f = c.features;
    Future<void> set(void Function() change) async {
      change();
      final now = (await app.repo.config())!;
      c.keepCountersFrom(now);
      await app.saveConfig(c);
    }

    Widget sw(String title, String sub, bool v, void Function(bool) on) =>
        SwitchListTile(title: Text(title), subtitle: Text(sub), value: v, onChanged: (x) => set(() => on(x)));
    return Scaffold(
      appBar: AppBar(title: const Text('Features')),
      body: ListView(children: [
        ListTile(
          title: const Text('What you do'),
          subtitle: Text(switch (c.role) {
            BusinessRole.shop => 'Bills for your customers',
            BusinessRole.supplier => 'Orders from shops, delivery and money to collect',
            BusinessRole.both => 'Both: change between them at the top of Home',
            BusinessRole.home => 'Orders, bills and profit for things you make',
          }),
          trailing: DropdownButton<BusinessRole>(
            value: c.role,
            items: [for (final r in {BusinessRole.shop, BusinessRole.supplier, BusinessRole.both, c.role}) DropdownMenuItem(value: r, child: Text(r.short))],
            onChanged: (r) => r == null || r == c.role
                ? null
                : set(() {
                    if (r == BusinessRole.home) {
                      c.type = BusinessType.home;
                      c.features = Features.preset(c.type);
                    } else if (r == BusinessRole.supplier && c.type != BusinessType.manufacturer) {
                      c.type = BusinessType.manufacturer;
                      c.features = Features.preset(c.type);
                    } else if (c.type == BusinessType.home || (r == BusinessRole.shop && c.type == BusinessType.manufacturer)) {
                      c.type = BusinessType.retail;
                      c.features = Features.preset(c.type);
                    }
                    c.features.applyRole(r);
                    if (r != BusinessRole.both && r != BusinessRole.home) c.lastPortal = r == BusinessRole.shop ? Portal.shop : Portal.supplier;
                  }),
          ),
        ),
        ListTile(
          title: const Text('Business type'),
          subtitle: const Text('Changing it resets the switches below to suit that business.'),
          trailing: DropdownButton<Industry>(
            value: c.line,
            items: [for (final i in {...industriesFor(c.role), c.line}) DropdownMenuItem(value: i, child: Text(i.label))],
            onChanged: (i) => i == null || i == c.line
                ? null
                : set(() {
                    // Someone working from home who picks a shop becomes a shop. Everyone else keeps what they do.
                    final role = i.type == BusinessType.home ? BusinessRole.home : (c.role == BusinessRole.home ? BusinessRole.shop : c.role);
                    c.type = i.type;
                    c.industry = i.id;
                    c.features = Features.preset(i.type)..applyRole(role);
                    if (!i.makes) c.features.production = false;
                    if (i.type == BusinessType.restaurant && c.tableCount == 0) c.tableCount = 10;
                  }),
          ),
        ),
        ListTile(
          title: const Text('What you call the things you sell'),
          subtitle: Text(c.itemsWord),
          trailing: const Icon(Icons.edit_outlined),
          onTap: () async {
            final v = await askText(context, 'What you call the things you sell', label: 'Name', initial: c.itemsName, hint: 'e.g. Menu, Services, Cakes, Classes');
            if (v != null) await set(() => c.itemsName = v.trim());
          },
        ),
        const Divider(),
        sw('Shop counter', 'Make bills at the counter: type prices, tap items or scan', f.retail, (v) => f.retail = v),
        sw('Prices for shops', 'A second price for shops, and routes', f.wholesale, (v) => f.wholesale = v),
        sw('Orders', 'Take orders with a date, deliver, then make the invoice', f.orders, (v) => f.orders = v),
        sw('Make products', 'What each thing is made of, and what it costs you', f.production, (v) => f.production = v),
        sw('Barcode scanning', 'Scan with the camera or a Bluetooth scanner', f.barcode, (v) => f.barcode = v),
        sw('Menu buttons', 'Tap items on a grid instead of scanning', f.menuGrid, (v) => f.menuGrid = v),
        sw('Items left', 'Count your items and warn when few are left', f.stock, (v) => f.stock = v),
        sw('Credit book', 'Customers who pay later', f.credit, (v) => f.credit = v),
        sw('Discounts', 'Item and bill discounts', f.discounts, (v) => f.discounts = v),
        sw('Tables and open orders', 'For hotels, restaurants and cafés', f.tables, (v) {
          f.tables = v;
          if (v && c.tableCount == 0) c.tableCount = 10;
        }),
        sw('Send to kitchen', 'Print or show new orders for the kitchen', f.kitchenTickets, (v) => f.kitchenTickets = v),
        sw('Cash drawer', 'Count the cash when you open and close', f.shifts, (v) => f.shifts = v),
        sw('Sinhala / Tamil names', 'Second name on items and receipts', f.localNames, (v) => f.localNames = v),
        sw('Invoices and other bills', 'Invoices, quotations, receipts, delivery notes and more', f.invoices, (v) => f.invoices = v),
        sw('Expenses', 'Rent, electricity, salaries', f.expenses, (v) => f.expenses = v),
        sw('Suppliers', 'Supplier list, deliveries and payments', f.suppliers, (v) => f.suppliers = v),
        const Divider(),
        SwitchListTile(
          title: const Text('Manager PIN to cancel bills, take returns or give big discounts'),
          subtitle: const Text('Only used when the PIN lock is on (Settings > Staff)'),
          value: c.managerApproval,
          onChanged: (v) => set(() => c.managerApproval = v),
        ),
      ]),
    );
  }
}

class StaffSettings extends StatelessWidget {
  const StaffSettings({super.key});
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: const Text('Staff and PIN lock')),
      floatingActionButton: FloatingActionButton(onPressed: () => edit(context, app, null), child: const Icon(Icons.person_add)),
      body: FutureBuilder<List<Staff>>(
        key: ValueKey(app.rev),
        future: app.repo.staff(),
        builder: (_, snap) => ListView(children: [
          SwitchListTile(
            title: const Text('Lock the app with PINs'),
            subtitle: const Text('Off: the app opens straight away. On: everyone enters their own PIN, and bills show who made them.'),
            value: app.config!.pinLock,
            onChanged: (v) => setPinLock(context, app, v),
          ),
          const Divider(),
          for (final s in snap.data ?? <Staff>[])
            ListTile(
              leading: Icon(s.active ? Icons.person : Icons.person_off),
              title: Text(s.name),
              subtitle: Text('${s.role.label} · discounts up to ${s.maxDiscountPct.toStringAsFixed(0)}%${s.active ? '' : ' · disabled'}'),
              onTap: () => edit(context, app, s),
            ),
        ]),
      ),
    );
  }

  Future<void> setPinLock(BuildContext context, AppState app, bool on) async {
    final c = app.config!;
    if (on) {
      final pin = await askText(context, 'Your owner PIN', number: true, label: '4 to 6 digits',
          message: 'You will enter this PIN to open the app. Give staff their own PINs below.');
      if (pin == null) return;
      if (!RegExp(r'^\d{4,6}$').hasMatch(pin.trim())) {
        if (context.mounted) toast(context, 'The PIN must be 4 to 6 digits', error: true);
        return;
      }
      final me = app.staff!;
      try {
        await app.repo.saveStaff(id: me.id, name: me.name, role: me.role, pin: pin.trim(), active: true, maxDiscountPct: me.maxDiscountPct);
      } catch (e) {
        if (context.mounted) toast(context, e.toString(), error: true);
        return;
      }
    }
    final now = (await app.repo.config())!;
    c
      ..pinLock = on
      ..keepCountersFrom(now);
    await app.saveConfig(c);
    if (context.mounted) toast(context, on ? 'PIN lock is on' : 'PIN lock is off');
  }

  Future<void> edit(BuildContext context, AppState app, Staff? s) async {
    final name = TextEditingController(text: s?.name);
    final pin = TextEditingController();
    final max = TextEditingController(text: '${s?.maxDiscountPct.toStringAsFixed(0) ?? 5}');
    var role = s?.role ?? Role.cashier;
    var active = s?.active ?? true;
    await showDialog(
      context: context,
      builder: (d) => StatefulBuilder(builder: (d, set) => AlertDialog(
            title: Text(s == null ? 'Add staff' : 'Edit ${s.name}'),
            content: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextField(controller: name, decoration: InputDecoration(labelText: tr('Name'))),
                const SizedBox(height: 12),
                DropdownButtonFormField<Role>(
                  initialValue: role,
                  decoration: InputDecoration(labelText: tr('Role')),
                  items: [for (final r in Role.values) DropdownMenuItem(value: r, child: Text(r.label))],
                  onChanged: (r) => set(() => role = r!),
                ),
                const SizedBox(height: 12),
                TextField(controller: pin, keyboardType: TextInputType.number, inputFormatters: digitsOnly, maxLength: 6, decoration: InputDecoration(labelText: s == null ? tr('PIN, 4 to 6 digits (only for the PIN lock)') : tr('New PIN (leave empty to keep)'))),
                TextField(controller: max, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: tr('Largest discount without a manager (%)'))),
                SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Can log in'), value: active, onChanged: (v) => set(() => active = v)),
              ]),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
              FilledButton(
                onPressed: () async {
                  if (name.text.trim().isEmpty) return toast(d, 'Enter a name', error: true);
                  if (pin.text.isNotEmpty && pin.text.length < 4) return toast(d, 'PIN must be 4 to 6 digits', error: true);
                  try {
                    await app.repo.saveStaff(id: s?.id, name: name.text.trim(), role: role, pin: pin.text, active: active, maxDiscountPct: double.tryParse(max.text) ?? 0);
                    app.changed();
                    if (d.mounted) Navigator.pop(d);
                  } catch (e) {
                    if (d.mounted) toast(d, e.toString(), error: true);
                  }
                },
                child: const Text('Save'),
              ),
            ],
          )),
    );
  }
}

class BackupSettings extends StatelessWidget {
  const BackupSettings({super.key});
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: const Text('Backup')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (app.cloudAvailable) ...[const GoogleSyncCard(), const SizedBox(height: 24), Text('Or save a backup file yourself', style: Theme.of(context).textTheme.titleMedium), const SizedBox(height: 8)],
        Text('Everything for ${app.config!.shopName} is stored only on this phone. If the phone is lost, broken or reset, the data is gone.\n\n'
            'Tap the button below and pick Google Drive (your Gmail account), iCloud Drive, email or WhatsApp to yourself. '
            'Do it every day, or at least once a week. Each business has its own backup.'),
        if (app.config!.lastBackupAt.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text('Last backup: ${uiDate('d MMM yyyy, h:mm a').format(DateTime.parse(app.config!.lastBackupAt).toLocal())}', style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
        const SizedBox(height: 20),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          icon: const Icon(Icons.upload_file),
          label: const Text('Back up to Google Drive or iCloud'),
          onPressed: () async {
            final json = await app.repo.exportBackup();
            final name = 'mudalali-backup-${DateFormat('yyyy-MM-dd-HHmm').format(DateTime.now())}.json';
            final r = await SharePlus.instance.share(ShareParams(files: [XFile.fromData(utf8.encode(json), name: name, mimeType: 'application/json')], fileNameOverrides: [name], subject: 'Mudalali backup · ${app.config!.shopName}'));
            if (r.status != ShareResultStatus.dismissed) await app.markBackedUp();
          },
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          icon: const Icon(Icons.restore),
          label: const Text('Get data back from a backup'),
          onPressed: () async {
            final picked = await FilePicker.pickFile();
            if (picked == null) return;
            final bytes = await picked.readAsBytes();
            if (!context.mounted) return;
            if (!await confirm(context, 'Replace all data?', 'Everything on this phone will be replaced by the backup.', ok: 'Get data back', danger: true)) return;
            try {
              await app.repo.importBackup(utf8.decode(bytes));
              await app.reopen();
              if (context.mounted) Navigator.popUntil(context, (r) => r.isFirst);
            } catch (e) {
              if (context.mounted) toast(context, e.toString(), error: true);
            }
          },
        ),
        const SizedBox(height: 40),
        TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: Colors.red.shade700),
          icon: const Icon(Icons.delete_forever),
          label: const Text('Delete this business'),
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BusinessesScreen(manage: true))),
        ),
      ]),
    );
  }
}

/// Automatic backup of every business to the user's own Google Drive.
class GoogleSyncCard extends StatelessWidget {
  const GoogleSyncCard({super.key});
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final on = app.cloudEmail != null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(on ? Icons.cloud_done : Icons.cloud_outlined, color: on ? brandSecondary : brandPrimary, size: 28),
            const SizedBox(width: 10),
            const Expanded(child: Text('Automatic backup to Google', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: brandPrimary))),
          ]),
          const SizedBox(height: 8),
          if (!on) ...[
            const Text('Sign in once with your Google (Gmail) account. Every business is then saved to your own Google Drive '
                'a few seconds after each change. On a new phone, sign in with the same account and everything comes back.'),
            const SizedBox(height: 12),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              icon: const Icon(Icons.login),
              label: const Text('Sign in with Google'),
              onPressed: () async {
                try {
                  final n = await app.connectCloud();
                  if (context.mounted) toast(context, n == 0 ? 'Backing up to ${app.cloudEmail}' : '$n business${n == 1 ? '' : 'es'} brought back from ${app.cloudEmail}');
                } catch (e) {
                  if (context.mounted) toast(context, e.toString(), error: true);
                }
              },
            ),
          ] else ...[
            Text('Saving to ${app.cloudEmail}', style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text(app.syncing
                ? 'Saving now…'
                : app.syncError != null
                    ? 'Last try failed: ${app.syncError}. It will try again after the next change.'
                    : app.cloudSyncedAt == null
                        ? 'Not saved yet'
                        : 'Last saved ${uiDate('d MMM, h:mm a').format(app.cloudSyncedAt!.toLocal())}',
                style: TextStyle(color: app.syncError != null ? Colors.red.shade700 : Colors.black54)),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: FilledButton.icon(
                  icon: const Icon(Icons.sync),
                  label: const Text('Save now'),
                  onPressed: app.syncing ? null : app.syncNow,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  child: const Text('Sign out'),
                  onPressed: () async {
                    if (await confirm(context, 'Stop automatic backup?', 'Your data stays on this phone and the copy in Google Drive is kept. New changes will not be saved there.', ok: 'Sign out')) {
                      await app.disconnectCloud();
                    }
                  },
                ),
              ),
            ]),
          ],
        ]),
      ),
    );
  }
}

/// Pick a logo from the phone's files or photos, for invoices.
class LogoPicker extends StatefulWidget {
  const LogoPicker({super.key});
  @override
  State<LogoPicker> createState() => _LogoPickerState();
}

class _LogoPickerState extends State<LogoPicker> {
  @override
  Widget build(BuildContext context) {
    final app = context.read<AppState>();
    return FutureBuilder(
      future: app.repo.logo(),
      builder: (_, snap) => Row(children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(border: Border.all(color: Colors.grey.shade300), borderRadius: BorderRadius.circular(8)),
          child: snap.data == null ? const Icon(Icons.image_outlined, color: Colors.grey) : Image.memory(snap.data!, fit: BoxFit.contain),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Wrap(spacing: 8, children: [
            OutlinedButton(
              onPressed: () async {
                final f = await FilePicker.pickFile(type: FileType.image);
                if (f == null) return;
                final bytes = await f.readAsBytes();
                if (bytes.length > 1500000) {
                  if (context.mounted) toast(context, 'That picture is too big. Pick one under 1.5 MB.', error: true);
                  return;
                }
                await app.setLogo(bytes);
                setState(() {});
              },
              child: Text(snap.data == null ? 'Add logo' : 'Change logo'),
            ),
            if (snap.data != null)
              TextButton(onPressed: () async {
                await app.setLogo(null);
                setState(() {});
              }, child: const Text('Remove')),
          ]),
        ),
      ]),
    );
  }
}

class AuditScreen extends StatelessWidget {
  const AuditScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final app = context.read<AppState>();
    return Scaffold(
      appBar: AppBar(title: const Text('Audit log')),
      body: FutureBuilder(
        future: Future.wait([app.repo.auditLog(), app.repo.staff()]),
        builder: (_, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final rows = snap.data![0] as List<Map<String, Object?>>;
          final staff = {for (final s in snap.data![1] as List<Staff>) s.id: s.name};
          if (rows.isEmpty) return const EmptyState(Icons.history, 'Nothing yet');
          return ListView(children: [
            for (final r in rows)
              ListTile(
                dense: true,
                title: Text('${(r['action'] as String).replaceAll('_', ' ')} · ${r['detail']}'),
                subtitle: Text('${uiDate('d MMM HH:mm').format(DateTime.parse(r['created_at'] as String).toLocal())} · ${staff[r['staff_id']] ?? ''}${r['approved_by'] == null ? '' : ' · approved by ${staff[r['approved_by']] ?? ''}'}'),
              ),
          ]);
        },
      ),
    );
  }
}
