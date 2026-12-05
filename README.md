# learn_english

Öğrencilerin İngilizce öğrenmesi için Android, iOS ve Windows'ta çalışan bir Flutter uygulaması.
Arka uç Firebase (Authentication + Cloud Firestore); öğretmen ve adminler için ayrı bir web
yönetim paneli (`admin/`) vardır. Ortak modeller ve Firestore kodu `packages/learn_core` içindedir.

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

Proje `learning-english-cb070` olarak bağlandı: web ayarları `lib/firebase_options.dart` ve
`admin/lib/firebase_options.dart` içinde, varsayılan proje `.firebaserc` içinde. Web ve Windows
hazır; Android ve iOS için aşağıdaki `flutterfire configure` komutunu çalıştırmanız yeterli.

```bash
npm install -g firebase-tools
firebase login
dart pub global activate flutterfire_cli

# Öğrenci uygulaması
flutterfire configure --project=<firebase-proje-kimliği> \
  --platforms=android,ios,windows,web

# Yönetim paneli (yalnızca web)
cd admin
flutterfire configure --project=<firebase-proje-kimliği> --platforms=web
cd ..

# Güvenlik kuralları ve dizinler
firebase deploy --only firestore --project=<firebase-proje-kimliği>
```

- `flutterfire configure`, `lib/firebase_options.dart` (ve `admin/lib/firebase_options.dart`)
  yer tutucusunu gerçek ayarlarla değiştirir. Bu dosyalardaki anahtarlar gizli değildir
  (istemci kimlikleridir); depoya gönderilebilir. Veriyi koruyan, `firestore.rules`
  dosyasındaki güvenlik kurallarıdır.
- `firebase deploy --only firestore`, `firestore.rules` kurallarını ve
  `firestore.indexes.json` dizinlerini yükler. Dizinlerin hazır olması birkaç dakika sürebilir.

### 3. İlk admini atama

Roller `roles/{uid}` belgelerinde tutulur ve yalnızca bir admin değiştirebilir. İlk admini
konsoldan elle atayın:

1. Panelin giriş sayfasında **Oluştur** ile hesap açın (ya da öğrenci uygulamasından).
2. Firebase konsolu → **Authentication → Users** listesinden hesabın **User UID**'sini kopyalayın.
3. **Firestore → Start collection** → koleksiyon `roles`, belge kimliği = UID,
   alan `role` (string) = `admin`.

Bundan sonra diğer öğretmenleri panelin **Kullanıcılar** sayfasından atarsınız.

## Yönetim paneli (`admin/`)

Öğretmen ve adminlerin kullandığı web paneli:

- **Genel Bakış**: öğrenci, kelime, quiz sayıları; son 14 günde çözülen quizler ve başarı
  grafiği; en çok yanlış yapılan kelimeler; seviyelere göre kelimeler; son sonuçlar.
  Öğretmen kendi sınıfını, admin tüm okulu ya da tek bir sınıfı görür.
- **Kelimeler**: ekleme, düzenleme, silme; seviye/kategori süzgeci; CSV ile toplu içe aktarma.
- **Quizler**: kelime seçerek hazır quiz; taslak ya da yayında. Öğrenciler yayındakileri görür.
- **Sınıflar**: sınıf açma; öğrenciler 6 haneli kodla uygulamadaki Profil sekmesinden katılır.
- **Öğrenciler**: öğrenci başına quiz sayısı, başarı, son sonuçlar ve yanlış kelimeler.
- **Kullanıcılar** (yalnızca admin): öğrenci / öğretmen / admin rolleri.

Öğretmen, kendi eklediği kelime ve quizleri düzenler; admin hepsini.

```bash
cd admin
flutter pub get
flutter run -d chrome
flutter build web          # çıktı: admin/build/web (ör. Firebase Hosting'e yüklenebilir)
```

### Otomatik yayın (GitHub Actions)

