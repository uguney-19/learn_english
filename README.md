# learn_english

Öğrencilerin İngilizce öğrenmesi için Android, iOS ve Windows'ta çalışan bir Flutter uygulaması.
Arka uç olarak Firebase (Authentication + Cloud Firestore) kullanılacak.

## Gereksinimler

- Flutter (stable kanal)
- Android için: Android SDK
- iOS için: macOS + Xcode
- Windows için: Windows + Visual Studio ("Desktop development with C++")

## Çalıştırma

```bash
flutter pub get
flutter run            # bağlı cihaz / emülatör
flutter test
flutter build apk      # Android
flutter build ios      # macOS üzerinde
flutter build windows  # Windows üzerinde
```

## Firebase kurulumu

Firebase paketleri (`firebase_core`, `firebase_auth`, `cloud_firestore`) eklendi,
ancak uygulama henüz bir Firebase projesine bağlanmadı. Bağlamak için kendi bilgisayarınızda:

```bash
npm install -g firebase-tools
firebase login
dart pub global activate flutterfire_cli
flutterfire configure --project=<firebase-proje-kimliği>
```

Bu komut `lib/firebase_options.dart` dosyasını oluşturur. Ardından `main()` içinde
`Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform)` çağrılmalıdır.
