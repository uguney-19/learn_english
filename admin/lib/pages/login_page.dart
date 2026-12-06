import 'package:learn_core/learn_core.dart';
import 'package:learn_core/widgets.dart';
import 'package:material_ui/material_ui.dart';

/// Öğretmen/admin girişi. Hesabı olmayan öğretmen buradan kayıt olur;
/// panele girebilmesi için bir admin ona rol verir.
class LoginPage extends StatefulWidget {
  const LoginPage({super.key, required this.auth});

  final AuthService auth;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _register = false;
  bool _busy = false;
  String? _error;

  /// Kayıttan sonra onay e-postası beklenen adres.
  String? _pendingEmail;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final email = _email.text.trim();
      if (!_register) {
        await widget.auth.signIn(email: email, password: _password.text);
        return;
      }
      final needsConfirmation = await widget.auth.register(
        email: email,
        password: _password.text,
      );
      if (needsConfirmation && mounted) {
        setState(() {
          _pendingEmail = email;
          _register = false;
          _password.clear();
          _confirm.clear();
        });
      }
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reset() async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      setState(() => _error = 'Şifre sıfırlamak için önce e-postanı yaz.');
      return;
    }
    try {
      await widget.auth.sendPasswordReset(email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Şifre sıfırlama bağlantısı e-postana gönderildi.'),
        ),
      );
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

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
                child: _pendingEmail != null
                    ? CheckEmailNotice(
                        email: _pendingEmail!,
                        onBack: () => setState(() => _pendingEmail = null),
                      )
                    : Form(
                        key: _formKey,
                        child: AutofillGroup(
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
                                _register
                                    ? 'Öğretmen hesabı oluştur'
                                    : 'Öğretmen ve admin girişi',
                                textAlign: TextAlign.center,
                                style: text.bodyMedium?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 24),
                              TextFormField(
                                controller: _email,
                                keyboardType: TextInputType.emailAddress,
                                autofillHints: const [AutofillHints.email],
                                decoration: const InputDecoration(
                                  labelText: 'E-posta',
                                  prefixIcon: Icon(Icons.email_outlined),
                                ),
                                validator: (v) => (v ?? '').contains('@')
                                    ? null
                                    : 'Geçerli bir e-posta yaz.',
                              ),
                              const SizedBox(height: 16),
                              TextFormField(
                                controller: _password,
                                obscureText: true,
                                autofillHints: [
                                  _register
                                      ? AutofillHints.newPassword
                                      : AutofillHints.password,
                                ],
                                textInputAction: _register
                                    ? TextInputAction.next
                                    : TextInputAction.done,
                                decoration: InputDecoration(
                                  labelText: 'Şifre',
                                  prefixIcon: const Icon(Icons.lock_outline),
                                  helperText: _register ? kPasswordRule : null,
                                  helperMaxLines: 2,
                                ),
                                onFieldSubmitted: (_) => _register
                                    ? FocusScope.of(context).nextFocus()
                                    : _submit(),
                                validator: _register
                                    ? validateNewPassword
                                    : (v) => (v ?? '').isEmpty
                                          ? 'Şifre gerekli.'
                                          : null,
                              ),
                              if (_register) ...[
                                const SizedBox(height: 16),
                                // Yeni hesapta şifre yanlış yazılmasın diye ikinci kez
                                // istenir.
                                TextFormField(
                                  controller: _confirm,
                                  obscureText: true,
                                  autofillHints: const [
                                    AutofillHints.newPassword,
                                  ],
                                  decoration: const InputDecoration(
                                    labelText: 'Şifre (tekrar)',
                                    prefixIcon: Icon(Icons.lock_reset_outlined),
                                  ),
                                  onFieldSubmitted: (_) => _submit(),
                                  validator: (v) => (v ?? '').isEmpty
                                      ? 'Şifreyi tekrar yaz.'
                                      : v != _password.text
                                      ? 'Şifreler aynı değil.'
                                      : null,
                                ),
                              ],
                              if (_error != null) ...[
                                const SizedBox(height: 16),
                                Text(
                                  _error!,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: scheme.error),
                                ),
                              ],
                              const SizedBox(height: 24),
                              FilledButton(
                                onPressed: _busy ? null : _submit,
                                style: FilledButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                  ),
                                ),
                                child: Text(
                                  _register ? 'Hesap oluştur' : 'Giriş yap',
                                ),
                              ),
                              const SizedBox(height: 8),
                              if (!_register)
                                TextButton(
                                  onPressed: _busy ? null : _reset,
                                  child: const Text('Şifremi unuttum'),
                                ),
                              TextButton(
                                onPressed: _busy
                                    ? null
                                    : () => setState(() {
                                        _register = !_register;
                                        _error = null;
                                        _confirm.clear();
                                        _formKey.currentState?.reset();
                                      }),
                                child: Text(
                                  _register
                                      ? 'Hesabın var mı? Giriş yap'
                                      : 'Öğretmen hesabın yok mu? Oluştur',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