`.github/workflows/deploy.yml`, `main` ya da `claude/cloud-environment-setup-2szxll`
dalına her gönderimde testleri çalıştırır, iki web uygulamasını derler ve şunları yükler:
öğrenci uygulaması → **https://learning-english-cb070-app.web.app**,
yönetim paneli → **https://learning-english-cb070.web.app**, `firestore.rules`, `firestore.indexes.json`.

Bir kez yapılacak kurulum (yalnızca tarayıcı):

1. Firebase konsolu → ⚙️ Proje ayarları → **Hizmet hesapları** → **Yeni özel anahtar oluştur**.
   Bir JSON dosyası iner. Bu dosya gizlidir: kimseyle paylaşmayın, depoya eklemeyin.
2. Aynı sayfada hizmet hesabının e-postasını (`firebase-adminsdk-…@…iam.gserviceaccount.com`)
   not edin. Google Cloud konsolu → **IAM ve Yönetici → IAM** → bu hesabın satırında kalem
   simgesi → **Başka rol ekle** ile iki rol ekleyin → Kaydet:
   **Firebase Yöneticisi** (Firebase Admin) ve **Hizmet Kullanımı Tüketicisi** (Service Usage Consumer).
3. GitHub'da depo → **Settings → Secrets and variables → Actions → New repository secret**:
   ad `FIREBASE_SERVICE_ACCOUNT`, değer olarak JSON dosyasının tüm içeriği.
4. Depo → **Actions → Yayınla** → son çalıştırmada **Re-run jobs**
   (ya da dala yeni bir değişiklik gönderin).

Sır eklenmemişse iş akışı testleri ve derlemeyi yapar, yüklemeyi atlar.



İlk satır başlıktır; ayırıcı `;` ya da `,` olabilir (Excel'in Türkçe CSV'si de olur).
`english` ve `turkish` zorunludur, diğerleri isteğe bağlıdır. Seviye A1–C2 olmalıdır.

```csv
english;turkish;example;category;level
apple;elma;I eat an apple.;Yiyecek;A1
library;kütüphane;The library is quiet.;Okul;A2
```

Türkçe başlıklar da tanınır (`ingilizce;türkçe;örnek;kategori;seviye`). Zaten var olan
kelimeler atlanır; hatalı satırlar satır numarasıyla gösterilir.

### Veri yapısı

| Yol | İçerik |
|---|---|
| `roles/{uid}` | `role`: `teacher` ya da `admin` (belge yoksa öğrenci) |
| `users/{uid}` | `email`, `displayName`, `classId?`, `createdAt` |
| `classes/{KOD}` | `name`, `teacherId`, `createdAt` — belge kimliği katılma kodudur |
| `words/{id}` | `english`, `turkish`, `example`, `category`, `level`, `createdBy` |
| `quizzes/{id}` | `title`, `description`, `wordIds`, `level`, `published`, `createdBy` |
| `users/{uid}/quizResults/{id}` | `score`, `total`, `wrongWords`, `quizId?`, `quizTitle?`, `classId?`, `createdAt` |

Ayrıntılı erişim kuralları `firestore.rules` içindedir: öğrenci yalnızca kendi verisini,
öğretmen yalnızca kendi sınıfının öğrencilerini ve sonuçlarını görür.

## Emülatörle deneme (Firebase projesi olmadan)

Java 21 ve Node.js gerekir.

```bash
cd firestore-tests && npm install
npm run emulators          # 1. terminal: auth + firestore emülatörü
npm run seed               # 2. terminal: örnek okul verisi
cd ../admin
flutter run -d chrome --dart-define=USE_EMULATOR=true
```

Örnek hesaplar (şifre `sifre123`): `admin@okul.com` (admin), `ayse@okul.com` ve
`mehmet@okul.com` (öğretmen), `ali@ogrenci.com` vb. (öğrenci).

## Testler

```bash
flutter test                                  # öğrenci uygulaması
(cd packages/learn_core && flutter test)      # ortak paket
(cd admin && flutter test)                    # yönetim paneli
(cd firestore-tests && npm test)              # güvenlik kuralları (emülatörde)
```
