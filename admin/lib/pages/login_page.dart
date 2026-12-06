import 'package:learn_core/learn_core.dart';
import 'package:learn_core/widgets.dart';
import 'package:material_ui/material_ui.dart';

/// Öğretmen/admin girişi (Google hesabıyla). İlk girişte hesap açılır;
/// panele girebilmesi için bir admin ona rol verir.
class LoginPage extends StatelessWidget {
  const LoginPage({super.key, required this.auth});

  final AuthService auth;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(
                      Icons.admin_panel_settings_outlined,
                      size: 48,
                      color: scheme.primary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Yönetim Paneli',
                      textAlign: TextAlign.center,
                      style: text.headlineSmall,
                    ),
                    Text(
                      'Öğretmen ve admin girişi',
                      textAlign: TextAlign.center,
                      style: text.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 24),
                    GoogleSignInButton(auth: auth),
                    const SizedBox(height: 16),
                    Text(
                      'Yeni öğretmenler de Google hesabıyla girer; bir admin '
                      'Kullanıcılar sayfasından öğretmen rolü verince panel açılır.',
                      textAlign: TextAlign.center,
                      style: text.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
