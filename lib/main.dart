import 'dart:async';

import 'package:learn_core/learn_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show GoTrueClientSignInProvider, OAuthProvider, Supabase;

import 'data/sample_words.dart';
import 'screens/flashcards_screen.dart';
import 'screens/join_class_screen.dart';
import 'screens/login_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/quiz_hub_screen.dart';
import 'screens/quiz_screen.dart';
import 'services/app_services.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(LearnEnglishApp(services: await initServices()));
}

/// Supabase'i başlatır; ulaşılamazsa çevrimdışı moda geçer.
Future<AppServices> initServices() async {
  try {
    await Supabase.initialize(url: kSupabaseUrl, publishableKey: kSupabaseKey);
  } catch (e) {
    debugPrint('Supabase başlatılamadı, çevrimdışı mod: $e');
    return const AppServices.offline();
  }
  final client = Supabase.instance.client;
  return AppServices(
    SupabaseBackend(
      client,
      // Google'dan sonra uygulamanın kendi adresine dönülür.
      signInWithGoogle: () => client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: '${Uri.base.origin}/',
        // Ortak bilgisayarda hangi hesabın kullanılacağı her seferinde sorulur.
        queryParams: const {'prompt': 'select_account'},
      ),
    ),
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
      theme: buildStudentTheme(Brightness.light),
      darkTheme: buildStudentTheme(Brightness.dark),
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
        return ClassGate(
          key: ValueKey(user.uid),
          services: widget.services,
          user: user,
        );
      },
    );
  }
}

/// Öğrenci bir sınıfa katılmadan uygulamaya giremez: önce sınıf kodu ekranı.
/// Öğretmen ve adminler sınıfsız da girer.
class ClassGate extends StatefulWidget {
  const ClassGate({super.key, required this.services, required this.user});

  final AppServices services;
  final AppUser user;

  @override
  State<ClassGate> createState() => _ClassGateState();
}

class _ClassGateState extends State<ClassGate> {
  late final AccountRepository _account = widget.services.account!;
  // Rol okunamazsa öğrenci sayılır (sınıf kodu istenir).
  late final Stream<Role> _role = _account
      .watchRole(widget.user.uid)
      .transform(
        StreamTransformer.fromHandlers(
          handleError: (_, _, sink) => sink.add(Role.student),
        ),
      );
  late final Stream<UserProfile?> _profile = _account.watchProfile(
    widget.user.uid,
  );

  static const _loading = Scaffold(
    body: Center(child: CircularProgressIndicator()),
  );

  /// Profil satırı yoksa (ör. tablodan silindiyse) bir kez yeniden oluşturulur.
  bool _repairStarted = false;
  bool _repairFailed = false;

  Future<void> _repairProfile() async {
    _repairStarted = true;
    try {
      await _account.ensureProfile();
    } catch (_) {
      if (mounted) setState(() => _repairFailed = true);
    }
  }

  Widget _problem(String message) => Scaffold(
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: widget.services.auth!.signOut,
              icon: const Icon(Icons.logout),
              label: const Text('Çıkış yap'),
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Role>(
      stream: _role,
      builder: (context, roleSnap) => StreamBuilder<UserProfile?>(
        stream: _profile,
        builder: (context, profileSnap) {
          final role = roleSnap.data;
          final profile = profileSnap.data;
          if (role == null) return _loading;
          if (!role.isStaff) {
            if (profileSnap.hasError || _repairFailed) {
              return _problem('Profil yüklenemedi. Sayfayı yenile.');
            }
            if (profile == null) {
              // Akış "profil yok" dediyse profili yeniden oluştur.
              if (profileSnap.connectionState == ConnectionState.active &&
                  !_repairStarted) {
                _repairProfile();
              }
              return _loading;
            }
            if (profile.classId == null) {
              return JoinClassScreen(
                user: widget.user,
                auth: widget.services.auth!,
                account: _account,
              );
            }
          }
          return HomeShell(services: widget.services, user: widget.user);
        },
      ),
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

/// Cihazda saklanan kelime listesi ve sürümü (bkz. loadWordsCached).
const _wordsCacheKey = 'wordsCache';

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
      // Profil kayıtta veritabanında açılır.
      _profileSub = account.watchProfile(user.uid).listen((p) {
        // Sınıfa katılınca / ayrılınca görünen quizler de değişir.
        if (mounted && p != null && p.classId != _classId) {
          setState(() => _classId = p.classId);
          _reloadQuizzes();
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
        final result = await loadWordsCached(
          content,
          read: () async => prefs.getString(_wordsCacheKey),
          write: (s) => prefs.setString(_wordsCacheKey, s),
        );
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

  /// Öğrencinin görebildiği quizleri veritabanı süzer; sınıf değişince
  /// yeniden okunur.
  Future<void> _reloadQuizzes() async {
    final content = widget.services.content;
    if (content == null || _words == null) return;
    try {
      final quizzes = await content.loadPublishedQuizzes();
      if (mounted) setState(() => _quizzes = quizzes);
    } catch (e) {
      debugPrint('Quizler yüklenemedi: $e');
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
        height: 72,
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.style_outlined),
            selectedIcon: Icon(Icons.style, color: AppColors.violet),
            label: 'Kartlar',
          ),
          const NavigationDestination(
            icon: Icon(Icons.quiz_outlined),
            selectedIcon: Icon(Icons.quiz, color: AppColors.pink),
            label: 'Quiz',
          ),
          if (showProfile)
            const NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person, color: AppColors.orange),
              label: 'Profil',
            ),
        ],
      ),
    );
  }
}
