# learn_english

Öğrencilerin İngilizce öğrenmesi için Android, iOS ve Windows'ta çalışan bir Flutter uygulaması.
Arka uç Supabase (Auth + PostgreSQL); öğretmen ve adminler için ayrı bir web yönetim paneli
(`admin/`) vardır. Ortak modeller ve Supabase kodu `packages/learn_core` içindedir. İki web
uygulaması Firebase Hosting'de yayınlanır.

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

## Supabase kurulumu

Proje adresi ve herkese açık (publishable) anahtar `packages/learn_core/lib/src/supabase_config.dart`
içindedir; bu anahtar istemcide bulunmak üzere tasarlanmıştır, veriyi veritabanındaki satır
düzeyi güvenlik (RLS) kuralları korur. Başka bir projeye bağlanmak için:
`flutter run --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_KEY=...`.
Sunucuya ulaşılamazsa öğrenci uygulaması giriş istemeden, örnek kelimelerle
**çevrimdışı modda** açılır.

Veritabanı şeması ve testleri `database/` içindedir (bkz. `database/README.md`).

### Supabase panelinde bir kez yapılacaklar

1. **Authentication → URL Configuration**: *Site URL* =
   `https://learning-english-cb070-app.web.app`; *Redirect URLs* listesine
   `https://learning-english-cb070-app.web.app/**` ve `https://learning-english-cb070.web.app/**`.
   (E-posta onayı ve şifre sıfırlama bağlantıları kullanıcıyı geldiği uygulamaya döndürür.)
2. **Authentication → Emails → SMTP Settings**: kendi e-posta servisinizi bağlayın. Supabase'in
   yerleşik e-postası yalnızca proje ekibinin adreslerine ve saatte birkaç e-posta gönderir.
3. **Authentication → Providers → Email**: *Confirm email* açık; şifre en az 8 karakter,
   küçük harf, büyük harf ve rakam (uygulamadaki kural `kPasswordRule` ile aynı olmalı).

### İlk admini atama

Roller `user_roles` tablosundadır ve yalnızca bir admin değiştirebilir. İlk admini elle atayın:
panelin giriş sayfasında **Oluştur** ile hesap açın, e-postadaki bağlantıyla onaylayın, sonra
Supabase **SQL Editor**'da:

```sql
insert into public.user_roles (user_id, role)
select id, 'admin' from auth.users where email = 'sizin@adresiniz.com';
```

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
flutter build web          # çıktı: admin/build/web
```

### Otomatik yayın (GitHub Actions)

`.github/workflows/deploy.yml`, `main` ya da `claude/cloud-environment-setup-2szxll`
dalına her gönderimde testleri çalıştırır, iki web uygulamasını derler ve şunları yükler:
öğrenci uygulaması → **https://learning-english-cb070-app.web.app**,
yönetim paneli → **https://learning-english-cb070.web.app** (Firebase Hosting).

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

Tablolar ve erişim kuralları `database/schema.sql` içindedir: öğrenci yalnızca kendi verisini,
öğretmen yalnızca kendi sınıfının öğrencilerini ve sonuçlarını görür. Eski Firestore
kuralları (`firestore.rules`, `firestore-tests/`) yalnızca geçmiş için duruyor.

## Testler

```bash
flutter test                                  # öğrenci uygulaması
(cd packages/learn_core && flutter test)      # ortak paket
(cd admin && flutter test)                    # yönetim paneli
PGHOST=... PGUSER=postgres database/test/run.sh  # veritabanı kuralları (yerel PostgreSQL)
```
