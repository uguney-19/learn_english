// Firestore ve Firebase Auth verilerini okur (yalnızca okur, hiçbir şeyi değiştirmez).
import { initializeApp, applicationDefault } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore, Timestamp } from 'firebase-admin/firestore';

// Zaman damgalarını ISO metnine çevirir.
const plain = (v) => {
  if (v instanceof Timestamp) return v.toDate().toISOString();
  if (Array.isArray(v)) return v.map(plain);
  if (v && typeof v === 'object') {
    return Object.fromEntries(Object.entries(v).map(([k, x]) => [k, plain(x)]));
  }
  return v;
};

export async function readFirebase(projectId) {
  initializeApp({ credential: applicationDefault(), projectId });
  const db = getFirestore();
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

  return {
    exportedAt: new Date().toISOString(),
    authUsers,
    roles: await collection('roles'),
    users: await collection('users'),
    classes: await collection('classes'),
    words: await collection('words'),
    quizzes: await collection('quizzes'),
    quizResults,
  };
}
