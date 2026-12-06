import 'package:learn_core/learn_core.dart';

/// Uygulamanın kullandığı servisler.
///
/// Sunucu yapılandırılmamışsa hepsi null olur ve uygulama giriş ekranı
/// olmadan, örnek kelimelerle çevrimdışı çalışır.
class AppServices {
  AppServices(Backend backend)
    : auth = backend.auth,
      content = backend.content,
      account = backend.account,
      progress = backend.progress;

  const AppServices.offline()
    : auth = null,
      content = null,
      account = null,
      progress = null;

  final AuthService? auth;
  final ContentRepository? content;
  final AccountRepository? account;
  final ProgressRepository? progress;

  bool get isOnline => auth != null;
}
