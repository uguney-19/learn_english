# Firebase → Supabase aktarımı

Firestore ve Firebase Auth verilerini `database/schema.sql` şemasıyla kurulmuş
**boş** bir Supabase veritabanına aktarır. `.github/workflows/firestore-export.yml`
ile GitHub Actions'ta çalışır; veriler dosyaya ya da günlüğe yazılmaz.

- `firebase.mjs` – Firebase'den okur (yalnızca okuma)
- `transform.mjs` – şemaya uygun satırlara çevirir (`node --test` ile test edilir)
- `supabase.mjs` – tek işlemde yazar; Supabase boş değilse durur
- `migrate.mjs` – hepsini çalıştırır

Kullanıcılar şifresiz aktarılır (Firebase şifreleri Supabase'e taşınamaz);
uygulama Supabase'e geçince herkes "Şifremi unuttum" ile yeni şifre belirler.
Eski Firebase kimliği `auth.users.raw_app_meta_data.firebase_uid` içinde durur.

Gereken GitHub Secrets: `FIREBASE_SERVICE_ACCOUNT`, `SUPABASE_DB_URL`
(GitHub Actions IPv6 desteklemediği için Supabase'in **Session pooler** adresi).
