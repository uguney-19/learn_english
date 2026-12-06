# Veritabanı şeması (PostgreSQL / Supabase)

`schema.sql`, uygulamanın Firebase (Firestore) yapısının ilişkisel karşılığıdır:
tablolar, kısıtlar, dizinler ve `firestore.rules`'un RLS politikalarına çevrilmiş hali.

| Firestore | PostgreSQL |
|---|---|
| `roles/{uid}` | `user_roles` |
| `users/{uid}` | `profiles` (yeni kullanıcıda otomatik açılır) |
| `classes/{code}` | `classes` (birincil anahtar = katılma kodu) |
| `words/{id}` | `words` |
| `quizzes/{id}` | `quizzes` |
| `quizzes.wordIds[]` | `quiz_words` (sıralı, en çok 100) |
| `quizzes.classIds[]` | `quiz_classes` (satır yoksa herkese açık) |
| `users/{uid}/quizResults/{id}` | `quiz_results` |
| `meta/content` | `content_meta` (kelime değişince tetikleyici artırır) |

Kimlik doğrulama için Supabase Auth (`auth.users`, `auth.uid()`) varsayılır.
Supabase'te kurmak için `schema.sql`'in tamamını boş bir projenin SQL
düzenleyicisinde bir kez çalıştırın; ardından ilk admini dosyanın sonundaki
komutla ekleyin.

## Test

Yerel bir PostgreSQL'e (Supabase gerekmez) kurup 102 RLS/kısıt testini çalıştırır:

```bash
PGHOST=localhost PGUSER=postgres database/test/run.sh
```

`test/supabase_stub.sql`, Supabase'in `auth` şemasını taklit eder; gerçek
projede çalıştırmayın.
