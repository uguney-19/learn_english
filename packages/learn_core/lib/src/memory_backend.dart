import 'dart:async';
import 'dart:math';

import 'auth_messages.dart';
import 'models.dart';
import 'repositories.dart';

/// Testler için bellekte çalışan arka uç. Supabase veritabanının uygulamayı
/// ilgilendiren davranışlarını taklit eder: kayıtta profil açılması, kelime
/// sürümünün artması, sonuca sınıfın sunucuda yazılması, öğrencinin yalnız
/// kendisine açık quizleri görmesi, sınıf silinince öğrencilerin sınıfsız
/// kalması. Yetki kurallarının tamamı veritabanı testlerinde (database/test)
/// denetlenir.
class MemoryBackend implements Backend {
  MemoryBackend({this.requireEmailConfirmation = false, Random? random})
    : _random = random ?? Random(1) {
    auth = MemoryAuth._(this);
    content = _MemoryContent(this);
    account = _MemoryAccount(this);
    progress = _MemoryProgress(this);
    admin = _MemoryAdmin(this);
  }

  /// true ise kayıt oturum açmaz; hesap [confirmEmail] ile onaylanır.
  final bool requireEmailConfirmation;
  final Random _random;

  @override
  late final MemoryAuth auth;
  @override
  late final ContentRepository content;
  @override
  late final AccountRepository account;
  @override
  late final ProgressRepository progress;
  @override
  late final AdminRepository admin;

  // ---- Tablolar ----
  final accounts = <String, ({String uid, String password, bool confirmed})>{};
  final profiles = <String, UserProfile>{};
  final roles = <String, Role>{};
  final classes = <String, ClassRoom>{};
  final words = <String, Word>{};
  final quizzes = <String, QuizDef>{};
  final results = <QuizResult>[];
  int wordsVersion = 0;
  var _seq = 0;
  var _clock = 0;

  /// Okunurken hata verecek tablolar (ağ hatası benzetimi), ör. {'words'}.
  final failingReads = <String>{};

  /// Şifre sıfırlama istenen e-postalar.
  final resetRequests = <String>[];

  final _changes = StreamController<void>.broadcast();

  String? get uid => auth._current?.uid;
  Role get _myRole => roles[uid] ?? Role.student;

  void _changed() => _changes.add(null);

  void _read(String table) {
    if (failingReads.contains(table)) {
      throw const AppFailure(
        'Sunucuya ulaşılamadı. İnternet bağlantını kontrol et.',
      );
    }
  }

  void _requireStaff() {
    if (!_myRole.isStaff) throw const AppFailure('Bu işlem için yetkin yok.');
  }

  DateTime _now() => DateTime(2026, 1, 1).add(Duration(minutes: _clock++));

  Stream<T> _watch<T>(String table, T Function() read) {
    late final StreamController<T> out;
    StreamSubscription<void>? sub;
    void emit() {
      try {
        _read(table);
        out.add(read());
      } catch (e) {
        out.addError(e);
      }
    }

    out = StreamController<T>(
      onListen: () {
        emit();
        sub = _changes.stream.listen((_) => emit());
      },
      onCancel: () => sub?.cancel(),
    );
    return out.stream;
  }

  // ---- Test verisi ----

  /// Onaylı bir hesap açar ve uid'ini döner.
  String addUser(
    String email, {
    String password = 'Sifre123',
    Role role = Role.student,
    String displayName = '',
    String? classId,
    String? uid,
  }) {
    final id = uid ?? 'uid-$email';
    accounts[email] = (uid: id, password: password, confirmed: true);
    profiles[id] = UserProfile(
      uid: id,
      email: email,
      displayName: displayName,
      classId: classId,
      createdAt: _now(),
    );
    if (role != Role.student) roles[id] = role;
    _changed();
    return id;
  }

