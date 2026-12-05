// Firestore verisini Supabase şemasının (database/schema.sql) satırlarına çevirir.
// Saf fonksiyon: ağ ya da veritabanı kullanmaz, test edilebilir.

const LEVELS = ['A1', 'A2', 'B1', 'B2', 'C1', 'C2'];
const CODE = /^[A-HJ-NP-Z2-9]{6}$/;

const str = (v) => (typeof v === 'string' ? v.trim() : '');
// Karakter (kod noktası) sayısına göre kırpar; şemadaki char_length sınırları için.
const cut = (s, n) => Array.from(s).slice(0, n).join('');
const date = (v, fallback) => (typeof v === 'string' && !Number.isNaN(Date.parse(v)) ? v : fallback);
const level = (v) => (LEVELS.includes(str(v).toUpperCase()) ? str(v).toUpperCase() : null);

export function toRows(data, newId) {
  const now = data.exportedAt;
  const skipped = {};
  const skip = (what) => (skipped[what] = (skipped[what] ?? 0) + 1);

  // ---- Kullanıcılar: Firebase uid -> yeni Supabase uuid
  const uid = new Map();
  const users = [];
  const seenEmails = new Set();
  for (const u of data.authUsers) {
    const email = str(u.email).toLowerCase();
    if (!email || seenEmails.has(email)) { skip('e-postasız ya da yinelenen kullanıcı'); continue; }
    seenEmails.add(email);
    const id = newId();
    uid.set(u.uid, id);
    users.push({
      id,
      firebaseUid: u.uid,
      email,
      disabled: u.disabled === true,
      createdAt: date(u.createdAt, now),
      lastSignInAt: date(u.lastSignInAt, null),
    });
  }

  const roles = [];
  for (const r of data.roles) {
    if (!uid.has(r.id)) { skip('kullanıcısı olmayan rol'); continue; }
    if (!['teacher', 'admin'].includes(r.role)) { skip('geçersiz rol'); continue; }
    roles.push({ userId: uid.get(r.id), role: r.role });
  }

  // ---- Sınıflar (kimlik = katılma kodu)
  const classes = [];
  const classCodes = new Set();
  for (const c of data.classes) {
    if (!CODE.test(c.id)) { skip('geçersiz kodlu sınıf'); continue; }
    if (!uid.has(c.teacherId)) { skip('öğretmeni olmayan sınıf'); continue; }
    classes.push({
      code: c.id,
      name: cut(str(c.name), 60) || 'Sınıf',
      teacherId: uid.get(c.teacherId),
      createdAt: date(c.createdAt, now),
    });
    classCodes.add(c.id);
  }
  const classOrNull = (code) => (classCodes.has(code) ? code : null);

  // ---- Profiller (ad, sınıf, oluşturulma zamanı). Her kullanıcı için bir
  // tane; Firestore'da profil belgesi yoksa Auth kaydındaki bilgiler kullanılır.
  const docs = new Map(data.users.map((p) => [p.id, p]));
  for (const p of data.users) if (!uid.has(p.id)) skip('Auth hesabı olmayan profil');
  const profiles = users.map((u) => {
    const p = docs.get(u.firebaseUid) ?? {};
    return {
      id: u.id,
      displayName: cut(str(p.displayName), 60),
      classId: classOrNull(p.classId),
      createdAt: date(p.createdAt, u.createdAt),
    };
  });

  // ---- Kelimeler: aynı İngilizce (büyük/küçük harf farkı gözetmeden) bir kez
  const wordId = new Map();
  const byEnglish = new Map();
  const words = [];
  for (const w of data.words) {
    const english = cut(str(w.english), 80);
    const turkish = cut(str(w.turkish), 120);
    if (!english || !turkish) { skip('eksik kelime'); continue; }
    const key = english.toLowerCase();
    if (byEnglish.has(key)) {
      wordId.set(w.id, byEnglish.get(key));
      skip('yinelenen kelime');
      continue;
    }
    const id = words.length + 1;
    byEnglish.set(key, id);
    wordId.set(w.id, id);
    words.push({
      id,
      english,
      turkish,
      example: cut(str(w.example), 300),
      category: cut(str(w.category), 40),
      level: level(w.level),
      createdBy: uid.get(w.createdBy) ?? null,
      createdAt: date(w.createdAt, now),
    });
  }

  // ---- Quizler, kelime ve sınıf bağları
  const quizId = new Map();
  const quizzes = [];
  const quizWords = [];
  const quizClasses = [];
  for (const q of data.quizzes) {
    const id = quizzes.length + 1;
    quizId.set(q.id, id);
    const rawLevels = Array.isArray(q.levels) && q.levels.length ? q.levels : [q.level];
    const levels = LEVELS.filter((l) => rawLevels.some((x) => level(x) === l));
    quizzes.push({
      id,
      title: cut(str(q.title), 100) || 'Adsız quiz',
      description: cut(str(q.description), 500),
      levels,
      published: q.published === true,
      createdBy: uid.get(q.createdBy) ?? null,
      createdAt: date(q.createdAt, now),
    });
    const ids = [...new Set((q.wordIds ?? []).map((w) => wordId.get(w)).filter(Boolean))];
    ids.slice(0, 100).forEach((w, position) => quizWords.push({ quizId: id, wordId: w, position }));
    if (ids.length < (q.wordIds ?? []).length) skip('quizde bulunamayan kelime');
    const codes = [...new Set((q.classIds ?? []).filter((c) => classCodes.has(c)))];
    codes.slice(0, 10).forEach((c) => quizClasses.push({ quizId: id, classCode: c }));
  }

  // ---- Sonuçlar
  const results = [];
  for (const r of data.quizResults) {
    if (!uid.has(r.uid)) { skip('kullanıcısı olmayan sonuç'); continue; }
    const total = Number.isInteger(r.total) ? r.total : 0;
    if (total < 1 || total > 100) { skip('geçersiz sonuç'); continue; }
    const score = Math.min(Math.max(Number.isInteger(r.score) ? r.score : 0, 0), total);
    results.push({
      userId: uid.get(r.uid),
      quizId: quizId.get(r.quizId) ?? null,
      quizTitle: cut(str(r.quizTitle), 100) || null,
      classCode: classOrNull(r.classId),
      score,
      total,
      wrongWords: (Array.isArray(r.wrongWords) ? r.wrongWords : [])
        .filter((w) => typeof w === 'string')
        .slice(0, total),
      createdAt: date(r.createdAt, now),
    });
  }

  return { users, roles, classes, profiles, words, quizzes, quizWords, quizClasses, results, skipped };
}
