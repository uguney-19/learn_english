import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';

import 'data/sample_words.dart';
import 'data/word.dart';
import 'firebase_options.dart';
import 'screens/flashcards_screen.dart';
import 'screens/login_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/quiz_screen.dart';
import 'services/app_services.dart';
import 'services/auth_service.dart';
import 'services/progress_repository.dart';
import 'services/word_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(LearnEnglishApp(services: await initServices()));
}

/// Firebase'i başlatır; yapılandırılmamışsa çevrimdışı moda geçer.
Future<AppServices> initServices() async {
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    debugPrint('Firebase başlatılamadı, çevrimdışı mod: $e');
    return const AppServices.offline();
  }
  return AppServices(
    auth: FirebaseAuthService(),
    words: FirestoreWordRepository(),
    progress: FirestoreProgressRepository(),
  );
}

class LearnEnglishApp extends StatelessWidget {
  const LearnEnglishApp({
    super.key,
    this.services = const AppServices.offline(),
  });

  final AppServices services;

  @override
  Widget build(BuildContext context) {
    final auth = services.auth;
    return MaterialApp(
      title: 'İngilizce Öğren',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorScheme: .fromSeed(seedColor: Colors.indigo)),
      darkTheme: ThemeData(
        colorScheme: .fromSeed(
          seedColor: Colors.indigo,
          brightness: Brightness.dark,
        ),
      ),
      home: auth == null
          ? HomeShell(services: services)
          : AuthGate(services: services, auth: auth),
    );
  }
}

/// Giriş yapılmamışsa giriş ekranını, yapılmışsa ana ekranı gösterir.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key, required this.services, required this.auth});

  final AppServices services;
  final AuthService auth;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final Stream<AppUser?> _user = widget.auth.authStateChanges();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AppUser?>(
      stream: _user,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final user = snapshot.data;
        if (user == null) return LoginScreen(auth: widget.auth);
        return HomeShell(
          key: ValueKey(user.uid),
          services: widget.services,
          user: user,
        );
      },
    );
  }
}

/// Alt gezinme çubuğuyla Kartlar, Quiz ve (giriş yapıldıysa) Profil ekranları.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.services, this.user});

  final AppServices services;

  /// Çevrimdışı modda null.
  final AppUser? user;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;
  List<Word>? _words;

  @override
  void initState() {
    super.initState();
    _loadWords();
  }

  Future<void> _loadWords() async {
    List<Word> words;
    String? warning;
    try {
      words = await widget.services.words.loadWords();
    } catch (e) {
      debugPrint('Kelimeler yüklenemedi: $e');
      words = sampleWords;
      warning = 'Kelimeler sunucudan alınamadı, örnek liste kullanılıyor.';
    }
    if (!mounted) return;
    setState(() => _words = words);
    if (warning != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(warning)));
    }
  }

  void _onQuizFinished(int score, int total) {
    final user = widget.user;
    final progress = widget.services.progress;
    if (user == null || progress == null) return;
    progress
        .saveQuizResult(uid: user.uid, score: score, total: total)
        .catchError((Object e) {
          debugPrint('Quiz sonucu kaydedilemedi: $e');
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Quiz sonucu kaydedilemedi.')),
            );
          }
        });
  }

  @override
  Widget build(BuildContext context) {
    final words = _words;
    if (words == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final user = widget.user;
    final auth = widget.services.auth;
    final progress = widget.services.progress;
    final showProfile = user != null && auth != null && progress != null;

    final pages = [
      FlashcardsScreen(words: words),
      QuizScreen(words: words, onFinished: _onQuizFinished),
      if (showProfile)
        ProfileScreen(user: user, auth: auth, progress: progress),
    ];

    return Scaffold(
      body: IndexedStack(index: _tab, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.style_outlined),
            selectedIcon: Icon(Icons.style),
            label: 'Kartlar',
          ),
          const NavigationDestination(
            icon: Icon(Icons.quiz_outlined),
            selectedIcon: Icon(Icons.quiz),
            label: 'Quiz',
          ),
          if (showProfile)
            const NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Profil',
            ),
        ],
      ),
    );
  }
}