  /// Kelimeleri ekler; kimlikleri 1, 2, 3... olur (var olanların ardından).
  List<String> addWords(Iterable<Word> list, {String? createdBy}) {
    final ids = <String>[];
    for (final w in list) {
      final id = '${++_seq}';
      words[id] = w.copyWith(id: id, createdBy: createdBy);
      ids.add(id);
    }
    wordsVersion++;
    _changed();
    return ids;
  }

  void addClass(String code, String name, {required String teacherId}) {
    classes[code] = ClassRoom(
      id: code,
      name: name,
      teacherId: teacherId,
      createdAt: _now(),
    );
    _changed();
  }

  String addQuiz(QuizDef quiz) {
    final id = '${++_seq}';
    quizzes[id] = QuizDef(
      id: id,
      title: quiz.title,
      description: quiz.description,
      wordIds: quiz.wordIds,
      levels: quiz.levels,
      published: quiz.published,
      classIds: quiz.classIds,
      createdBy: quiz.createdBy,
      createdAt: _now(),
    );
    _changed();
    return id;
  }

  /// Bekleyen hesabı e-postadaki bağlantıya tıklanmış gibi onaylar.
  void confirmEmail(String email) {
    final a = accounts[email]!;
    accounts[email] = (uid: a.uid, password: a.password, confirmed: true);
  }

  /// Sonuçlar (en yeni önce).
  List<QuizResult> get newestResults =>
      results.reversed.toList(growable: false);
}

class MemoryAuth implements AuthService {
  MemoryAuth._(this._b);

  final MemoryBackend _b;
  AppUser? _current;
  final _users = StreamController<AppUser?>.broadcast();
  var _recovery = false;
  final _recoveryChanges = StreamController<bool>.broadcast();

  void _emit(AppUser? user) {
    _current = user;
    _users.add(user);
  }

  /// Hesaba doğrudan giriş yapar (testte giriş ekranını atlamak için).
  void signInAs(String email) {
    final a = _b.accounts[email]!;
    _emit(AppUser(uid: a.uid, email: email));
  }

  /// Şifre sıfırlama bağlantısıyla açılmış gibi: oturum açar, yeni şifre ister.
  void openRecoveryLink(String email) {
    signInAs(email);
    _setRecovery(true);
  }

  void _setRecovery(bool v) {
    if (_recovery == v) return;
    _recovery = v;
    _recoveryChanges.add(v);
  }

  @override
  AppUser? get currentUser => _current;

  @override
  Stream<AppUser?> authStateChanges() async* {
    yield _current;
    yield* _users.stream;
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    final a = _b.accounts[email.trim()];
    if (a == null || a.password != password) {
      throw AuthFailure(authErrorMessage('invalid_credentials'));
    }
    if (!a.confirmed) {
      throw AuthFailure(authErrorMessage('email_not_confirmed'));
    }
    _emit(AppUser(uid: a.uid, email: email.trim()));
  }

  @override
  Future<bool> register({
    required String email,
    required String password,
  }) async {
    final e = email.trim();
    if (_b.accounts.containsKey(e)) {
      throw AuthFailure(authErrorMessage('user_already_exists'));
    }
    if (passwordProblem(password) != null) {
      throw AuthFailure(authErrorMessage('weak_password'));
    }
    final uid = _b.addUser(e, password: password);
    if (_b.requireEmailConfirmation) {
      _b.accounts[e] = (uid: uid, password: password, confirmed: false);
      return true;
    }
    _emit(AppUser(uid: uid, email: e));
    return false;
  }

  @override
  Future<void> sendPasswordReset(String email) async =>
      _b.resetRequests.add(email.trim());

  @override
  bool get passwordRecoveryPending => _recovery;

  @override
  Stream<bool> passwordRecoveryChanges() => _recoveryChanges.stream;

  @override
  Future<void> updatePassword(String password) async {
    final user = _current;
    if (user == null) throw AuthFailure(authErrorMessage('session_not_found'));
    if (passwordProblem(password) != null) {
      throw AuthFailure(authErrorMessage('weak_password'));
    }
    final email = user.email!;
    final a = _b.accounts[email]!;
    _b.accounts[email] = (uid: a.uid, password: password, confirmed: true);
    _setRecovery(false);
  }

