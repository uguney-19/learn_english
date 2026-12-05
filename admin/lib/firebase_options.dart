// YER TUTUCU DOSYA
//
// Bu dosya, admin/ klasöründe `flutterfire configure --platforms=web`
// çalıştırıldığında gerçek Firebase ayarlarıyla otomatik olarak yeniden yazılır.
// Ayrıntılar: ../README.md, "Admin paneli" bölümü.
//
// Panel o zamana kadar yalnızca yerel Firebase emülatörüyle çalışır:
//   flutter run -d chrome --dart-define=USE_EMULATOR=true

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    throw UnsupportedError(
      'Firebase henüz yapılandırılmadı: admin/ klasöründe `flutterfire configure` çalıştırın.',
    );
  }
}
