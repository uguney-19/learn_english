import 'auth_service.dart';
import 'progress_repository.dart';
import 'word_repository.dart';

/// Uygulamanın kullandığı servisler.
///
/// Firebase yapılandırılmamışsa [auth] ve [progress] null olur ve uygulama
/// giriş ekranı olmadan, örnek kelimelerle çevrimdışı çalışır.
class AppServices {
  const AppServices({required this.words, this.auth, this.progress});

  const AppServices.offline()
    : words = const LocalWordRepository(),
      auth = null,
      progress = null;

  final WordRepository words;
  final AuthService? auth;
  final ProgressRepository? progress;

  bool get isOnline => auth != null;
}