  @override
  void dismissPasswordRecovery() => _setRecovery(false);

  @override
  Future<void> signOut() async {
    _setRecovery(false);
    _emit(null);
  }
}

class _MemoryContent implements ContentRepository {
  _MemoryContent(this._b);

  final MemoryBackend _b;

  List<Word> _sorted() =>
      _b.words.values.toList()..sort((a, b) => a.english.compareTo(b.english));

  bool _exists(String english, {String? except}) => _b.words.values.any(
    (w) =>
        w.id != except &&
        w.english.trim().toLowerCase() == english.trim().toLowerCase(),
  );

  void _bump() {
    _b.wordsVersion++;
    _b._changed();
  }

  @override
  Future<List<Word>> loadWords() async {
    _b._read('words');
    return _sorted();
  }

  @override
  Stream<List<Word>> watchWords() => _b._watch('words', _sorted);

  @override
  Future<int> wordsVersion() async {
    _b._read('content_meta');
    return _b.wordsVersion;
  }

  @override
  Future<void> addWord(Word word, {required String uid}) async {
    _b._requireStaff();
    if (_exists(word.english)) throw const AppFailure('Bu kayıt zaten var.');
    final id = '${++_b._seq}';
    _b.words[id] = word.copyWith(id: id, createdBy: uid);
    _bump();
  }

  @override
  Future<void> updateWord(Word word) async {
    _b._requireStaff();
    if (_exists(word.english, except: word.id)) {
      throw const AppFailure('Bu kayıt zaten var.');
    }
    final old = _b.words[word.id];
    if (old == null) return;
    _b.words[word.id] = word.copyWith(createdBy: old.createdBy);
    _bump();
  }

  @override
  Future<void> deleteWord(String id) async {
    _b._requireStaff();
    if (_b.words.remove(id) == null) return;
    for (final q in _b.quizzes.values.toList()) {
      if (q.wordIds.contains(id)) {
        _b.quizzes[q.id] = q.copyWith(
          wordIds: q.wordIds.where((w) => w != id).toList(),
        );
      }
    }
    _bump();
  }

  @override
  Future<({int added, int skipped})> importWords(
    List<Word> words, {
    required String uid,
  }) async {
    _b._requireStaff();
    final existing = _b.words.values
        .map((w) => w.english.trim().toLowerCase())
        .toSet();
    final fresh = words
        .where((w) => existing.add(w.english.trim().toLowerCase()))
        .toList();
    for (final w in fresh) {
      final id = '${++_b._seq}';
      _b.words[id] = w.copyWith(id: id, createdBy: uid);
    }
    if (fresh.isNotEmpty) _bump();
    return (added: fresh.length, skipped: words.length - fresh.length);
  }

  List<QuizDef> _quizzes(bool Function(QuizDef) test) =>
      _b.quizzes.values.where(test).toList()
        ..sort((a, b) => compareLabels(a.title, b.title));

  @override
  Future<List<QuizDef>> loadPublishedQuizzes() async {
    _b._read('quizzes');
    final staff = _b._myRole.isStaff;
    final myClass = _b.profiles[_b.uid]?.classId;
    return _quizzes((q) => q.published && (staff || q.visibleTo(myClass)));
  }

  @override
  Stream<List<QuizDef>> watchQuizzes() =>
      _b._watch('quizzes', () => _quizzes((_) => true));

