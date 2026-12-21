import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'data/db.dart';
import 'data/repo.dart';
import 'state/app_state.dart';
import 'ui/common.dart';
import 'ui/home_shell.dart';
import 'ui/login_screen.dart';
import 'ui/setup_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final db = await AppDb.open();
  final app = AppState(Repo(db));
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
        colorScheme: ColorScheme.fromSeed(seedColor: brandGreen, primary: brandGreen),
        inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder(), isDense: true),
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
    if (app.config == null) return const SetupScreen();
    if (app.staff == null) return const LoginScreen();
    return const HomeShell();
  }
}
