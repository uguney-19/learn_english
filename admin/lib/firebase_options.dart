// Firebase projesi: learning-english-cb070 (web uygulaması).
// Bu anahtarlar gizli değildir; veriyi koruyan firestore.rules kurallarıdır.
// `flutterfire configure --platforms=web` bu dosyayı yeniden yazabilir.

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show kIsWeb;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    throw UnsupportedError('Yönetim paneli yalnızca web için yapılandırıldı.');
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
