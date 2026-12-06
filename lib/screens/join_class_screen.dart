import 'package:flutter/services.dart';
import 'package:learn_core/learn_core.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Öğrenci, öğretmeninin verdiği 6 haneli kodla sınıfına katılmadan
/// uygulamayı kullanamaz.
class JoinClassScreen extends StatefulWidget {
  const JoinClassScreen({
    super.key,
    required this.user,
    required this.auth,
    required this.account,
  });

  final AppUser user;
  final AuthService auth;
  final AccountRepository account;

  @override
  State<JoinClassScreen> createState() => _JoinClassScreenState();
}

class _JoinClassScreenState extends State<JoinClassScreen> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    if (_code.text.trim().length != 6) {
      setState(() => _error = 'Kod 6 karakter olmalı.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // Katılınca profil değişir; ana ekran kendiliğinden açılır.
      await widget.account.joinClass(uid: widget.user.uid, code: _code.text);
    } on AppFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Sınıfa katılınamadı. Tekrar dene.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: AppColors.ocean),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Card(
                  elevation: 8,
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            width: 84,
                            height: 84,
                            decoration: BoxDecoration(
                              gradient: AppColors.ocean,
                              borderRadius: BorderRadius.circular(26),
                            ),
                            child: const Icon(
                              Icons.groups_rounded,
                              size: 48,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Sınıfına katıl',
                          textAlign: TextAlign.center,
                          style: text.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Devam etmek için öğretmeninin verdiği 6 haneli '
                          'sınıf kodunu yaz.',
                          textAlign: TextAlign.center,
                          style: text.bodyLarge?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 24),
                        TextField(
                          controller: _code,
                          autofocus: true,
                          textAlign: TextAlign.center,
                          maxLength: 6,
                          textCapitalization: TextCapitalization.characters,
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp('[a-zA-Z0-9]'),
                            ),
                            TextInputFormatter.withFunction(
                              (_, v) => v.copyWith(text: v.text.toUpperCase()),
                            ),
                          ],
                          style: text.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: 10,
                            color: AppColors.violet,
                          ),
                          decoration: InputDecoration(
                            labelText: 'Sınıf kodu',
                            hintText: 'ABC234',
                            counterText: '',
                            errorText: _error,
                          ),
                          onSubmitted: (_) => _join(),
                        ),
                        const SizedBox(height: 20),
                        FilledButton.icon(
                          onPressed: _busy ? null : _join,
                          icon: _busy
                              ? const SizedBox.square(
                                  dimension: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.login_rounded),
                          label: const Text('Katıl'),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          widget.user.email ?? '',
                          textAlign: TextAlign.center,
                          style: text.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        TextButton(
                          onPressed: widget.auth.signOut,
                          child: const Text('Başka hesapla gir'),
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
