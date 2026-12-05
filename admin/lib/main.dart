import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:learn_core/learn_core.dart';
import 'package:material_ui/material_ui.dart';

import 'firebase_options.dart';
import 'pages/login_page.dart';
import 'pages/shell.dart';
import 'session.dart';
import 'theme.dart';

/// `--dart-define=USE_EMULATOR=true` ile yerel Firebase emülatörüne bağlanır.
const useEmulator = bool.fromEnvironment('USE_EMULATOR');

/// Emülatörde kullanılan sahte proje (demo- ön eki gerçek projeye dokunmaz).
const _emulatorOptions = FirebaseOptions(
  apiKey: 'demo-key',
  appId: '1:000000000000:web:0000000000000000',
  messagingSenderId: '000000000000',
  projectId: 'demo-learn-english',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  String? setupError;
  try {
    await Firebase.initializeApp(
      options: useEmulator
          ? _emulatorOptions
          : DefaultFirebaseOptions.currentPlatform,
    );
    if (!useEmulator) {
      // Veriler tarayıcıda saklanır; sayfa yenilenince yalnız değişenler
      // sunucudan okunur (günlük okuma kotası için).
      FirebaseFirestore.instance.settings = const Settings(
        persistenceEnabled: true,
        webPersistentTabManager: WebPersistentMultipleTabManager(),
      );
    }
    if (useEmulator) {
      await FirebaseAuth.instance.useAuthEmulator('localhost', 9099);
      FirebaseFirestore.instance.useFirestoreEmulator('localhost', 8080);
    }
  } catch (e) {
    setupError = '$e';
  }
  runApp(
    setupError == null
        ? AdminApp(auth: FirebaseAuth.instance, db: FirebaseFirestore.instance)
        : _SetupErrorApp(message: setupError),
  );
}

class AdminApp extends StatelessWidget {
  const AdminApp({super.key, required this.auth, required this.db});

  final FirebaseAuth auth;
  final FirebaseFirestore db;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'İngilizce Öğren • Yönetim',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      home: AuthGate(auth: auth, db: db),
    );
  }
}

/// Giriş yapılmamışsa giriş sayfası; öğrenci hesabıysa yetki uyarısı;
/// öğretmen ya da adminse panel.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key, required this.auth, required this.db});

  final FirebaseAuth auth;
  final FirebaseFirestore db;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final Stream<User?> _user = widget.auth.authStateChanges();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: _user,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const _Loading();
        }
        final user = snap.data;
        if (user == null) return LoginPage(auth: widget.auth);
        return _RoleGate(
          key: ValueKey(user.uid),
          auth: widget.auth,
          db: widget.db,
          user: user,
        );
      },
    );
  }
}

class _RoleGate extends StatefulWidget {
  const _RoleGate({
    super.key,
    required this.auth,
    required this.db,
    required this.user,
  });

  final FirebaseAuth auth;
  final FirebaseFirestore db;
  final User user;

  @override
  State<_RoleGate> createState() => _RoleGateState();
}

class _RoleGateState extends State<_RoleGate> {
  late final Stream<Role> _role = () {
    final account = AccountRepository(widget.db);
    // Profil yoksa oluştur ki admin bu kişiyi Kullanıcılar sayfasında görebilsin.
    account
        .ensureProfile(uid: widget.user.uid, email: widget.user.email ?? '')
        .catchError((Object e) => debugPrint('Profil oluşturulamadı: $e'));
    return account.watchRole(widget.user.uid);
  }();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Role>(
      stream: _role,
      builder: (context, snap) {
        if (snap.hasError) {
          return _NoAccess(
            auth: widget.auth,
            email: widget.user.email,
            uid: widget.user.uid,
            message: 'Yetki bilgisi okunamadı: ${snap.error}',
          );
        }
        final role = snap.data;
        if (role == null) return const _Loading();
        if (!role.isStaff) {
          return _NoAccess(
            auth: widget.auth,
            email: widget.user.email,
            uid: widget.user.uid,
          );
        }
        return AdminShell(
          session: AdminSession(
            auth: widget.auth,
            db: widget.db,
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

  final FirebaseAuth auth;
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
                  'Firebase bağlantısı kurulamadı',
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