  @override
  Future<String> saveQuiz(QuizDef quiz, {required String uid}) async {
    _b._requireStaff();
    final ids = quiz.wordIds.toSet().toList();
    if (ids.length < 2 || ids.length > 100) {
      throw const AppFailure('En az 2, en fazla 100 kelime seç.');
    }
    final max = _b._myRole == Role.admin ? 10 : 5;
    if (quiz.classIds.toSet().length > max) {
      throw AppFailure('Bir quiz en fazla $max sınıfa atanabilir.');
    }
    final old = _b.quizzes[quiz.id];
    final id = old?.id ?? '${++_b._seq}';
    _b.quizzes[id] = QuizDef(
      id: id,
      title: quiz.title.trim(),
      description: quiz.description.trim(),
      wordIds: ids,
      levels: QuizDef.sortLevels(quiz.levels),
      published: quiz.published,
      classIds: quiz.classIds.toSet().toList(),
      createdBy: old?.createdBy ?? uid,
      createdAt: old?.createdAt ?? _b._now(),
    );
    _b._changed();
    return id;
  }

  @override
  Future<void> deleteQuiz(String id) async {
    _b._requireStaff();
    _b.quizzes.remove(id);
    _b._changed();
  }
}

class _MemoryAccount implements AccountRepository {
  _MemoryAccount(this._b);

  final MemoryBackend _b;

  void _update(String uid, UserProfile Function(UserProfile) f) {
    final p = _b.profiles[uid];
    if (p == null) return;
    _b.profiles[uid] = f(p);
    _b._changed();
  }

  @override
  Stream<UserProfile?> watchProfile(String uid) =>
      _b._watch('profiles', () => _b.profiles[uid]);

  @override
  Future<void> setDisplayName(String uid, String name) async {
    final n = name.trim();
    if (n.length > 60) {
      throw const AppFailure(
        'Girilen bilgi geçersiz (boş ya da çok uzun olabilir).',
      );
    }
    _update(
      uid,
      (p) => UserProfile(
        uid: p.uid,
        email: p.email,
        displayName: n,
        classId: p.classId,
        createdAt: p.createdAt,
      ),
    );
  }

  @override
  Stream<Role> watchRole(String uid) =>
      _b._watch('user_roles', () => _b.roles[uid] ?? Role.student);

  @override
  Future<Role> loadRole(String uid) async {
    _b._read('user_roles');
    return _b.roles[uid] ?? Role.student;
  }

  @override
  Future<ClassRoom?> loadClass(String classId) async {
    _b._read('classes');
    return _b.classes[classId];
  }

  @override
  Future<ClassRoom> joinClass({
    required String uid,
    required String code,
  }) async {
    final normalized = code.trim().toUpperCase();
    if (normalized.isEmpty) throw const AppFailure('Sınıf kodunu yaz.');
    final room = _b.classes[normalized];
    if (room == null) throw const AppFailure('Bu kodla bir sınıf bulunamadı.');
    _setClass(_b, uid, normalized);
    return room;
  }

  @override
  Future<void> leaveClass(String uid) async => _setClass(_b, uid, null);
}

void _setClass(MemoryBackend b, String uid, String? classId) {
  final p = b.profiles[uid];
  if (p == null) return;
  b.profiles[uid] = UserProfile(
    uid: p.uid,
    email: p.email,
    displayName: p.displayName,
    classId: classId,
    createdAt: p.createdAt,
  );
  b._changed();
}

class _MemoryProgress implements ProgressRepository {
  _MemoryProgress(this._b);

  final MemoryBackend _b;

  @override
  Future<void> saveQuizResult({
    required String uid,
    required int score,
    required int total,
    List<String> wrongWords = const [],
    String? quizId,
    String? quizTitle,
  }) async {
    _b.results.add(
      QuizResult(
        id: '${++_b._seq}',
        uid: uid,
        score: score,
        total: total,
        createdAt: _b._now(),
        wrongWords: wrongWords.take(total).toList(),
        quizId: quizId,
        quizTitle: quizTitle,
        // Veritabanındaki tetikleyici gibi: öğrencinin şimdiki sınıfı.
        classId: _b.profiles[uid]?.classId,
      ),
    );
    _b._changed();
  }

