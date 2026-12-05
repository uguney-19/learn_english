import 'package:firebase_auth/firebase_auth.dart';
import 'package:learn_core/learn_core.dart';
import 'package:material_ui/material_ui.dart';

/// Öğretmen/admin girişi. Hesabı olmayan öğretmen buradan kayıt olur;
/// panele girebilmesi için bir admin ona rol verir.
class LoginPage extends StatefulWidget {
  const LoginPage({super.key, required this.auth});

  final FirebaseAuth auth;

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
      if (_register) {
        await widget.auth.createUserWithEmailAndPassword(
          email: email,
          password: _password.text,
        );
      } else {
        await widget.auth.signInWithEmailAndPassword(
          email: email,
          password: _password.text,
        );
      }
    } on FirebaseAuthException catch (e) {
      setState(() => _error = authErrorMessage(e.code));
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
      await widget.auth.sendPasswordResetEmail(email: email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Şifre sıfırlama bağlantısı e-postana gönderildi.'),
        ),
      );
    } on FirebaseAuthException catch (e) {
      setState(() => _error = authErrorMessage(e.code));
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
                child: Form(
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
                          decoration: const InputDecoration(
                            labelText: 'Şifre',
                            prefixIcon: Icon(Icons.lock_outline),
                          ),
                          onFieldSubmitted: (_) => _register
                              ? FocusScope.of(context).nextFocus()
                              : _submit(),
                          validator: (v) => (v ?? '').length < 6
                              ? 'Şifre en az 6 karakter olmalı.'
                              : null,
                        ),
                        if (_register) ...[
                          const SizedBox(height: 16),
                          // Yeni hesapta şifre yanlış yazılmasın diye ikinci kez
                          // istenir.
                          TextFormField(
                            controller: _confirm,
                            obscureText: true,
                            autofillHints: const [AutofillHints.newPassword],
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
                            padding: const EdgeInsets.symmetric(vertical: 16),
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
