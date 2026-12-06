import 'package:learn_core/learn_core.dart';
import 'package:learn_core/widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthFlowType, FlutterAuthClientOptions, Supabase;

import 'pages/login_page.dart';
import 'pages/shell.dart';
import 'session.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  String? setupError;
  try {
    await Supabase.initialize(
      url: kSupabaseUrl,
      publishableKey: kSupabaseKey,
      // E-postadaki onay/sıfırlama bağlantısı başka bir tarayıcıda açılsa da
      // çalışsın (PKCE'de bağlantı yalnız isteğin yapıldığı tarayıcıda çalışır).
      authOptions: const FlutterAuthClientOptions(
        authFlowType: AuthFlowType.implicit,
      ),
    );
  } catch (e) {
    setupError = '$e';
  }
  runApp(
    setupError == null
        ? AdminApp(
            backend: SupabaseBackend(
              Supabase.instance.client,
              // E-posta onayı ve şifre sıfırlama bağlantıları panele döner.
              redirectUrl: '${Uri.base.origin}/',
            ),
          )
        : _SetupErrorApp(message: setupError),
  );
}

class AdminApp extends StatelessWidget {
  const AdminApp({super.key, required this.backend});

  final Backend backend;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'İngilizce Öğren • Yönetim',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      home: PasswordRecoveryGate(
        auth: backend.auth,
        child: AuthGate(backend: backend),
      ),
    );
  }
}

/// Giriş yapılmamışsa giriş sayfası; öğrenci hesabıysa yetki uyarısı;
/// öğretmen ya da adminse panel.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key, required this.backend});

  final Backend backend;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final Stream<AppUser?> _user = widget.backend.auth.authStateChanges();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AppUser?>(
      stream: _user,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const _Loading();
        }
        final user = snap.data;
        if (user == null) return LoginPage(auth: widget.backend.auth);
        return _RoleGate(
          key: ValueKey(user.uid),
          backend: widget.backend,
          user: user,
        );
      },
    );
  }
}

class _RoleGate extends StatefulWidget {
  const _RoleGate({super.key, required this.backend, required this.user});

  final Backend backend;
  final AppUser user;

  @override
  State<_RoleGate> createState() => _RoleGateState();
}

class _RoleGateState extends State<_RoleGate> {
  // Profil kayıtta veritabanında açılır; admin kişiyi Kullanıcılar
  // sayfasında görür.
  late final Stream<Role> _role = widget.backend.account.watchRole(
    widget.user.uid,
  );

  @override
  Widget build(BuildContext context) {
    final auth = widget.backend.auth;
    return StreamBuilder<Role>(
      stream: _role,
      builder: (context, snap) {
        if (snap.hasError) {
          return _NoAccess(
            auth: auth,
            email: widget.user.email,
            uid: widget.user.uid,
            message: 'Yetki bilgisi okunamadı: ${snap.error}',
          );
        }
        final role = snap.data;
        if (role == null) return const _Loading();
        if (!role.isStaff) {
          return _NoAccess(
            auth: auth,
            email: widget.user.email,
            uid: widget.user.uid,
          );
        }
        return AdminShell(
          session: AdminSession(
            backend: widget.backend,
            uid: widget.user.uid,
            email: widget.user.email ?? '',
            role: role,
          ),
        );
      },
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}

/// Öğrenci hesabıyla girildiğinde gösterilir.
class _NoAccess extends StatelessWidget {
  const _NoAccess({
    required this.auth,
    required this.email,
    required this.uid,
    this.message,
  });

  final AuthService auth;
  final String? email;
  final String uid;
  final String? message;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.lock_outline,
                    size: 48,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  const SizedBox(height: 16),
                  Text('Bu panele erişim yetkin yok', style: text.titleLarge),
                  const SizedBox(height: 8),
                  Text(
                    message ??
                        'Hesabın ($email) öğretmen ya da admin değil. '
                            'Bir admin, Kullanıcılar sayfasından sana öğretmen rolü verebilir.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  SelectableText(
                    'Kullanıcı kimliğin: $uid',
                    style: text.bodySmall,
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: auth.signOut,
                    icon: const Icon(Icons.logout),
                    label: const Text('Çıkış yap'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SetupErrorApp extends StatelessWidget {
  const _SetupErrorApp({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off, size: 48),
                const SizedBox(height: 16),
                const Text(
                  'Sunucu bağlantısı kurulamadı',
                  style: TextStyle(fontSize: 20),
                ),
                const SizedBox(height: 8),
                SelectableText(message, textAlign: TextAlign.center),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
