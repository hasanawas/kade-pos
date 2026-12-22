import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/businesses.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'setup_screen.dart';

/// All businesses on this phone. Each one has its own items, bills, staff and PINs.
class BusinessesScreen extends StatelessWidget {
  /// Owners may delete businesses; from the lock screen you can only switch or add.
  final bool manage;
  const BusinessesScreen({super.key, this.manage = false});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    Future<void> open(BusinessEntry b) async {
      Navigator.popUntil(context, (r) => r.isFirst);
      if (b.id != app.business?.id) await app.openBusiness(b);
    }

    Future<void> delete(BusinessEntry b) async {
      final named = await showDialog<bool>(context: context, builder: (_) => _DeleteDialog(name: b.name));
      if (named != true || !context.mounted) return;
      if (!await confirm(context, 'Are you sure?', '${b.name} and everything in it will be gone from this phone. This cannot be undone.', ok: 'Yes, delete', danger: true)) return;
      final current = b.id == app.business?.id;
      if (current && context.mounted) Navigator.popUntil(context, (r) => r.isFirst);
      await app.deleteBusiness(b);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Your businesses')),
      body: ListView(children: [
        for (final b in app.businesses)
          ListTile(
            leading: CircleAvatar(
              backgroundColor: brandPrimary.withValues(alpha: 0.1),
              child: Icon(businessIcon(b.type), color: brandPrimary),
            ),
            title: Text(b.name, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(b.type.label),
            selected: b.id == app.business?.id,
            onTap: () => open(b),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              if (b.id == app.business?.id) const Chip(label: Text('Open now'), visualDensity: VisualDensity.compact),
              if (manage)
                IconButton(tooltip: 'Delete', icon: const Icon(Icons.delete_outline), onPressed: () => delete(b)),
            ]),
          ),
        const Divider(),
        ListTile(
          leading: const CircleAvatar(child: Icon(Icons.add)),
          title: const Text('Add a business'),
          subtitle: const Text('Another shop, branch or a different kind of business'),
          onTap: () {
            Navigator.popUntil(context, (r) => r.isFirst);
            app.startAddingBusiness(true);
          },
        ),
      ]),
    );
  }
}

/// First step of deleting: the name must be in the box. Copy name puts it there.
class _DeleteDialog extends StatefulWidget {
  final String name;
  const _DeleteDialog({required this.name});
  @override
  State<_DeleteDialog> createState() => _DeleteDialogState();
}

class _DeleteDialogState extends State<_DeleteDialog> {
  final _ctl = TextEditingController();
  bool _copied = false;

  bool get _matches => _ctl.text.trim().toLowerCase() == widget.name.trim().toLowerCase();

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  void _copy() {
    // The box is filled even if the browser refuses the clipboard.
    Clipboard.setData(ClipboardData(text: widget.name)).catchError((_) {});
    setState(() {
      _ctl.text = widget.name;
      _copied = true;
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text('Delete ${widget.name}?'),
        scrollable: true,
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('All of its items, bills, invoices and staff will be deleted from this phone. Make a backup first.'),
          const SizedBox(height: 16),
          const Text('To delete it, copy or type its name:'),
          const SizedBox(height: 4),
          Row(children: [
            Expanded(child: Text(widget.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
            TextButton.icon(
              onPressed: _copy,
              icon: Icon(_copied ? Icons.check : Icons.copy, size: 18),
              label: Text(_copied ? 'Copied' : 'Copy name'),
            ),
          ]),
          const SizedBox(height: 4),
          TextField(
            controller: _ctl,
            decoration: const InputDecoration(hintText: 'Business name'),
            onChanged: (_) => setState(() {}),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: _matches ? () => Navigator.pop(context, true) : null,
            child: const Text('Delete'),
          ),
        ],
      );
}
