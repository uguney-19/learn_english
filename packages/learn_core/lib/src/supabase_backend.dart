import 'dart:async';

import 'package:supabase/supabase.dart';

import 'auth_messages.dart';
import 'models.dart';
import 'repositories.dart';

/// Veritabanı hatasını kullanıcıya gösterilecek Türkçe mesaja çevirir.
String dbErrorMessage(Object error) {
  if (error is AppFailure) return error.message;
  if (error is AuthFailure) return error.message;
  if (error is PostgrestException) {
    final msg = error.message;
    final ours =
        !msg.contains('violates') && !msg.contains('permission denied');
    return switch (error.code) {
      'P0002' => msg,
      '42501' when ours => msg,
      '42501' => 'Bu işlem için yetkin yok.',
      '23514' when ours => msg,
      '23514' ||
      '22001' ||
      '23502' => 'Girilen bilgi geçersiz (boş ya da çok uzun olabilir).',
      '23505' => 'Bu kayıt zaten var.',
      '23503' => 'Bu kayıt başka kayıtlarda kullanıldığı için silinemez.',
      'PGRST301' || 'PGRST303' => 'Oturumun süresi doldu. Tekrar giriş yap.',
      _ => 'Sunucu hatası (${error.code ?? '?'}). Lütfen tekrar deneyin.',
    };
  }
  if (error is AuthException) return authErrorMessage(error.code ?? 'network');
  return 'Sunucuya ulaşılamadı. İnternet bağlantını kontrol et.';
}

Future<T> _guard<T>(Future<T> Function() action) async {
  try {
    return await action();
  } on AppFailure {
    rethrow;
  } catch (e) {
    throw AppFailure(dbErrorMessage(e));
  }
}

int? _bigint(String? id) => id == null || id.isEmpty ? null : int.tryParse(id);

String? _level(String level) => kLevels.contains(level) ? level : null;

Map<String, dynamic> _wordRow(Word w) => {
  'english': w.english.trim(),
  'turkish': w.turkish.trim(),
  'example': w.example.trim(),
  'category': w.category.trim(),
  'level': _level(w.level),
};

/// Supabase'e bağlı tüm servisler.
class SupabaseBackend implements Backend {
  SupabaseBackend(this.client, {String? redirectUrl})
    : auth = SupabaseAuthService(client.auth, redirectUrl: redirectUrl) {
    final live = _Live(client);
    content = _SupabaseContent(client, live);
    account = _SupabaseAccount(client, live);
    progress = _SupabaseProgress(client, live);
    admin = _SupabaseAdmin(client, live);
  }

  final SupabaseClient client;

  @override
  final SupabaseAuthService auth;
  @override
  late final ContentRepository content;
  @override
  late final AccountRepository account;
  @override
  late final ProgressRepository progress;
  @override
  late final AdminRepository admin;
}

/// Firestore `snapshots()` karşılığı: sorguyu çalıştırır, ilgili tablolarda
/// değişiklik olunca (Realtime bildirimi ya da bu uygulamanın yazması)
/// kısa bir beklemeden sonra yeniden çalıştırır.
class _Live {
  _Live(this.client);

  final SupabaseClient client;
  final _localChanges = StreamController<String>.broadcast();
  var _seq = 0;

  static const _debounce = Duration(milliseconds: 300);

  /// Bu uygulama [table] tablosuna yazdı: izleyenler hemen yenilensin.
  void changed(String table) => _localChanges.add(table);

  Stream<T> watch<T>(List<String> tables, Future<T> Function() fetch) {
    late final StreamController<T> out;
    RealtimeChannel? channel;
    StreamSubscription<String>? local;
    Timer? timer;
    var closed = false;
    var subscribedOnce = false;

    Future<void> load() async {
      try {
        final value = await fetch();
        if (!closed) out.add(value);
      } catch (e, s) {
        if (!closed) out.addError(AppFailure(dbErrorMessage(e)), s);
      }
    }

    void schedule() {
      timer?.cancel();
      timer = Timer(_debounce, load);
    }

    out = StreamController<T>(
      onListen: () {
        load();
        local = _localChanges.stream
            .where(tables.contains)
            .listen((_) => schedule());
        final ch = client.channel('live-${tables.join('-')}-${_seq++}');
        for (final table in tables) {
          ch.onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: table,
            callback: (_) => schedule(),
          );
        }
        ch.subscribe((status, _) {
          if (status != RealtimeSubscribeStatus.subscribed) return;
          // Bağlantı koptuysa arada kaçan değişiklikler için yeniden oku.
          if (subscribedOnce) schedule();
          subscribedOnce = true;
        });
        channel = ch;
      },
      onCancel: () async {
        closed = true;
        timer?.cancel();
        await local?.cancel();
        final ch = channel;
        if (ch != null) await client.removeChannel(ch);
      },
    );
    return out.stream;
  }
}

