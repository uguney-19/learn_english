// YER TUTUCU DOSYA
//
// Bu dosya `flutterfire configure` komutu çalıştırıldığında gerçek Firebase
// ayarlarıyla otomatik olarak yeniden yazılır. O zamana kadar uygulama
// Firebase olmadan, örnek kelimelerle çevrimdışı modda açılır.
// Ayrıntılar için README.md dosyasındaki "Firebase kurulumu" bölümüne bakın.

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    throw UnsupportedError(
      'Firebase henüz yapılandırılmadı: `flutterfire configure` çalıştırın.',
    );
  }
}
