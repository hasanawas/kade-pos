import 'package:flutter/foundation.dart' show kIsWeb;
import 'ui/ui.dart';
import 'package:sqflite/sqflite.dart' show databaseFactory;
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';
import 'package:provider/provider.dart';

import 'data/businesses.dart';
import 'state/app_state.dart';
import 'ui/common.dart';
import 'ui/home_shell.dart';
import 'ui/login_screen.dart';
import 'ui/look.dart';
import 'ui/setup_screen.dart';
import 'ui/brand.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // In a browser the data lives in the browser's own storage (IndexedDB) on that device.
  if (kIsWeb) databaseFactory = databaseFactoryFfiWeb;
  // Draw the first frame straight away (the branded splash) and open the data behind it,
  // so the phone never sits on a blank screen.
  runApp(const Boot());
}

/// Shows the splash while the businesses are opened, then the app.
class Boot extends StatefulWidget {
  const Boot({super.key});
  @override
  State<Boot> createState() => _BootState();
}

class _BootState extends State<Boot> {
  AppState? app;
  Object? error;

  @override
  void initState() {
    super.initState();
    () async {
      try {
        final a = AppState(await BusinessRegistry.open());
        await a.load();
        if (mounted) setState(() => app = a);
      } catch (e) {
        if (mounted) setState(() => error = e);
      }
    }();
  }

  @override
  Widget build(BuildContext context) {
    if (app == null) {
      return MaterialApp(debugShowCheckedModeBanner: false, theme: kadeTheme(), home: SplashScreen(error: error));
    }
    return ChangeNotifierProvider.value(value: app!, child: const KadePosApp());
  }
}

/// The navy splash with the Mudalali mark. Matches the Android launch screen, so the change is not seen.
class SplashScreen extends StatelessWidget {
  final Object? error;
  const SplashScreen({super.key, this.error});
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Container(
          decoration: const BoxDecoration(gradient: brandGradient),
          alignment: Alignment.center,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const BrandMark(size: 104),
            const SizedBox(height: 16),
            const BrandName(size: 17),
            const SizedBox(height: 12),
            Text(brandCaption, style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 15)),
            const SizedBox(height: 28),
            if (error == null)
              const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: brandSecondary))
            else
              Padding(padding: const EdgeInsets.all(24), child: Text('Could not open your data: $error', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white))),
          ]),
        ),
      );
}

class KadePosApp extends StatefulWidget {
  const KadePosApp({super.key});
  @override
  State<KadePosApp> createState() => _KadePosAppState();
}

class _KadePosAppState extends State<KadePosApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// The phone went dark or light by itself, for example at night.
  @override
  void didChangePlatformBrightness() {
    if (appLook == AppLook.phone) redrawApp();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Mudalali',
      debugShowCheckedModeBanner: false,
      theme: kadeTheme(),
      home: const Root(),
    );
  }
}

class Root extends StatelessWidget {
  const Root({super.key});
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    if (!app.loaded) return const SplashScreen();
    if (app.addingBusiness || app.config == null) return const SetupScreen();
    if (app.staff == null) return const LoginScreen();
    return const HomeShell();
  }
}