class _SupabaseContent implements ContentRepository {
  _SupabaseContent(this.db, this.live);

  final SupabaseClient db;
  final _Live live;

  static const _quizSelect =
      '*, quiz_words(word_id, position), quiz_classes(class_code)';

  /// PostgREST bir istekte en fazla 1000 satır verir; sayfa sayfa okunur.
  Future<List<Word>> _fetchWords() async {
    const page = 1000;
    final words = <Word>[];
    for (var from = 0; ; from += page) {
      final rows = await db
          .from('words')
          .select()
          .order('english', ascending: true)
          .order('id', ascending: true)
          .range(from, from + page - 1);
      words.addAll(rows.map(Word.fromRow).whereType<Word>());
      if (rows.length < page) return words;
    }
  }

  @override
  Future<List<Word>> loadWords() => _guard(_fetchWords);

  @override
  Stream<List<Word>> watchWords() => live.watch(['words'], _fetchWords);

  @override
  Future<int> wordsVersion() => _guard(() async {
    final row = await db
        .from('content_meta')
        .select('words_version')
        .maybeSingle();
    return (row?['words_version'] as num?)?.toInt() ?? 0;
  });

  @override
  Future<void> addWord(Word word, {required String uid}) => _guard(() async {
    await db.from('words').insert({..._wordRow(word), 'created_by': uid});
    live.changed('words');
  });

  @override
  Future<void> updateWord(Word word) => _guard(() async {
    await db.from('words').update(_wordRow(word)).eq('id', _bigint(word.id)!);
    live.changed('words');
  });

  @override
  Future<void> deleteWord(String id) => _guard(() async {
    await db.from('words').delete().eq('id', _bigint(id)!);
    live.changed('words');
  });

  @override
  Future<({int added, int skipped})> importWords(
    List<Word> words, {
    required String uid,
  }) => _guard(() async {
    final existing = (await _fetchWords())
        .map((w) => w.english.trim().toLowerCase())
        .toSet();
    final fresh = words
        .where((w) => existing.add(w.english.trim().toLowerCase()))
        .toList();
    for (var i = 0; i < fresh.length; i += 500) {
      await db.from('words').insert([
        for (final w in fresh.skip(i).take(500))
          {..._wordRow(w), 'created_by': uid},
      ]);
    }
    if (fresh.isNotEmpty) live.changed('words');
    return (added: fresh.length, skipped: words.length - fresh.length);
  });

  static List<QuizDef> _toQuizzes(List<Map<String, dynamic>> rows) =>
      rows.map(QuizDef.fromRow).toList()
        ..sort((a, b) => compareLabels(a.title, b.title));

  @override
  Future<List<QuizDef>> loadPublishedQuizzes() => _guard(
    () async => _toQuizzes(
      await db.from('quizzes').select(_quizSelect).eq('published', true),
    ),
  );

  @override
  Stream<List<QuizDef>> watchQuizzes() => live.watch([
    'quizzes',
    'quiz_words',
    'quiz_classes',
  ], () async => _toQuizzes(await db.from('quizzes').select(_quizSelect)));

  @override
  Future<String> saveQuiz(QuizDef quiz, {required String uid}) =>
      _guard(() async {
        final id = await db.rpc<dynamic>(
          'save_quiz',
          params: {
            'p_id': _bigint(quiz.id),
            'p_title': quiz.title.trim(),
            'p_description': quiz.description.trim(),
            'p_levels': quiz.levels,
            'p_published': quiz.published,
            'p_word_ids': [for (final w in quiz.wordIds) ?_bigint(w)],
            'p_class_codes': quiz.classIds,
          },
        );
        live.changed('quizzes');
        return '$id';
      });

  @override
  Future<void> deleteQuiz(String id) => _guard(() async {
    await db.from('quizzes').delete().eq('id', _bigint(id)!);
    live.changed('quizzes');
  });
}

class _SupabaseAccount implements AccountRepository {
  _SupabaseAccount(this.db, this.live);

  final SupabaseClient db;
  final _Live live;

  @override
  Stream<UserProfile?> watchProfile(String uid) =>
      live.watch(['profiles'], () async {
        final row = await db
            .from('profiles')
            .select()
            .eq('id', uid)
            .maybeSingle();
        return row == null ? null : UserProfile.fromRow(row);
      });

  @override
  Future<void> setDisplayName(String uid, String name) => _guard(() async {
    await db
        .from('profiles')
        .update({'display_name': name.trim()})
        .eq('id', uid);
    live.changed('profiles');
  });

  Future<Role> _role(String uid) async {
    final row = await db
        .from('user_roles')
        .select('role')
        .eq('user_id', uid)
        .maybeSingle();
    return Role.parse(row?['role']);
  }

  @override
  Stream<Role> watchRole(String uid) =>
      live.watch(['user_roles'], () => _role(uid));

