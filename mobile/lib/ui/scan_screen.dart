import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'common.dart';

/// Reads barcodes with the phone camera.
/// Without [onCode] it closes after one barcode and returns it.
/// With [onCode] the camera stays open, so many items can be scanned one after another;
/// the text it returns is shown in the list at the bottom.
class ScanScreen extends StatefulWidget {
  final String title;
  final Future<String?> Function(BuildContext context, String code)? onCode;

  /// What was just done with the last item, shown in the list at the bottom.
  final String? done;
  const ScanScreen({super.key, this.title = 'Scan barcode', this.onCode, this.done});
  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final controller = MobileScannerController(detectionSpeed: DetectionSpeed.normal);
  late final messages = <String>[?widget.done];
  bool busy = false;
  String? last;
  DateTime lastSeen = DateTime(0);

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  /// An item held in front of the camera is counted once. Take it away and show it again to count it twice.
  void _seen(String code) {
    final now = DateTime.now();
    final same = code == last && now.difference(lastSeen).inMilliseconds < 1200;
    last = code;
    lastSeen = now;
    if (!same) _use(code);
  }

  Future<void> _use(String code) async {
    if (busy || !mounted) return;
    busy = true;
    HapticFeedback.mediumImpact();
    if (widget.onCode == null) return Navigator.pop(context, code);
    try {
      final m = await widget.onCode!(context, code);
      if (m != null && mounted) setState(() => messages.insert(0, m));
    } finally {
      lastSeen = DateTime.now();
      busy = false;
    }
  }

  Future<void> _type() async {
    final v = await askText(context, 'Type the barcode', label: 'Number under the bars', keyboard: TextInputType.number);
    if (v != null && v.trim().isNotEmpty) await _use(v.trim());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title), actions: [
        IconButton(tooltip: 'Light', onPressed: () => controller.toggleTorch(), icon: const Icon(Icons.flashlight_on)),
      ]),
      body: Column(children: [
        Expanded(
          child: Stack(fit: StackFit.expand, children: [
            MobileScanner(
              controller: controller,
              overlayBuilder: (_, _) => Center(
                child: Container(
                  width: 270,
                  height: 170,
                  decoration: BoxDecoration(border: Border.all(color: brandSecondary, width: 4), borderRadius: BorderRadius.circular(18)),
                ),
              ),
              errorBuilder: (_, _) => const ColoredBox(
                color: brandDeep,
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: Text('The camera is off. Allow the camera for this app, or type the number below.',
                        textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 16)),
                  ),
                ),
              ),
              onDetect: (capture) {
                final code = capture.barcodes.firstOrNull?.rawValue;
                if (code != null) _seen(code);
              },
            ),
          ]),
        ),
        Material(
          color: Colors.white,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (messages.isEmpty)
                  const Text('Point the camera at the bars on the packet.', textAlign: TextAlign.center, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                for (final m in messages.take(3))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(children: [
                      const Icon(Icons.check_circle, color: brandSecondary),
                      const SizedBox(width: 10),
                      Expanded(child: Text(m, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16))),
                    ]),
                  ),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                      onPressed: _type,
                      icon: const Icon(Icons.dialpad),
                      label: const Text('Type number'),
                    ),
                  ),
                  if (widget.onCode != null) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Done'),
                      ),
                    ),
                  ],
                ]),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}
