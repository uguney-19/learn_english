import 'package:firebase_auth/firebase_auth.dart';

/// Giriş yapmış öğrenci.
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

/// E-posta/şifre ile kimlik doğrulama. Testlerde sahte bir sürümüyle değiştirilir.
abstract class AuthService {
  Stream<AppUser?> authStateChanges();
  Future<void> signIn({required String email, required String password});
  Future<void> register({required String email, required String password});
  Future<void> sendPasswordReset(String email);
  Future<void> signOut();
}

class FirebaseAuthService implements AuthService {
  FirebaseAuthService([FirebaseAuth? auth])
    : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

  @override
  Stream<AppUser?> authStateChanges() => _auth.authStateChanges().map(
    (u) => u == null ? null : AppUser(uid: u.uid, email: u.email),
  );

  @override
  Future<void> signIn({required String email, required String password}) =>
      _guard(
        () => _auth.signInWithEmailAndPassword(
          email: email.trim(),
          password: password,
        ),
      );

  @override
  Future<void> register({required String email, required String password}) =>
      _guard(
        () => _auth.createUserWithEmailAndPassword(
          email: email.trim(),
          password: password,
        ),
      );

  @override
  Future<void> sendPasswordReset(String email) =>
      _guard(() => _auth.sendPasswordResetEmail(email: email.trim()));

  @override
  Future<void> signOut() => _auth.signOut();

  Future<void> _guard(Future<Object?> Function() action) async {
    try {
      await action();
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(authErrorMessage(e.code));
    }
  }
}

/// Firebase hata kodunu öğrenciye gösterilecek Türkçe mesaja çevirir.
String authErrorMessage(String code) => switch (code) {
  'invalid-email' => 'E-posta adresi geçersiz.',
  'invalid-credential' ||
  'wrong-password' ||
  'user-not-found' => 'E-posta veya şifre hatalı.',
  'user-disabled' => 'Bu hesap devre dışı bırakılmış.',
  'email-already-in-use' => 'Bu e-posta ile zaten bir hesap var.',
  'weak-password' => 'Şifre en az 6 karakter olmalı.',
  'too-many-requests' =>
    'Çok fazla deneme yapıldı. Biraz sonra tekrar deneyin.',
  'network-request-failed' => 'İnternet bağlantısı yok gibi görünüyor.',
  'operation-not-allowed' =>
    'E-posta ile giriş Firebase konsolunda etkin değil.',
  _ => 'Bir hata oluştu ($code). Lütfen tekrar deneyin.',
};
