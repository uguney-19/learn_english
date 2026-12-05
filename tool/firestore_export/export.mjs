// Firestore ve Firebase Auth verilerini tek bir JSON dosyasına yazar.
// Kullanım: GOOGLE_APPLICATION_CREDENTIALS=sa.json node export.mjs çıktı.json
// Yalnızca okur; Firebase'de hiçbir şeyi değiştirmez.
import { writeFileSync } from 'node:fs';
import { initializeApp, applicationDefault } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore, Timestamp } from 'firebase-admin/firestore';

const out = process.argv[2] ?? 'firestore-export.json';
const projectId = process.env.FIREBASE_PROJECT;
initializeApp({ credential: applicationDefault(), projectId });
const db = getFirestore();

// Zaman damgalarını ISO metnine çevirir; diğer değerleri olduğu gibi bırakır.
const plain = (v) => {
  if (v instanceof Timestamp) return v.toDate().toISOString();
  if (Array.isArray(v)) return v.map(plain);
  if (v && typeof v === 'object') {
    return Object.fromEntries(Object.entries(v).map(([k, x]) => [k, plain(x)]));
  }
  return v;
};

const collection = async (name) =>
  (await db.collection(name).get()).docs.map((d) => ({ id: d.id, ...plain(d.data()) }));

const authUsers = [];
let pageToken;
do {
  const page = await getAuth().listUsers(1000, pageToken);
  for (const u of page.users) {
    authUsers.push({
      uid: u.uid,
      email: u.email ?? null,
      emailVerified: u.emailVerified,
      disabled: u.disabled,
      createdAt: new Date(u.metadata.creationTime).toISOString(),
      lastSignInAt: u.metadata.lastSignInTime
        ? new Date(u.metadata.lastSignInTime).toISOString()
        : null,
    });
  }
  pageToken = page.pageToken;
} while (pageToken);

const quizResults = (await db.collectionGroup('quizResults').get()).docs.map((d) => ({
  id: d.id,
  uid: d.ref.parent.parent?.id ?? null,
  ...plain(d.data()),
}));

const data = {
  exportedAt: new Date().toISOString(),
  projectId,
  authUsers,
  roles: await collection('roles'),
  users: await collection('users'),
  classes: await collection('classes'),
  words: await collection('words'),
  quizzes: await collection('quizzes'),
  quizResults,
  meta: await collection('meta'),
};

writeFileSync(out, JSON.stringify(data, null, 1));
for (const [k, v] of Object.entries(data)) {
  if (Array.isArray(v)) console.log(`${k}: ${v.length}`);
}
