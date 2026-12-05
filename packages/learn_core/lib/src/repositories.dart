import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'models.dart';

/// Kullanıcıya gösterilecek Türkçe mesajı taşıyan hata.
class AppFailure implements Exception {
  const AppFailure(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Kelimeler ve hazır quizler.
class ContentRepository {
  ContentRepository(this.db);

  final FirebaseFirestore db;

  CollectionReference<Map<String, dynamic>> get _words =>
      db.collection(Paths.words);
  CollectionReference<Map<String, dynamic>> get _quizzes =>
      db.collection(Paths.quizzes);

  static List<Word> _toWords(QuerySnapshot<Map<String, dynamic>> s) => s.docs
      .map((d) => Word.fromMap(d.data(), id: d.id))
      .whereType<Word>()
      .toList();

  Future<List<Word>> loadWords() async =>
      _toWords(await _words.orderBy('english').get());

  /// Kelime listesinin sürümünü tutan belge. Panel her kelime değişikliğinde
  /// sürümü artırır; öğrenci uygulaması sürüm aynıysa kelimeleri yeniden
  /// indirmez (günlük okuma kotası için).
  DocumentReference<Map<String, dynamic>> get _meta =>
      db.collection(Paths.meta).doc('content');

  void _bumpWordsVersion(WriteBatch batch) => batch.set(_meta, {
    'wordsVersion': FieldValue.increment(1),
    'updatedAt': FieldValue.serverTimestamp(),
  }, SetOptions(merge: true));

  /// Sunucudaki kelime sürümü (belge yoksa 0).
  Future<int> wordsVersion() async =>
      ((await _meta.get()).data()?['wordsVersion'] as num?)?.toInt() ?? 0;

  /// Kelimeleri yükler: sunucudaki sürüm [syncedVersion] ile aynıysa cihazdaki
  /// önbellekten okur (1 okuma), değilse ya da önbellek boşsa sunucudan
  /// indirir. Dönen `version`, bu listenin sürümüdür; bir dahaki açılışta
  /// [syncedVersion] olarak verilmelidir.
  Future<({List<Word> words, int version, bool fromCache})> loadWordsCached({
    int? syncedVersion,
  }) async {
    final version = await wordsVersion();
    if (version == syncedVersion) {
      try {
        final cached = _toWords(
          await _words
              .orderBy('english')
              .get(const GetOptions(source: Source.cache)),
        );
        if (cached.isNotEmpty) {
          return (words: cached, version: version, fromCache: true);
        }
      } catch (_) {
        // Önbellek yoksa sunucudan okunur.
      }
    }
    return (words: await loadWords(), version: version, fromCache: false);
  }

  Stream<List<Word>> watchWords() =>
      _words.orderBy('english').snapshots().map(_toWords);

  Future<void> addWord(Word word, {required String uid}) {
    final batch = db.batch()
      ..set(_words.doc(), {
        ...word.toMap(),
        'createdBy': uid,
        'createdAt': FieldValue.serverTimestamp(),
      });
    _bumpWordsVersion(batch);
    return batch.commit();
  }

  Future<void> updateWord(Word word) {
    final batch = db.batch()..update(_words.doc(word.id), word.toMap());
    _bumpWordsVersion(batch);
    return batch.commit();
  }

  Future<void> deleteWord(String id) {
    final batch = db.batch()..delete(_words.doc(id));
    _bumpWordsVersion(batch);
    return batch.commit();
  }

  /// Kelimeleri toplu ekler. İngilizcesi (büyük/küçük harf farkı gözetmeden)
  /// zaten kayıtlı olanlar atlanır. Eklenen ve atlanan sayısını döner.
  Future<({int added, int skipped})> importWords(
    List<Word> words, {
    required String uid,
  }) async {
    final existing = (await loadWords())
        .map((w) => w.english.toLowerCase())
        .toSet();
    final fresh = words
        .where((w) => existing.add(w.english.toLowerCase()))
        .toList();

    // Firestore bir yazma grubunda en fazla 500 işlem kabul eder.
    for (var i = 0; i < fresh.length; i += 400) {
      final batch = db.batch();
      for (final w in fresh.skip(i).take(400)) {
        batch.set(_words.doc(), {
          ...w.toMap(),
          'createdBy': uid,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
      _bumpWordsVersion(batch);
      await batch.commit();
    }
    return (added: fresh.length, skipped: words.length - fresh.length);
  }

  static List<QuizDef> _toQuizzes(QuerySnapshot<Map<String, dynamic>> s) {
    final list = s.docs.map((d) => QuizDef.fromMap(d.data(), id: d.id)).toList()
      ..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    return list;
  }

  /// Öğrenciler yalnızca yayınlanmış quizleri görebilir.
  Future<List<QuizDef>> loadPublishedQuizzes() async =>
      _toQuizzes(await _quizzes.where('published', isEqualTo: true).get());

  /// Tüm quizler (öğretmen/admin).
  Stream<List<QuizDef>> watchQuizzes() => _quizzes.snapshots().map(_toQuizzes);

  Future<void> saveQuiz(QuizDef quiz, {required String uid}) {
    if (quiz.id.isEmpty) {
      return _quizzes.add({
        ...quiz.toMap(),
        'createdBy': uid,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    return _quizzes.doc(quiz.id).update(quiz.toMap());
  }

  Future<void> deleteQuiz(String id) => _quizzes.doc(id).delete();
}

/// Oturum açmış kullanıcının profili, rolü ve sınıfı.
class AccountRepository {
  AccountRepository(this.db);

  final FirebaseFirestore db;

  DocumentReference<Map<String, dynamic>> _user(String uid) =>
      db.collection(Paths.users).doc(uid);

  /// Profil belgesi yoksa oluşturur (ilk girişte).
  Future<void> ensureProfile({
    required String uid,
    required String email,
  }) async {
    final doc = await _user(uid).get();
    if (doc.exists) return;
    await _user(uid).set({
      'email': email,
      'displayName': '',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<UserProfile?> watchProfile(String uid) => _user(uid)
      .snapshots()
      .map((d) => d.exists ? UserProfile.fromMap(d.data()!, uid: uid) : null);

  Future<void> setDisplayName(String uid, String name) =>
      _user(uid).update({'displayName': name.trim()});

  Stream<Role> watchRole(String uid) => db
      .collection(Paths.roles)
      .doc(uid)
      .snapshots()
      .map((d) => Role.parse(d.data()?['role']));

  Future<Role> loadRole(String uid) async => Role.parse(
    (await db.collection(Paths.roles).doc(uid).get()).data()?['role'],
  );

  Future<ClassRoom?> loadClass(String classId) async {
    final d = await db.collection(Paths.classes).doc(classId).get();
    return d.exists ? ClassRoom.fromMap(d.data()!, id: d.id) : null;
  }

  /// Öğrenciyi katılma koduyla sınıfa ekler.
  Future<ClassRoom> joinClass({
    required String uid,
    required String code,
  }) async {
    final normalized = code.trim().toUpperCase();
    if (normalized.isEmpty) throw const AppFailure('Sınıf kodunu yaz.');
    final room = await loadClass(normalized);
    if (room == null) throw const AppFailure('Bu kodla bir sınıf bulunamadı.');
    await _user(uid).update({'classId': normalized});
    return room;
  }

  Future<void> leaveClass(String uid) => _user(uid).update({'classId': null});
}

/// Öğrencinin kendi quiz sonuçları.
class ProgressRepository {
  ProgressRepository(this.db);

  final FirebaseFirestore db;

  CollectionReference<Map<String, dynamic>> _results(String uid) =>
      db.collection(Paths.users).doc(uid).collection(Paths.quizResults);

  Future<void> saveQuizResult({
    required String uid,
    required int score,
    required int total,
    List<String> wrongWords = const [],
    String? quizId,
    String? quizTitle,
    String? classId,
  }) => _results(uid).add({
    'score': score,
    'total': total,
    'createdAt': FieldValue.serverTimestamp(),
    'wrongWords': wrongWords.take(100).toList(),
    'quizId': ?quizId,
    'quizTitle': ?quizTitle,
    'classId': ?classId,
  });

  Stream<List<QuizResult>> watchResults(String uid, {int limit = 20}) =>
      _results(uid)
          .orderBy('createdAt', descending: true)
          .limit(limit)
          .snapshots()
          .map((s) => s.docs.map(QuizResult.fromDoc).toList());
}

/// Admin paneline özel işlemler: sınıflar, kullanıcılar, roller, istatistikler.
class AdminRepository {
  AdminRepository(this.db, {Random? random})
    : _random = random ?? Random.secure();

  final FirebaseFirestore db;
  final Random _random;

  CollectionReference<Map<String, dynamic>> get _classes =>
      db.collection(Paths.classes);

  // ---- Sınıflar ----

  /// Admin için tüm sınıflar; öğretmen için yalnızca kendi sınıfları.
  Stream<List<ClassRoom>> watchClasses({String? teacherId}) {
    Query<Map<String, dynamic>> q = _classes;
    if (teacherId != null) q = q.where('teacherId', isEqualTo: teacherId);
    return q.snapshots().map(
      (s) => s.docs.map((d) => ClassRoom.fromMap(d.data(), id: d.id)).toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())),
    );
  }

  /// Karışması kolay harfler (0/O, 1/I) çıkarılmış katılma kodu alfabesi.
  static const _codeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  String _newCode() => List.generate(
    6,
    (_) => _codeAlphabet[_random.nextInt(_codeAlphabet.length)],
  ).join();

  /// Yeni sınıf açar ve katılma kodunu döner.
  Future<String> createClass({
    required String name,
    required String teacherId,
  }) async {
    for (var attempt = 0; attempt < 5; attempt++) {
      final code = _newCode();
      final ref = _classes.doc(code);
      final created = await db.runTransaction((tx) async {
        if ((await tx.get(ref)).exists) return false;
        tx.set(ref, {
          'name': name.trim(),
          'teacherId': teacherId,
          'createdAt': FieldValue.serverTimestamp(),
        });
        return true;
      });
      if (created) return code;
    }
    throw const AppFailure('Sınıf kodu üretilemedi, tekrar deneyin.');
  }

  Future<void> renameClass(String id, String name) =>
      _classes.doc(id).update({'name': name.trim()});

  Future<void> deleteClass(String id) => _classes.doc(id).delete();

  // ---- Kullanıcılar ve roller ----

  static List<UserProfile> _toProfiles(QuerySnapshot<Map<String, dynamic>> s) =>
      s.docs.map((d) => UserProfile.fromMap(d.data(), uid: d.id)).toList()
        ..sort(
          (a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()),
        );

  /// Tüm kullanıcılar (yalnızca admin).
  Stream<List<UserProfile>> watchAllUsers() =>
      db.collection(Paths.users).snapshots().map(_toProfiles);

  /// Bir sınıfın öğrencileri.
  Stream<List<UserProfile>> watchClassStudents(String classId) => db
      .collection(Paths.users)
      .where('classId', isEqualTo: classId)
      .snapshots()
      .map(_toProfiles);

  /// uid -> rol (yalnızca öğretmen/admin olanlar; listede olmayan öğrencidir).
  Stream<Map<String, Role>> watchRoles() => db
      .collection(Paths.roles)
      .snapshots()
      .map((s) => {for (final d in s.docs) d.id: Role.parse(d.data()['role'])});

  Future<void> setRole(String uid, Role role) {
    final ref = db.collection(Paths.roles).doc(uid);
    return role == Role.student ? ref.delete() : ref.set({'role': role.name});
  }

  Future<void> moveStudent(String uid, String? classId) =>
      db.collection(Paths.users).doc(uid).update({'classId': classId});

  // ---- Sonuçlar ve sayılar ----

  /// En yeni quiz sonuçları. [classId] verilirse yalnızca o sınıfın sonuçları
  /// (öğretmen için zorunlu; admin için null = tüm okul).
  Stream<List<QuizResult>> watchRecentResults({
    String? classId,
    int limit = 500,
  }) {
    Query<Map<String, dynamic>> q = db.collectionGroup(Paths.quizResults);
    if (classId != null) q = q.where('classId', isEqualTo: classId);
    return q
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((s) => s.docs.map(QuizResult.fromDoc).toList());
  }

  /// Bir öğrencinin son sonuçları. Öğretmen [classId] vermelidir: güvenlik
  /// kuralları yalnızca kendi sınıfına ait sonuçları okumasına izin verir.
  Stream<List<QuizResult>> watchStudentResults(
    String uid, {
    String? classId,
    int limit = 50,
  }) {
    Query<Map<String, dynamic>> q = db
        .collection(Paths.users)
        .doc(uid)
        .collection(Paths.quizResults);
    if (classId != null) q = q.where('classId', isEqualTo: classId);
    return q
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((s) => s.docs.map(QuizResult.fromDoc).toList());
  }
}
