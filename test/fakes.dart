import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:learn_core/learn_core.dart';
import 'package:learn_english/services/app_services.dart';
import 'package:learn_english/services/auth_service.dart';

const testWords = [
  Word(
    english: 'apple',
    turkish: 'elma',
    example: 'I eat an apple.',
    level: 'A1',
    category: 'Yiyecek',
  ),
  Word(
    english: 'book',
    turkish: 'kitap',
    example: 'I read a book.',
    level: 'A1',
    category: 'Okul',
  ),
  Word(
    english: 'house',
    turkish: 'ev',
    example: 'This is my house.',
    level: 'A2',
    category: 'Ev',
  ),
  Word(
    english: 'water',
    turkish: 'su',
    example: 'I drink water.',
    level: 'A2',
    category: 'Yiyecek',
  ),
];

/// Sahte Firestore'a test kelimelerini (kimlikleri w0..w3) yazar.
Future<FakeFirebaseFirestore> seededDb({List<Word> words = testWords}) async {
  final db = FakeFirebaseFirestore();
  for (var i = 0; i < words.length; i++) {
    await db.collection('words').doc('w$i').set(words[i].toMap());
  }
  return db;
}

AppServices onlineServices(FakeAuthService auth, FakeFirebaseFirestore db) =>
    AppServices(auth: auth, db: db);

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
