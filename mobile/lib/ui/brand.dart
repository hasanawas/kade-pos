import 'picture_gallery.dart';
import 'ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'common.dart';

// The words people see about the app. Change them here and every page follows.
const brandCaption = 'Bill it. Track it. Grow it.';
const brandPromise = 'Send bills and invoices, track your stock and see who owes you money.';

/// Where people get the app. Change this to the Play Store link after launch.
const appLink = 'https://github.com/hasanawas/kade-pos/releases/latest/download/kade-pos.apk';

/// The privacy policy (mobile/web/privacy.html). Google Play needs this link in the app and on the store page.
const privacyLink = 'https://hasanawas.github.io/kade-pos/privacy.html';

const shareMessage = 'I run my business with Mudalali. It sends bills and invoices, tracks stock and shows who owes me money. It works without internet.\n\nGet it for Android: $appLink';

/// What the app does for its owner, in a few words each.
const brandBenefits = [
  (Icons.send, 'Send bills and invoices', 'By WhatsApp, email, PDF or print, with your own logo.'),
  (Icons.inventory_2, 'Restock in time', 'A warning before items run out, and how much to order.'),
  (Icons.payments, 'Know who owes you', 'Every credit customer in one list, with reminders to send.'),
  (Icons.insights, 'See your real profit', 'Sales, costs and expenses added up for you.'),
];

/// MUDALALI in spaced block letters, as a small label under the logo so the caption leads.
class BrandName extends StatelessWidget {
  final double size;
  final Color color;
  const BrandName({super.key, this.size = 14, this.color = const Color(0xDDFFFFFF)});
  @override
  Widget build(BuildContext context) => Padding(
        // Balances the space after the last letter, so the name sits in the centre.
        padding: EdgeInsets.only(left: size * 0.2),
        child: Text('MUDALALI', style: TextStyle(fontFamily: 'Outfit', fontWeight: FontWeight.w700, fontSize: size, height: 1.1, letterSpacing: size * 0.2, color: color)),
      );
}

/// The Mudalali logo: a white moustache that reads as an M, on a navy to teal box, as on the app icon.
class BrandMark extends StatelessWidget {
  final double size;
  const BrandMark({super.key, this.size = 64});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0.1, 1], colors: [brandPrimary, brandSecondary]),
          borderRadius: BorderRadius.circular(size * 0.23),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: size * 0.3, offset: Offset(0, size * 0.08))],
        ),
        // A faint edge, so the navy top still shows on navy pages.
        foregroundDecoration: BoxDecoration(border: Border.all(color: Colors.white.withValues(alpha: 0.16)), borderRadius: BorderRadius.circular(size * 0.23)),
        child: const CustomPaint(painter: _MoustachePainter()),
      );
}

class _MoustachePainter extends CustomPainter {
  const _MoustachePainter();

  /// The right half; the left half is its mirror. Same shape as ic_launcher_foreground.xml.
  static final _half = Path()
    ..moveTo(0, -40)
    ..cubicTo(12, -92, 34, -122, 62, -122)
    ..cubicTo(106, -122, 108, -40, 130, 8)
    ..cubicTo(142, 34, 172, 32, 178, 8)
    ..cubicTo(181, -8, 172, -19, 157, -22)
    ..cubicTo(186, -38, 213, -12, 211, 26)
    ..cubicTo(207, 80, 166, 106, 126, 104)
    ..cubicTo(80, 102, 66, 42, 48, 4)
    ..cubicTo(40, -10, 24, 10, 0, 34)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 512 * 0.95;
    final paint = Paint()..color = Colors.white;
    canvas.translate(size.width / 2, size.height * 264 / 512);
    canvas.scale(k);
    canvas.drawPath(_half, paint);
    canvas.scale(-1, 1);
    canvas.drawPath(_half, paint);
    // Hides the hairline where the two halves meet.
    canvas.drawRect(const Rect.fromLTRB(-1, -36, 1, 32), paint);
  }

  @override
  bool shouldRepaint(_MoustachePainter oldDelegate) => false;
}

/// What Mudalali is, who it is for, and a way to tell others about it.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget row(IconData icon, String title, String line) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, color: brandSecondary, size: 24),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: brandText)),
                Text(line, style: const TextStyle(color: Color(0xFF5B6B7E), height: 1.35)),
              ]),
            ),
          ]),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('About Mudalali')),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 16, 16, 24 + MediaQuery.paddingOf(context).bottom), children: [
        Panel(
          gradient: brandGradient,
          padding: const EdgeInsets.fromLTRB(20, 26, 20, 26),
          child: Column(children: [
            const BrandMark(size: 84),
            const SizedBox(height: 12),
            const BrandName(),
            const SizedBox(height: 14),
            const Text(brandCaption, textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600)),
          ]),
        ),
        const SizedBox(height: 20),
        Text('What it does for you', style: text.titleMedium),
        const SizedBox(height: 4),
        for (final (icon, title, line) in brandBenefits) row(icon, title, line),
        const SizedBox(height: 14),
        Text('Who it is for', style: text.titleMedium),
        const SizedBox(height: 4),
        row(Icons.restaurant, 'Hotels', 'Bills in a few taps, many open bills, and a credit book.'),
        row(Icons.content_cut, 'Salons', 'Your services and prices, bills to send, and what you earn.'),
        row(Icons.storefront, 'Shops', 'Sell by the piece or by the kg, and see how many are left.'),
        row(Icons.local_shipping, 'Suppliers', 'Take orders from shops, make products, deliver and collect.'),
        row(Icons.home_work, 'Home businesses and more', 'Orders, bills and profit for anything you make or do.'),
        const SizedBox(height: 18),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          icon: const Icon(Icons.share),
          label: const Text('Tell another mudalali'),
          onPressed: () => SharePlus.instance.share(ShareParams(text: shareMessage, subject: 'Mudalali: $brandCaption')),
        ),
        const SizedBox(height: 6),
        TextButton(onPressed: () => launchUrl(Uri.parse(privacyLink), mode: LaunchMode.externalApplication), child: const Text('Privacy policy')),
        TextButton(onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const PhotoCredits())), child: const Text('Who took the photos')),
        const SizedBox(height: 6),
        const Text('Mudalali 1.0. Works without internet. Your data stays on this phone unless you back it up.', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF5B6B7E))),
      ]),
    );
  }
}
