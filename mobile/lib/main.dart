import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart' show databaseFactory;
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';
import 'package:provider/provider.dart';

import 'data/businesses.dart';
import 'state/app_state.dart';
import 'ui/common.dart';
import 'ui/home_shell.dart';
import 'ui/login_screen.dart';
import 'ui/setup_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // In a browser the data lives in the browser's own storage (IndexedDB) on that device.
  if (kIsWeb) databaseFactory = databaseFactoryFfiWeb;
  final app = AppState(await BusinessRegistry.open());
  await app.load();
  runApp(ChangeNotifierProvider.value(value: app, child: const KadePosApp()));
}

class KadePosApp extends StatelessWidget {
  const KadePosApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kadé POS',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: brandPrimary,
          primary: brandPrimary,
          onPrimary: Colors.white,
          secondary: brandSecondary,
          onSecondary: Colors.white,
          secondaryContainer: brandSecondary.withValues(alpha: 0.18),
          onSecondaryContainer: brandText,
          tertiary: brandAccent,
          surface: Colors.white,
          onSurface: brandText,
        ),
        scaffoldBackgroundColor: brandBackground,
        appBarTheme: const AppBarTheme(backgroundColor: brandPrimary, foregroundColor: Colors.white, surfaceTintColor: Colors.transparent),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: Colors.white,
          indicatorColor: brandSecondary.withValues(alpha: 0.2),
          surfaceTintColor: Colors.transparent,
        ),
        cardTheme: const CardThemeData(color: Colors.white, surfaceTintColor: Colors.transparent),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(backgroundColor: brandSecondary, foregroundColor: Colors.white),
        tabBarTheme: const TabBarThemeData(labelColor: Colors.white, unselectedLabelColor: Colors.white70, indicatorColor: brandSecondary),
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
          isDense: true,
          filled: true,
          fillColor: Colors.white,
          focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: brandSecondary, width: 2)),
        ),
        visualDensity: VisualDensity.standard,
      ),
      home: const Root(),
    );
  }
}

class Root extends StatelessWidget {
  const Root({super.key});
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    if (!app.loaded) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (app.addingBusiness || app.config == null) return const SetupScreen();
    if (app.staff == null) return const LoginScreen();
    return const HomeShell();
  }
}
