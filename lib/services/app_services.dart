import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:learn_core/learn_core.dart';

import 'auth_service.dart';

/// Uygulamanın kullandığı servisler.
///
/// Firebase yapılandırılmamışsa [auth] ve [db] null olur ve uygulama
/// giriş ekranı olmadan, örnek kelimelerle çevrimdışı çalışır.
class AppServices {
  AppServices({
    required AuthService this.auth,
    required FirebaseFirestore this.db,
  }) : content = ContentRepository(db),
       account = AccountRepository(db),
       progress = ProgressRepository(db);

  const AppServices.offline()
    : auth = null,
      db = null,
      content = null,
      account = null,
      progress = null;

  final AuthService? auth;
  final FirebaseFirestore? db;
  final ContentRepository? content;
  final AccountRepository? account;
  final ProgressRepository? progress;

  bool get isOnline => auth != null;
}
