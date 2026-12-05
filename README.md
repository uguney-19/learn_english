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

Uygulama Firebase Authentication (e-posta/şifre) ve Cloud Firestore kullanır.
Firebase ayarları yapılmadan da çalışır: `lib/firebase_options.dart` bir yer tutucudur
ve uygulama bu durumda giriş istemeden, örnek kelimelerle **çevrimdışı modda** açılır.

### 1. Firebase konsolunda (https://console.firebase.google.com)

1. Bir proje oluşturun (ya da var olanı seçin).
2. **Authentication → Sign-in method → Email/Password**'ü etkinleştirin.
3. **Firestore Database → Create database** ile veritabanını oluşturun
   (bölge örn. `eur3`; "production mode" seçin, kuralları aşağıda yüklüyoruz).

### 2. Kendi bilgisayarınızda (depo klasöründe)

```bash
npm install -g firebase-tools
firebase login
dart pub global activate flutterfire_cli
flutterfire configure --project=<firebase-proje-kimliği> \
  --platforms=android,ios,windows,web
firebase deploy --only firestore:rules --project=<firebase-proje-kimliği>
```

- `flutterfire configure`, `lib/firebase_options.dart` yer tutucusunu gerçek ayarlarla
  değiştirir ve Android/iOS yapılandırma dosyalarını ekler. Bu dosyalardaki anahtarlar
  gizli değildir (istemci kimlikleridir); depoya gönderilebilir. Veriyi koruyan,
  `firestore.rules` dosyasındaki güvenlik kurallarıdır.
- `firebase deploy`, `firestore.rules` kurallarını projeye yükler.

Ardından değişiklikleri commit edip gönderin; uygulama açılışta giriş ekranını gösterir.

### Veri yapısı

| Yol | İçerik | Kim erişir |
|---|---|---|
| `words/{id}` | `english`, `turkish`, `example` (metin) | Giriş yapan herkes okur; yalnızca konsoldan eklenir |
| `users/{uid}/quizResults/{id}` | `score`, `total` (tam sayı), `createdAt` (sunucu zamanı) | Öğrenci yalnızca kendi sonuçlarını okur ve ekler; değiştirilemez, silinemez |

`words` koleksiyonunda 2'den az geçerli kelime varsa uygulama yerleşik örnek listeyi kullanır.
Kelimeleri Firebase konsolunda **Firestore → words → Add document** ile ekleyebilirsiniz.

### Güvenlik kuralı testleri

Kurallar, Firebase emülatöründe test edilir (Java 21 ve Node.js gerekir):

```bash
cd firestore-tests
npm install
npm test
```
