import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import 'businesses_screen.dart';
import 'setup_screen.dart';
import 'common.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: Column(children: [
              BrandAvatar(logo: app.logo, type: app.config!.type, size: 72),
              const SizedBox(height: 8),
              Text(app.config!.shopName, style: Theme.of(context).textTheme.headlineSmall),
              const Text('Enter your PIN'),
              const SizedBox(height: 16),
              PinPad(onSubmit: (pin) async {
                final s = await app.repo.staffByPin(pin);
                if (s == null) return 'Wrong PIN, try again';
                app.login(s);
                return null;
              }),
              const SizedBox(height: 16),
              TextButton.icon(
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BusinessesScreen())),
                icon: const Icon(Icons.swap_horiz),
                label: Text(app.businesses.length > 1 ? 'Switch business (${app.businesses.length})' : 'Add another business'),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
