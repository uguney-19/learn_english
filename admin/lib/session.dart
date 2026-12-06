import 'package:learn_core/learn_core.dart';

/// Panele giriş yapmış öğretmen ya da adminin oturumu ve kullandığı servisler.
class AdminSession {
  AdminSession({
    required this.backend,
    required this.uid,
    required this.email,
    required this.role,
  });

  final Backend backend;
  final String uid;
  final String email;
  final Role role;

  ContentRepository get content => backend.content;
  AccountRepository get account => backend.account;
  AdminRepository get admin => backend.admin;

  bool get isAdmin => role == Role.admin;

  /// Admin her kaydı, öğretmen yalnızca kendi eklediğini düzenleyebilir.
  bool canEdit(String? createdBy) => isAdmin || createdBy == uid;

  Future<void> signOut() => backend.auth.signOut();
}
