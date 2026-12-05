import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:learn_core/learn_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/sample_words.dart';
import 'firebase_options.dart';
import 'screens/flashcards_screen.dart';
import 'screens/login_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/quiz_hub_screen.dart';
import 'screens/quiz_screen.dart';
import 'services/app_services.dart';
import 'services/auth_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(LearnEnglishApp(services: await initServices()));
}

/// `--dart-define=USE_EMULATOR=true` ile yerel Firebase emülatörüne bağlanır.
const useEmulator = bool.fromEnvironment('USE_EMULATOR');

/// Emülatörde kullanılan sahte proje (demo- ön eki gerçek projeye dokunmaz).
const _emulatorOptions = FirebaseOptions(
  apiKey: 'demo-key',
  appId: '1:000000000000:web:0000000000000000',
  messagingSenderId: '000000000000',
  projectId: 'demo-learn-english',
);

/// Firebase'i başlatır; yapılandırılmamışsa çevrimdışı moda geçer.
Future<AppServices> initServices() async {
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
    debugPrint('Firebase başlatılamadı, çevrimdışı mod: $e');
    return const AppServices.offline();
  }
  return AppServices(
    auth: FirebaseAuthService(),
    db: FirebaseFirestore.instance,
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

/// Cihazda saklanan kelime listesinin sürümü (bkz. loadWordsCached).
const _wordsVersionKey = 'wordsVersion';

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;
  List<Word>? _words;
  List<QuizDef> _quizzes = const [];

  /// Sonuçlara yazılacak güncel sınıf (profil akışından).
  String? _classId;
  StreamSubscription<UserProfile?>? _profileSub;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _profileSub?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final user = widget.user;
    final account = widget.services.account;
    if (user != null && account != null) {
      try {
        await account.ensureProfile(uid: user.uid, email: user.email ?? '');
      } catch (e) {
        debugPrint('Profil oluşturulamadı: $e');
      }
      _profileSub = account.watchProfile(user.uid).listen((p) {
        // Sınıfa katılınca / ayrılınca görünen quizler de değişir.
        if (mounted && p?.classId != _classId) {
          setState(() => _classId = p?.classId);
        }
      }, onError: (_) {});
    }

    List<Word> words = sampleWords;
    List<QuizDef> quizzes = const [];
    String? warning;
    final content = widget.services.content;
    if (content != null) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final result = await content.loadWordsCached(
          syncedVersion: prefs.getInt(_wordsVersionKey),
        );
        await prefs.setInt(_wordsVersionKey, result.version);
        final loaded = result.words;
        // Sunucuda 2'den az kelime varsa (henüz eklenmediyse) örnek liste kullanılır.
        if (loaded.length >= 2) words = loaded;
        quizzes = await content.loadPublishedQuizzes();
      } catch (e) {
        debugPrint('İçerik yüklenemedi: $e');
        warning = 'Kelimeler sunucudan alınamadı, örnek liste kullanılıyor.';
      }
    }
    if (!mounted) return;
    setState(() {
      _words = words;
      _quizzes = quizzes;
    });
    if (warning != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(warning)));
    }
  }

  void _onQuizFinished(QuizOutcome outcome, QuizDef? quiz) {
    final user = widget.user;
    final progress = widget.services.progress;
    if (user == null || progress == null) return;
    progress
        .saveQuizResult(
          uid: user.uid,
          score: outcome.score,
          total: outcome.total,
          wrongWords: outcome.wrongWords,
          quizId: quiz?.id,
          quizTitle: quiz?.title,
          classId: _classId,
        )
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
    final account = widget.services.account;
    final progress = widget.services.progress;
    final showProfile =
        user != null && auth != null && account != null && progress != null;

    final pages = [
      FlashcardsScreen(words: words),
      QuizHubScreen(
        words: words,
        // Sınıf seçilmemiş quizler herkese, diğerleri yalnızca o sınıflara.
        quizzes: [
          for (final q in _quizzes)
            if (q.visibleTo(_classId)) q,
        ],
        onFinished: _onQuizFinished,
      ),
      if (showProfile)
        ProfileScreen(
          user: user,
          auth: auth,
          account: account,
          progress: progress,
        ),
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
