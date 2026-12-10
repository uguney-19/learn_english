# Claude için çalışma talimatları

## Kullanıcı

- Kod bilmeyen, çok platformlu (Android, iOS, Web, Windows) uygulama ve oyun geliştiricisi.
- Görsel kaliteye ve ayrıntıya çok önem verir. Üretilen kod ve görseller bu vizyona uygun olmalı.
- Kullandığı teknolojiler: web için React/Next.js, mobil için React Native/Flutter, oyunlar için Unity/Godot.

## İletişim

- Her zaman Türkçe yaz; İngilizceye dönme.
- Sade bir dille anlat. Karmaşık kodu göstermek yerine "bu parça şu işe yarıyor" diye özetle.
- Ekranlarda değişiklik yaptığında ekran görüntüsü alıp göster.

## Kurallar

- Emin olmadığın bir kütüphaneyi kullanma. Yalnızca projede zaten kullanılan ya da belgesini doğruladığın kütüphaneleri seç; şüphede kalırsan önce sor.
- Her büyük değişiklikten önce sade bir plan yaz ve onay al.
- Küçük düzeltmeleri ve onaylanmış işleri sormadan yayınla (aşağıdaki "Yayın").
- Canlı veritabanında veri silme ya da değiştirme gibi geri alınması zor işlemlerden önce mutlaka sor.
- Gizli bilgileri (Google Client Secret, veritabanı adresi/şifresi) sohbete yazdırma, dosyaya koyma. Bunlar yalnız Supabase panelinde ve GitHub Secrets'ta durur.
- Öğrencilerin kişisel verilerini oturum üzerinden taşıma.
- Force-push ya da geçmişi yeniden yazma yok. PR yalnız istenince açılır.

## Proje

- Öğrenci uygulaması (Flutter, kök dizin) ve yönetim paneli (`admin/`, Flutter web); ortak kod `packages/learn_core`.
- Arka uç Supabase. Veritabanı şeması `database/schema.sql`, canlıya uygulanan ekler `database/migrations/`.
- Figma tasarımlarını koda aktarma kuralları: `docs/FIGMA_TASARIM_KURALLARI.md`.
- Yalnızca Google ile giriş. Sınıfı olmayan öğrenci 6 haneli sınıf kodunu girmeden uygulamaya giremez.

## Test

- `flutter test` ve `flutter analyze`: kök dizinde, `admin/` ve `packages/learn_core` içinde ayrı ayrı.
- Veritabanı testleri yerel PostgreSQL ile: `database/test/run.sh` (canlı projeye karşı çalıştırma).

## Yayın

- `.github/workflows/deploy.yml` ("Yayınla") `main` ve çalışma dalına her push'ta testleri çalıştırır ve iki siteyi Firebase Hosting'e yayınlar.
- Yalnız kaydedip yayınlamamak için commit mesajına `[skip ci]` ekle.
