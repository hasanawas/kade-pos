import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import 'common.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final app = context.read<AppState>();
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: Column(children: [
              const Icon(Icons.storefront, size: 44, color: brandGreen),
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
            ]),
          ),
        ),
      ),
    );
  }
}