  @override
  Stream<List<QuizResult>> watchResults(String uid, {int limit = 20}) =>
      _b._watch(
        'quiz_results',
        () => _b.newestResults.where((r) => r.uid == uid).take(limit).toList(),
      );
}

class _MemoryAdmin implements AdminRepository {
  _MemoryAdmin(this._b);

  final MemoryBackend _b;

  static const _codeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  @override
  Stream<List<ClassRoom>> watchClasses({String? teacherId}) => _b._watch(
    'classes',
    () =>
        _b.classes.values
            .where((c) => teacherId == null || c.teacherId == teacherId)
            .toList()
          ..sort((a, b) => compareLabels(a.name, b.name)),
  );

  @override
  Future<String> createClass({
    required String name,
    required String teacherId,
  }) async {
    _b._requireStaff();
    String code;
    do {
      code = List.generate(
        6,
        (_) => _codeAlphabet[_b._random.nextInt(_codeAlphabet.length)],
      ).join();
    } while (_b.classes.containsKey(code));
    _b.addClass(code, name.trim(), teacherId: teacherId);
    return code;
  }

  @override
  Future<void> renameClass(String id, String name) async {
    final c = _b.classes[id];
    if (c == null) return;
    _b.classes[id] = ClassRoom(
      id: id,
      name: name.trim(),
      teacherId: c.teacherId,
      createdAt: c.createdAt,
    );
    _b._changed();
  }

  @override
  Future<void> deleteClass(String id) async {
    if (_b.classes.remove(id) == null) return;
    // Veritabanındaki gibi: öğrenciler sınıfsız kalır, quiz hedefleri silinir.
    for (final p in _b.profiles.values.toList()) {
      if (p.classId == id) _setClass(_b, p.uid, null);
    }
    for (final q in _b.quizzes.values.toList()) {
      if (q.classIds.contains(id)) {
        _b.quizzes[q.id] = QuizDef(
          id: q.id,
          title: q.title,
          description: q.description,
          wordIds: q.wordIds,
          levels: q.levels,
          published: q.published,
          classIds: q.classIds.where((c) => c != id).toList(),
          createdBy: q.createdBy,
          createdAt: q.createdAt,
        );
      }
    }
    _b._changed();
  }

  List<UserProfile> _profiles(bool Function(UserProfile) test) =>
      _b.profiles.values.where(test).toList()
        ..sort((a, b) => compareLabels(a.label, b.label));

  @override
  Stream<List<UserProfile>> watchAllUsers() =>
      _b._watch('profiles', () => _profiles((_) => true));

  @override
  Stream<List<UserProfile>> watchClassStudents(String classId) =>
      _b._watch('profiles', () => _profiles((p) => p.classId == classId));

  @override
  Stream<Map<String, Role>> watchRoles() =>
      _b._watch('user_roles', () => Map.of(_b.roles));

  @override
  Future<void> setRole(String uid, Role role) async {
    if (_b._myRole != Role.admin) {
      throw const AppFailure('Bu işlem için yetkin yok.');
    }
    if (role == Role.student) {
      // Veritabanı kuralı: admin kendi rolünü silemez.
      if (uid != _b.uid) _b.roles.remove(uid);
    } else {
      _b.roles[uid] = role;
    }
    _b._changed();
  }

  @override
  Future<void> moveStudent(String uid, String? classId) async =>
      _setClass(_b, uid, classId);

  @override
  Stream<List<QuizResult>> watchRecentResults({
    String? classId,
    int limit = 500,
  }) => _b._watch(
    'quiz_results',
    () => _b.newestResults
        .where((r) => classId == null || r.classId == classId)
        .take(limit)
        .toList(),
  );

  @override
  Stream<List<QuizResult>> watchStudentResults(
    String uid, {
    String? classId,
    int limit = 50,
  }) => _b._watch(
    'quiz_results',
    () => _b.newestResults
        .where((r) => r.uid == uid && (classId == null || r.classId == classId))
        .take(limit)
        .toList(),
  );
}
