// Firebase -> Supabase tek seferlik aktarım. Veriler yalnızca bu işlemin
// belleğinden geçer; dosyaya ya da günlüğe yazılmaz (yalnızca sayılar yazılır).
//
// Gerekenler: GOOGLE_APPLICATION_CREDENTIALS (Firebase hizmet hesabı),
//             FIREBASE_PROJECT, SUPABASE_DB_URL.
import { randomUUID } from 'node:crypto';
import pg from 'pg';
import { readFirebase } from './firebase.mjs';
import { toRows } from './transform.mjs';
import { writeRows } from './supabase.mjs';

const { FIREBASE_PROJECT, SUPABASE_DB_URL } = process.env;
if (!FIREBASE_PROJECT || !SUPABASE_DB_URL) {
  console.error('FIREBASE_PROJECT ve SUPABASE_DB_URL gerekli.');
  process.exit(1);
}

const data = await readFirebase(FIREBASE_PROJECT);
console.log('Firebase\'den okunan:');
for (const [k, v] of Object.entries(data)) if (Array.isArray(v)) console.log(`  ${k}: ${v.length}`);

const rows = toRows(data, randomUUID);
console.log('Atlanan:', Object.keys(rows.skipped).length ? rows.skipped : 'yok');

const client = new pg.Client({
  connectionString: SUPABASE_DB_URL,
  ssl: { rejectUnauthorized: false },
});
await client.connect();
try {
  await writeRows(client, rows);
  const { rows: [n] } = await client.query(`
    select (select count(*) from auth.users) as kullanicilar,
           (select count(*) from public.user_roles) as roller,
           (select count(*) from public.classes) as siniflar,
           (select count(*) from public.words) as kelimeler,
           (select count(*) from public.quizzes) as quizler,
           (select count(*) from public.quiz_words) as quiz_kelimeleri,
           (select count(*) from public.quiz_classes) as quiz_siniflari,
           (select count(*) from public.quiz_results) as sonuclar`);
  console.log('Supabase\'e yazılan:', n);
} finally {
  await client.end();
}
