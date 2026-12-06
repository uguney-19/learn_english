import 'package:learn_core/learn_core.dart';
import 'package:learn_core/widgets.dart';
import 'package:material_ui/material_ui.dart';

/// E-posta ve şifreyle giriş / kayıt ekranı.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.auth});

  final AuthService auth;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _passwordAgain = TextEditingController();

  bool _isRegister = false;
  bool _busy = false;
  bool _obscure = true;
  String? _error;

  /// Kayıttan sonra onay e-postası beklenen adres.
  String? _pendingEmail;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _passwordAgain.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    await _run(() async {
      if (!_isRegister) {
        await widget.auth.signIn(email: _email.text, password: _password.text);
        return;
      }
      final needsConfirmation = await widget.auth.register(
        email: _email.text,
        password: _password.text,
      );
      if (needsConfirmation && mounted) {
        setState(() {
          _pendingEmail = _email.text.trim();
          _isRegister = false;
          _password.clear();
          _passwordAgain.clear();
        });
      }
    });
  }

  Future<void> _resetPassword() async {
    final emailError = _validateEmail(_email.text);
    if (emailError != null) {
      setState(() => _error = 'Şifre sıfırlamak için önce e-postanı yaz.');
      return;
    }
    await _run(() async {
      await widget.auth.sendPasswordReset(_email.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Şifre sıfırlama bağlantısı e-postana gönderildi.'),
        ),
      );
    });
  }

  static String? _validateEmail(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'E-posta gerekli.';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v)) {
      return 'Geçerli bir e-posta yaz.';
    }
    return null;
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
              child: _pendingEmail != null
                  ? CheckEmailNotice(
                      email: _pendingEmail!,
                      onBack: () => setState(() => _pendingEmail = null),
                    )
                  : AutofillGroup(
                      child: Form(
                        key: _formKey,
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
                              _isRegister
                                  ? 'Yeni hesap oluştur'
                                  : 'Hesabına giriş yap',
                              textAlign: TextAlign.center,
                              style: text.titleMedium,
                            ),
                            const SizedBox(height: 32),
                            TextFormField(
                              controller: _email,
                              keyboardType: TextInputType.emailAddress,
                              autofillHints: const [AutofillHints.email],
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                labelText: 'E-posta',
                                prefixIcon: Icon(Icons.email_outlined),
                                border: OutlineInputBorder(),
                              ),
                              validator: _validateEmail,
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _password,
                              obscureText: _obscure,
                              autofillHints: [
                                _isRegister
                                    ? AutofillHints.newPassword
                                    : AutofillHints.password,
                              ],
                              textInputAction: _isRegister
                                  ? TextInputAction.next
                                  : TextInputAction.done,
                              onFieldSubmitted: _isRegister
                                  ? null
                                  : (_) => _submit(),
                              decoration: InputDecoration(
                                labelText: 'Şifre',
                                helperText: _isRegister ? kPasswordRule : null,
                                helperMaxLines: 2,
                                prefixIcon: const Icon(Icons.lock_outline),
                                border: const OutlineInputBorder(),
                                suffixIcon: IconButton(
                                  tooltip: _obscure
                                      ? 'Şifreyi göster'
                                      : 'Şifreyi gizle',
                                  icon: Icon(
                                    _obscure
                                        ? Icons.visibility
                                        : Icons.visibility_off,
                                  ),
                                  onPressed: () =>
                                      setState(() => _obscure = !_obscure),
                                ),
                              ),
                              validator: _isRegister
                                  ? validateNewPassword
                                  : (v) => (v ?? '').isEmpty
                                        ? 'Şifre gerekli.'
                                        : null,
                            ),
                            if (_isRegister) ...[
                              const SizedBox(height: 16),
                              TextFormField(
                                controller: _passwordAgain,
                                obscureText: _obscure,
                                textInputAction: TextInputAction.done,
                                onFieldSubmitted: (_) => _submit(),
                                decoration: const InputDecoration(
                                  labelText: 'Şifre (tekrar)',
                                  prefixIcon: Icon(Icons.lock_outline),
                                  border: OutlineInputBorder(),
                                ),
                                validator: (v) => v != _password.text
                                    ? 'Şifreler aynı değil.'
                                    : null,
                              ),
                            ],
                            if (_error != null) ...[
                              const SizedBox(height: 16),
                              Text(
                                _error!,
                                textAlign: TextAlign.center,
                                style: text.bodyMedium?.copyWith(
                                  color: scheme.error,
                                ),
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
                              child: _busy
                                  ? const SizedBox.square(
                                      dimension: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : Text(
                                      _isRegister ? 'Kayıt ol' : 'Giriş yap',
                                    ),
                            ),
                            const SizedBox(height: 8),
                            if (!_isRegister)
                              TextButton(
                                onPressed: _busy ? null : _resetPassword,
                                child: const Text('Şifremi unuttum'),
                              ),
                            TextButton(
                              onPressed: _busy
                                  ? null
                                  : () => setState(() {
                                      _isRegister = !_isRegister;
                                      _error = null;
                                    }),
                              child: Text(
                                _isRegister
                                    ? 'Zaten hesabın var mı? Giriş yap'
                                    : 'Hesabın yok mu? Kayıt ol',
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
    );
  }
}