  @override
  Future<Role> loadRole(String uid) => _guard(() => _role(uid));

  @override
  Future<ClassRoom?> loadClass(String classId) => _guard(() async {
    final row = await db
        .from('classes')
        .select()
        .eq('code', classId)
        .maybeSingle();
    return row == null ? null : ClassRoom.fromRow(row);
  });

  @override
  Future<ClassRoom> joinClass({required String uid, required String code}) =>
      _guard(() async {
        final normalized = code.trim().toUpperCase();
        if (normalized.isEmpty) throw const AppFailure('Sınıf kodunu yaz.');
        final row = await db.rpc<dynamic>(
          'join_class',
          params: {'p_code': normalized},
        );
        live.changed('profiles');
        return ClassRoom.fromRow(Map<String, dynamic>.from(row as Map));
      });

  @override
  Future<void> leaveClass(String uid) => _guard(() async {
    await db.from('profiles').update({'class_id': null}).eq('id', uid);
    live.changed('profiles');
  });
}

class _SupabaseProgress implements ProgressRepository {
  _SupabaseProgress(this.db, this.live);

  final SupabaseClient db;
  final _Live live;

  @override
  Future<void> saveQuizResult({
    required String uid,
    required int score,
    required int total,
    List<String> wrongWords = const [],
    String? quizId,
    String? quizTitle,
  }) => _guard(() async {
    final title = quizTitle?.trim() ?? '';
    await db.from('quiz_results').insert({
      'user_id': uid,
      'score': score,
      'total': total,
      'wrong_words': wrongWords.take(total).toList(),
      'quiz_id': _bigint(quizId),
      'quiz_title': title.isEmpty
          ? null
          : title.substring(0, title.length.clamp(0, 100)),
    });
    live.changed('quiz_results');
  });

  @override
  Stream<List<QuizResult>> watchResults(String uid, {int limit = 20}) =>
      live.watch(['quiz_results'], () async {
        final rows = await db
            .from('quiz_results')
            .select()
            .eq('user_id', uid)
            .order('created_at', ascending: false)
            .limit(limit);
        return rows.map(QuizResult.fromRow).toList();
      });
}

class _SupabaseAdmin implements AdminRepository {
  _SupabaseAdmin(this.db, this.live);

  final SupabaseClient db;
  final _Live live;

  @override
  Stream<List<ClassRoom>> watchClasses({String? teacherId}) =>
      live.watch(['classes'], () async {
        var q = db.from('classes').select();
        if (teacherId != null) q = q.eq('teacher_id', teacherId);
        return (await q).map(ClassRoom.fromRow).toList()
          ..sort((a, b) => compareLabels(a.name, b.name));
      });

  @override
  Future<String> createClass({
    required String name,
    required String teacherId,
  }) => _guard(() async {
    // Kodu veritabanı üretir; nadiren çakışırsa yeniden denenir.
    for (var attempt = 0; attempt < 5; attempt++) {
      try {
        final row = await db
            .from('classes')
            .insert({'name': name.trim(), 'teacher_id': teacherId})
            .select('code')
            .single();
        live.changed('classes');
        return row['code'] as String;
      } on PostgrestException catch (e) {
        if (e.code != '23505') rethrow;
      }
    }
    throw const AppFailure('Sınıf kodu üretilemedi, tekrar deneyin.');
  });

  @override
  Future<void> renameClass(String id, String name) => _guard(() async {
    await db.from('classes').update({'name': name.trim()}).eq('code', id);
    live.changed('classes');
  });

  @override
  Future<void> deleteClass(String id) => _guard(() async {
    await db.from('classes').delete().eq('code', id);
    live.changed('classes');
    live.changed('profiles');
  });

  Future<List<UserProfile>> _profiles(String? classId) async {
    var q = db.from('profiles').select();
    if (classId != null) q = q.eq('class_id', classId);
    return (await q).map(UserProfile.fromRow).toList()
      ..sort((a, b) => compareLabels(a.label, b.label));
  }

  @override
  Stream<List<UserProfile>> watchAllUsers() =>
      live.watch(['profiles'], () => _profiles(null));

  @override
  Stream<List<UserProfile>> watchClassStudents(String classId) =>
      live.watch(['profiles'], () => _profiles(classId));

  @override
  Stream<Map<String, Role>> watchRoles() =>
      live.watch(['user_roles'], () async {
        final rows = await db.from('user_roles').select();
        return {
          for (final r in rows) r['user_id'] as String: Role.parse(r['role']),
        };
      });

