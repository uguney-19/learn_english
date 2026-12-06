/// İki uygulamanın ortak giriş ekranı parçaları.
library;

import 'package:material_ui/material_ui.dart';

import 'learn_core.dart';

/// Şifre sıfırlama bağlantısıyla gelindiyse [child] yerine yeni şifre
/// ekranını gösterir.
class PasswordRecoveryGate extends StatelessWidget {
  const PasswordRecoveryGate({
    super.key,
    required this.auth,
    required this.child,
  });

  final AuthService auth;
  final Widget child;

  @override
  Widget build(BuildContext context) => StreamBuilder<bool>(
    stream: auth.passwordRecoveryChanges(),
    initialData: auth.passwordRecoveryPending,
    builder: (context, snapshot) =>
        snapshot.data == true ? NewPasswordScreen(auth: auth) : child,
  );
}

/// Şifre doğrulayıcı: kural metnini [passwordProblem]'den alır.
String? validateNewPassword(String? value) => passwordProblem(value ?? '');

/// Şifre sıfırlama bağlantısından sonra yeni şifre belirleme ekranı.
class NewPasswordScreen extends StatefulWidget {
  const NewPasswordScreen({super.key, required this.auth});

  final AuthService auth;

  @override
  State<NewPasswordScreen> createState() => _NewPasswordScreenState();
}

class _NewPasswordScreenState extends State<NewPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _again = TextEditingController();
  bool _busy = false;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.auth.updatePassword(_password.text);
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Şifren değiştirildi.')),
      );
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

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
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(Icons.lock_reset, size: 64, color: scheme.primary),
                    const SizedBox(height: 12),
                    Text(
                      'Yeni şifre belirle',
                      textAlign: TextAlign.center,
                      style: text.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      kPasswordRule,
                      textAlign: TextAlign.center,
                      style: text.bodyMedium,
                    ),
                    const SizedBox(height: 24),
                    TextFormField(
                      controller: _password,
                      obscureText: _obscure,
                      autofillHints: const [AutofillHints.newPassword],
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: 'Yeni şifre',
                        prefixIcon: const Icon(Icons.lock_outline),
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          tooltip: _obscure ? 'Şifreyi göster' : 'Şifreyi gizle',
                          icon: Icon(
                            _obscure ? Icons.visibility : Icons.visibility_off,
                          ),
                          onPressed: () => setState(() => _obscure = !_obscure),
                        ),
                      ),
                      validator: validateNewPassword,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _again,
                      obscureText: _obscure,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _save(),
                      decoration: const InputDecoration(
                        labelText: 'Yeni şifre (tekrar)',
                        prefixIcon: Icon(Icons.lock_outline),
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) => (v ?? '').isEmpty
                          ? 'Şifreyi tekrar yaz.'
                          : v != _password.text
                          ? 'Şifreler aynı değil.'
                          : null,
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 16),
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: text.bodyMedium?.copyWith(color: scheme.error),
                      ),
                    ],
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _busy ? null : _save,
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      child: _busy
                          ? const SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Şifreyi kaydet'),
                    ),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : widget.auth.dismissPasswordRecovery,
                      child: const Text('Vazgeç'),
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

/// Kayıttan sonra "e-postanı onayla" bilgisi.
class CheckEmailNotice extends StatelessWidget {
  const CheckEmailNotice({super.key, required this.email, this.onBack});

  final String email;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(Icons.mark_email_unread_outlined, size: 64, color: scheme.primary),
        const SizedBox(height: 12),
        Text(
          'E-postanı onayla',
          textAlign: TextAlign.center,
          style: text.headlineSmall,
        ),
        const SizedBox(height: 12),
        Text(
          '$email adresine bir onay bağlantısı gönderdik. Bağlantıya '
          'tıkladıktan sonra giriş yapabilirsin. E-posta gelmediyse '
          'gereksiz (spam) klasörüne de bak.',
          textAlign: TextAlign.center,
          style: text.bodyLarge,
        ),
        const SizedBox(height: 24),
        FilledButton.tonal(
          onPressed: onBack,
          child: const Text('Giriş ekranına dön'),
        ),
      ],
    );
  }
}
