import 'dart:convert';

import 'models.dart';

/// Kullanıcıya gösterilecek Türkçe mesajı taşıyan hata.
class AppFailure implements Exception {
  const AppFailure(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Giriş yapmış kullanıcı.
class AppUser {
  const AppUser({required this.uid, required this.email});

  final String uid;
  final String? email;
}

/// Kullanıcıya gösterilecek Türkçe mesajı taşıyan kimlik doğrulama hatası.
class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// E-posta/şifre ile kimlik doğrulama.
abstract interface class AuthService {
  AppUser? get currentUser;

  /// Önce şimdiki kullanıcıyı, sonra her değişikliği verir.
  Stream<AppUser?> authStateChanges();

  Future<void> signIn({required String email, required String password});

  /// Hesap açar. E-posta onayı gerekiyorsa (oturum açılmadıysa) true döner.
  Future<bool> register({required String email, required String password});

  /// Şifre sıfırlama bağlantısı gönderir.
  Future<void> sendPasswordReset(String email);

  /// Kullanıcı şifre sıfırlama bağlantısıyla geldi; yeni şifre istenmeli.
  bool get passwordRecoveryPending;

  /// [passwordRecoveryPending] her değiştiğinde yeni değeri verir.
  Stream<bool> passwordRecoveryChanges();

  /// Giriş yapmış kullanıcının şifresini değiştirir (sıfırlamayı bitirir).
  Future<void> updatePassword(String password);

  /// Yeni şifre ekranından vazgeçildi.
  void dismissPasswordRecovery();

  Future<void> signOut();
}

/// Kelimeler ve hazır quizler.
abstract interface class ContentRepository {
  /// Tüm kelimeler (İngilizcesine göre sıralı).
  Future<List<Word>> loadWords();

  Stream<List<Word>> watchWords();

  /// Kelime listesinin sürümü: her kelime değişikliğinde veritabanı artırır.
  /// Öğrenci uygulaması sürüm aynıysa kelimeleri yeniden indirmez.
  Future<int> wordsVersion();

  Future<void> addWord(Word word, {required String uid});
  Future<void> updateWord(Word word);
  Future<void> deleteWord(String id);

  /// Kelimeleri toplu ekler. İngilizcesi (büyük/küçük harf farkı gözetmeden)
  /// zaten kayıtlı olanlar atlanır. Eklenen ve atlanan sayısını döner.
  Future<({int added, int skipped})> importWords(
    List<Word> words, {
    required String uid,
  });

  /// Kullanıcının görebildiği yayınlanmış quizler (öğrenci: yalnız herkese
  /// ya da kendi sınıfına açık olanlar).
  Future<List<QuizDef>> loadPublishedQuizzes();

  /// Tüm quizler (öğretmen/admin).
  Stream<List<QuizDef>> watchQuizzes();

  /// Yeni quizi ekler ya da var olanı günceller; quizin kimliğini döner.
  Future<String> saveQuiz(QuizDef quiz, {required String uid});
  Future<void> deleteQuiz(String id);
}

/// Oturum açmış kullanıcının profili, rolü ve sınıfı.
abstract interface class AccountRepository {
  Stream<UserProfile?> watchProfile(String uid);
  Future<void> setDisplayName(String uid, String name);
  Stream<Role> watchRole(String uid);
  Future<Role> loadRole(String uid);
  Future<ClassRoom?> loadClass(String classId);

  /// Öğrenciyi katılma koduyla sınıfa ekler.
  Future<ClassRoom> joinClass({required String uid, required String code});
  Future<void> leaveClass(String uid);
}

/// Öğrencinin kendi quiz sonuçları.
abstract interface class ProgressRepository {
  /// Sonucun sınıfı ve zamanı sunucuda, öğrencinin profilinden yazılır.
  Future<void> saveQuizResult({
    required String uid,
    required int score,
    required int total,
    List<String> wrongWords = const [],
    String? quizId,
    String? quizTitle,
  });

  Stream<List<QuizResult>> watchResults(String uid, {int limit = 20});
}

/// Admin paneline özel işlemler: sınıflar, kullanıcılar, roller, istatistikler.
abstract interface class AdminRepository {
  /// Admin için tüm sınıflar; öğretmen için yalnızca kendi sınıfları.
  Stream<List<ClassRoom>> watchClasses({String? teacherId});

  /// Yeni sınıf açar ve katılma kodunu döner.
  Future<String> createClass({required String name, required String teacherId});
  Future<void> renameClass(String id, String name);
  Future<void> deleteClass(String id);

  /// Tüm kullanıcılar (yalnızca admin).
  Stream<List<UserProfile>> watchAllUsers();

  /// Bir sınıfın öğrencileri.
  Stream<List<UserProfile>> watchClassStudents(String classId);

  /// uid -> rol (yalnızca öğretmen/admin olanlar; listede olmayan öğrencidir).
  Stream<Map<String, Role>> watchRoles();
  Future<void> setRole(String uid, Role role);
  Future<void> moveStudent(String uid, String? classId);

  /// En yeni quiz sonuçları. [classId] verilirse yalnızca o sınıfın sonuçları
  /// (öğretmen için zorunlu; admin için null = tüm okul).
  Stream<List<QuizResult>> watchRecentResults({
    String? classId,
    int limit = 500,
  });

  /// Bir öğrencinin son sonuçları. Öğretmen [classId] vermelidir: yalnızca
  /// kendi sınıfına ait sonuçları görebilir.
  Stream<List<QuizResult>> watchStudentResults(
    String uid, {
    String? classId,
    int limit = 50,
  });
}

/// Uygulamaların kullandığı tüm servisler: Supabase ya da testte bellek içi.
abstract interface class Backend {
  AuthService get auth;
  ContentRepository get content;
  AccountRepository get account;
  ProgressRepository get progress;
  AdminRepository get admin;
}

/// Ad ve listeler için büyük/küçük harf duyarsız sıralama.
int compareLabels(String a, String b) =>
    a.toLowerCase().compareTo(b.toLowerCase());

/// Kelimeleri cihazda saklayıp yalnızca sunucudaki sürüm değişince yeniden
/// indirir. [read]/[write] önbellek metnini okur/yazar (ör. SharedPreferences).
Future<({List<Word> words, bool fromCache})> loadWordsCached(
  ContentRepository content, {
  required Future<String?> Function() read,
  required Future<void> Function(String) write,
}) async {
  final version = await content.wordsVersion();
  try {
    final raw = await read();
    if (raw != null) {
      final data = jsonDecode(raw);
      if (data is Map && data['version'] == version && data['words'] is List) {
        final words = [
          for (final w in data['words'] as List)
            if (w is Map<String, dynamic>) Word.fromRow(w),
        ].whereType<Word>().toList();
        if (words.isNotEmpty) return (words: words, fromCache: true);
      }
    }
  } catch (_) {
    // Bozuk önbellek: sunucudan okunur.
  }
  final words = await content.loadWords();
  try {
    await write(
      jsonEncode({
        'version': version,
        'words': [for (final w in words) w.toJson()],
      }),
    );
  } catch (_) {
    // Önbelleğe yazılamazsa da kelimeler kullanılır.
  }
  return (words: words, fromCache: false);
}
