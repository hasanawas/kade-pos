import 'package:provider/provider.dart';

import '../data/industries.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'dashboard.dart';
import 'ui.dart';

/// The costs that come every month, already named for this kind of business. The owner types the amounts;
/// they come off the profit of that month.
class MonthlyCostsScreen extends StatefulWidget {
  final DateTime month;
  const MonthlyCostsScreen({super.key, required this.month});
  @override
  State<MonthlyCostsScreen> createState() => _MonthlyCostsScreenState();
}

class _MonthlyCostsScreenState extends State<MonthlyCostsScreen> {
  late final app = context.read<AppState>();
  final ctl = <String, TextEditingController>{};
  late List<String> names = [...app.config!.costNames];
  Map<String, int> last = {};
  final removed = <String>{};

  /// What was also typed one by one in Expenses this month, so nothing is counted twice.
  Map<String, int> others = {};
  bool ready = false, busy = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final m = widget.month, repo = app.repo;
    final now = await repo.monthlyCosts(m);
    last = await repo.monthlyCosts(DateTime(m.year, m.month - 1));
    for (final e in await repo.expensesBetween(m, DateTime(m.year, m.month + 1))) {
      if (!e.id.startsWith('monthly:')) others[e.category] = (others[e.category] ?? 0) + e.amountCents;
    }
    for (final n in now.keys) {
      if (!names.contains(n)) names.add(n);
    }
    for (final n in names) {
      ctl[n] = TextEditingController(text: now[n] == null ? '' : fromCents(now[n]!));
    }
    if (mounted) setState(() => ready = true);
  }

  @override
  void dispose() {
    for (final c in ctl.values) {
      c.dispose();
    }
    super.dispose();
  }

  int get total => names.fold(0, (s, n) => s + toCents(ctl[n]!.text));

  Future<void> addName() async {
    final v = (await askText(context, 'Add another cost', label: 'What for', hint: 'e.g. Security'))?.trim() ?? '';
    if (v.isEmpty || !mounted) return;
    if (names.any((n) => n.toLowerCase() == v.toLowerCase())) return toast(context, 'It is already in the list');
    setState(() {
      names.add(v);
      removed.remove(v);
      ctl[v] ??= TextEditingController();
    });
  }

  Future<void> save() async {
    setState(() => busy = true);
    try {
      await app.repo.saveMonthlyCosts(widget.month, {for (final n in names) n: toCents(ctl[n]!.text), for (final n in removed) n: 0}, app.staff!.id);
      final c = app.config!;
      if (names.join('\n') != c.costNames.join('\n')) {
        c.keepCountersFrom((await app.repo.config())!);
        c.monthlyCosts = names;
        await app.saveConfig(c);
      }
      app.changed();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => busy = false);
        toast(context, '$e', error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Monthly costs')),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
              onPressed: ready && !busy ? save : null,
              child: Text(ready && total > 0 ? 'Save ${app.money(total)}' : 'Save'),
            ),
          ),
        ),
        body: !ready
            ? const Center(child: CircularProgressIndicator())
            // Every row stays built, so amounts typed far apart are all kept.
            : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(uiDate('MMMM yyyy').format(widget.month), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: brandPrimary)),
                  const SizedBox(height: 4),
                  const Text('Type what you pay and leave the rest empty. It comes off your profit for this month.', style: TextStyle(color: inkSoft, fontSize: 14.5)),
                  if (last.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48), backgroundColor: Colors.white),
                      onPressed: () => setState(() {
                        for (final e in last.entries) {
                          if (names.contains(e.key) && ctl[e.key]!.text.trim().isEmpty) ctl[e.key]!.text = fromCents(e.value);
                        }
                      }),
                      icon: const Icon(Icons.copy_all),
                      label: const Text('Same as last month'),
                    ),
                  ],
                  const SizedBox(height: 14),
                  FlatCard(
                    margin: EdgeInsets.zero,
                    child: Column(children: [
                      for (final n in names)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 7, 4, 7),
                          child: Row(children: [
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(n, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5)),
                                if (others[n] != null)
                                  Text('Already in expenses: ${amount(others[n]!)}', style: const TextStyle(color: inkAmber, fontSize: 12.5))
                                else if (last[n] != null)
                                  Text('Last month: ${amount(last[n]!)}', style: const TextStyle(color: inkSoft, fontSize: 12.5)),
                              ]),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 128,
                              child: TextField(
                                key: ValueKey('cost-$n'),
                                controller: ctl[n],
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                inputFormatters: moneyInput,
                                textAlign: TextAlign.right,
                                textInputAction: TextInputAction.next,
                                decoration: InputDecoration(hintText: tr('Amount'), contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12)),
                                onChanged: (_) => setState(() {}),
                              ),
                            ),
                            IconButton(
                              tooltip: tr('Remove'),
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.close, size: 18, color: inkSoft),
                              onPressed: () => setState(() {
                                names.remove(n);
                                removed.add(n);
                                ctl[n]!.clear();
                              }),
                            ),
                          ]),
                        ),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48), backgroundColor: Colors.white), onPressed: addName, icon: const Icon(Icons.add), label: const Text('Add another cost')),
                ]),
              ),
      );
}
