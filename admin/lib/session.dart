import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:learn_core/learn_core.dart';

/// Panele giriş yapmış öğretmen ya da adminin oturumu ve kullandığı servisler.
class AdminSession {
  AdminSession({
    required this.auth,
    required this.db,
    required this.uid,
    required this.email,
    required this.role,
  }) : content = ContentRepository(db),
       account = AccountRepository(db),
       admin = AdminRepository(db);

  final FirebaseAuth auth;
  final FirebaseFirestore db;
  final String uid;
  final String email;
  final Role role;

  final ContentRepository content;
  final AccountRepository account;
  final AdminRepository admin;

  bool get isAdmin => role == Role.admin;

  /// Admin her kaydı, öğretmen yalnızca kendi eklediğini düzenleyebilir.
  bool canEdit(String? createdBy) => isAdmin || createdBy == uid;

  Future<void> signOut() => auth.signOut();
}
