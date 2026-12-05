// Firebase projesi: learning-english-cb070.
// Bu anahtarlar gizli değildir; veriyi koruyan firestore.rules kurallarıdır.
//
// Web ve Windows, Firebase konsolundaki web uygulamasının ayarlarını kullanır.
// Android ve iOS için kendi bilgisayarınızda
//   flutterfire configure --project=learning-english-cb070 --platforms=android,ios,windows,web
// çalıştırın; bu dosyayı tüm platformlar için yeniden yazar. O zamana kadar
// Android/iOS'ta uygulama örnek kelimelerle çevrimdışı modda açılır.

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    return switch (defaultTargetPlatform) {
      TargetPlatform.windows => web,
      _ => throw UnsupportedError(
        '$defaultTargetPlatform için Firebase henüz yapılandırılmadı: '
        '`flutterfire configure` çalıştırın.',
      ),
    };
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyCxCF7eCK7r86wCMpfbQgqQ05kY_nX3ZDc',
    appId: '1:95410073617:web:816fb5240bd4d1777581b0',
    messagingSenderId: '95410073617',
    projectId: 'learning-english-cb070',
    authDomain: 'learning-english-cb070.firebaseapp.com',
    storageBucket: 'learning-english-cb070.firebasestorage.app',
    measurementId: 'G-G1NBWVGVTY',
  );
}