  @override
  Future<void> setRole(String uid, Role role) => _guard(() async {
    final roles = db.from('user_roles');
    if (role == Role.student) {
      await roles.delete().eq('user_id', uid);
    } else {
      // Upsert user_id sütununu da güncellemeye çalışır (izin yok); önce
      // güncelle, satır yoksa ekle.
      final updated = await roles
          .update({'role': role.name})
          .eq('user_id', uid)
          .select('user_id');
      if (updated.isEmpty) {
        await roles.insert({'user_id': uid, 'role': role.name});
      }
    }
    live.changed('user_roles');
  });

  @override
  Future<void> moveStudent(String uid, String? classId) => _guard(() async {
    await db.from('profiles').update({'class_id': classId}).eq('id', uid);
    live.changed('profiles');
  });

  Future<List<QuizResult>> _results({
    String? uid,
    String? classId,
    required int limit,
  }) async {
    var q = db.from('quiz_results').select();
    if (uid != null) q = q.eq('user_id', uid);
    if (classId != null) q = q.eq('class_code', classId);
    final rows = await q.order('created_at', ascending: false).limit(limit);
    return rows.map(QuizResult.fromRow).toList();
  }

  @override
  Stream<List<QuizResult>> watchRecentResults({
    String? classId,
    int limit = 500,
  }) => live.watch([
    'quiz_results',
  ], () => _results(classId: classId, limit: limit));

  @override
  Stream<List<QuizResult>> watchStudentResults(
    String uid, {
    String? classId,
    int limit = 50,
  }) => live.watch([
    'quiz_results',
  ], () => _results(uid: uid, classId: classId, limit: limit));
}

/// Supabase Auth ile e-posta/şifre girişi.
class SupabaseAuthService implements AuthService {
  SupabaseAuthService(this._auth, {this.redirectUrl}) {
    // Olaylar yeniden oynatılır; şifre sıfırlama bağlantısıyla açılış da
    // burada yakalanır.
    _sub = _auth.onAuthStateChange.listen((state) {
      switch (state.event) {
        case AuthChangeEvent.passwordRecovery:
          _setRecovery(true);
        case AuthChangeEvent.signedOut:
          _setRecovery(false);
        default:
      }
    }, onError: (_) {});
  }

  final GoTrueClient _auth;

  /// E-posta onayı ve şifre sıfırlama bağlantılarının döneceği adres
  /// (web'de uygulamanın kendi adresi).
  final String? redirectUrl;

  StreamSubscription<AuthState>? _sub;
  var _recovery = false;
  final _recoveryChanges = StreamController<bool>.broadcast();

  void _setRecovery(bool value) {
    if (_recovery == value) return;
    _recovery = value;
    _recoveryChanges.add(value);
  }

  static AppUser? _user(User? u) =>
      u == null ? null : AppUser(uid: u.id, email: u.email);

  @override
  AppUser? get currentUser => _user(_auth.currentUser);

  @override
  Stream<AppUser?> authStateChanges() async* {
    String? last = _auth.currentUser?.id;
    yield currentUser;
    // Eski olaylar da yeniden oynatıldığı için olayın değil, şimdiki
    // oturumun kullanıcısı verilir (yoksa girişte bir an çıkış görünürdü).
    await for (final _ in _auth.onAuthStateChange) {
      final user = currentUser;
      if (user?.uid == last) continue;
      last = user?.uid;
      yield user;
    }
  }

  @override
  Future<void> signIn({required String email, required String password}) =>
      _guardAuth(
        () => _auth.signInWithPassword(email: email.trim(), password: password),
      );

  @override
  Future<bool> register({
    required String email,
    required String password,
  }) async {
    final res = await _guardAuth(
      () => _auth.signUp(
        email: email.trim(),
        password: password,
        emailRedirectTo: redirectUrl,
      ),
    );
    return res.session == null;
  }

  @override
  Future<void> sendPasswordReset(String email) => _guardAuth(
    () => _auth.resetPasswordForEmail(email.trim(), redirectTo: redirectUrl),
  );

  @override
  bool get passwordRecoveryPending => _recovery;

  @override
  Stream<bool> passwordRecoveryChanges() => _recoveryChanges.stream;

  @override
  Future<void> updatePassword(String password) async {
    await _guardAuth(
      () => _auth.updateUser(UserAttributes(password: password)),
    );
    _setRecovery(false);
  }

  @override
  void dismissPasswordRecovery() => _setRecovery(false);

  @override
  Future<void> signOut() => _auth.signOut();

  /// Olay dinleyicisini kapatır.
  Future<void> dispose() async {
    await _sub?.cancel();
    await _recoveryChanges.close();
  }

  static Future<T> _guardAuth<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on AuthRetryableFetchException {
      throw AuthFailure(authErrorMessage('network'));
    } on AuthException catch (e) {
      throw AuthFailure(
        authErrorMessage(e.code ?? (e.statusCode == null ? 'network' : '?')),
      );
    } on AuthFailure {
      rethrow;
    } catch (_) {
      throw AuthFailure(authErrorMessage('network'));
    }
  }
}
