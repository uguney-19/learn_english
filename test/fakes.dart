import 'dart:async';

import 'package:learn_english/data/word.dart';
import 'package:learn_english/services/auth_service.dart';
import 'package:learn_english/services/progress_repository.dart';
import 'package:learn_english/services/word_repository.dart';

const testWords = [
  Word(english: 'apple', turkish: 'elma', example: 'I eat an apple.'),
  Word(english: 'book', turkish: 'kitap', example: 'I read a book.'),
  Word(english: 'house', turkish: 'ev', example: 'This is my house.'),
  Word(english: 'water', turkish: 'su', example: 'I drink water.'),
];

/// Bellekte çalışan sahte kimlik doğrulama: kayıtlı hesaplar e-posta -> şifre.
class FakeAuthService implements AuthService {
  FakeAuthService({Map<String, String>? accounts, AppUser? signedIn})
    : accounts = accounts ?? {},
      _current = signedIn;

  final Map<String, String> accounts;
  final resetRequests = <String>[];
  AppUser? _current;
  final _controller = StreamController<AppUser?>.broadcast();

  @override
  Stream<AppUser?> authStateChanges() async* {
    yield _current;
    yield* _controller.stream;
  }

  void _emit(AppUser? user) {
    _current = user;
    _controller.add(user);
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    if (accounts[email.trim()] != password) {
      throw AuthFailure(authErrorMessage('invalid-credential'));
    }
    _emit(AppUser(uid: 'uid-${email.trim()}', email: email.trim()));
  }

  @override
  Future<void> register({
    required String email,
    required String password,
  }) async {
    if (accounts.containsKey(email.trim())) {
      throw AuthFailure(authErrorMessage('email-already-in-use'));
    }
    accounts[email.trim()] = password;
    _emit(AppUser(uid: 'uid-${email.trim()}', email: email.trim()));
  }

  @override
  Future<void> sendPasswordReset(String email) async =>
      resetRequests.add(email.trim());

  @override
  Future<void> signOut() async => _emit(null);
}

class FakeWordRepository implements WordRepository {
  FakeWordRepository({this.words = testWords, this.fail = false});

  final List<Word> words;
  final bool fail;

  @override
  Future<List<Word>> loadWords() async {
    if (fail) throw Exception('çevrimdışı');
    return words;
  }
}

class FakeProgressRepository implements ProgressRepository {
  final saved = <({String uid, int score, int total})>[];
  final _controller = StreamController<List<QuizResult>>.broadcast();
  List<QuizResult> _results = const [];

  void setResults(List<QuizResult> results) {
    _results = results;
    _controller.add(results);
  }

  @override
  Future<void> saveQuizResult({
    required String uid,
    required int score,
    required int total,
  }) async {
    saved.add((uid: uid, score: score, total: total));
  }

  @override
  Stream<List<QuizResult>> watchResults(String uid, {int limit = 20}) async* {
    yield _results;
    yield* _controller.stream;
  }
}
