import 'package:learn_core/learn_core.dart';
import 'package:learn_core/widgets.dart';
import 'package:material_ui/material_ui.dart';

/// Google hesabıyla giriş ekranı. İlk girişte hesap kendiliğinden açılır.
class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key, required this.auth});

  final AuthService auth;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(Icons.school, size: 64, color: scheme.primary),
                  const SizedBox(height: 12),
                  Text(
                    'İngilizce Öğren',
                    textAlign: TextAlign.center,
                    style: text.headlineMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Hesabına giriş yap',
                    textAlign: TextAlign.center,
                    style: text.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Google hesabınla giriş yap. İlk girişte hesabın '
                    'kendiliğinden açılır.',
                    textAlign: TextAlign.center,
                    style: text.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 32),
                  GoogleSignInButton(auth: auth),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
