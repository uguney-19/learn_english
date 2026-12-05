// Çalışan emülatöre örnek okul verisi yükler (tüm hesapların şifresi: sifre123).
// Kullanım: emülatör açıkken  cd firestore-tests && npm run seed
const P = 'demo-learn-english';
const FS = `http://127.0.0.1:8080/v1/projects/${P}/databases/(default)/documents`;
const AUTH = 'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1';
let seed = 7;
const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647);
const pick = (a) => a[Math.floor(rnd() * a.length)];

function enc(v) {
  if (v instanceof Date) return { timestampValue: v.toISOString() };
  if (Array.isArray(v)) return { arrayValue: { values: v.map(enc) } };
  if (typeof v === 'boolean') return { booleanValue: v };
  if (typeof v === 'number') return Number.isInteger(v) ? { integerValue: String(v) } : { doubleValue: v };
  if (v && typeof v === 'object') return { mapValue: { fields: fields(v) } };
  return { stringValue: String(v) };
}
const fields = (o) => Object.fromEntries(Object.entries(o).map(([k, v]) => [k, enc(v)]));
async function put(path, data) {
  const r = await fetch(`${FS}/${path}`, {
    method: 'PATCH',
    headers: { Authorization: 'Bearer owner', 'Content-Type': 'application/json' },
    body: JSON.stringify({ fields: fields(data) }),
  });
  if (!r.ok) throw new Error(`${path}: ${r.status} ${await r.text()}`);
}
async function account(email, displayName) {
  const r = await fetch(`${AUTH}/accounts:signUp?key=fake`, {
    method: 'POST', headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, password: 'sifre123', displayName, returnSecureToken: true }),
  });
  const j = await r.json();
  if (!r.ok) throw new Error(JSON.stringify(j));
  return j.localId;
}

const now = new Date();
const daysAgo = (d, h = 10) => { const x = new Date(now); x.setDate(x.getDate() - d); x.setHours(h, Math.floor(rnd() * 60)); return x; };

const admin = await account('admin@okul.com', 'Okul Yöneticisi');
const teacher = await account('ayse@okul.com', 'Ayşe Öğretmen');
const teacher2 = await account('mehmet@okul.com', 'Mehmet Öğretmen');
for (const [uid, email, name, role] of [[admin, 'admin@okul.com', 'Okul Yöneticisi', 'admin'], [teacher, 'ayse@okul.com', 'Ayşe Öğretmen', 'teacher'], [teacher2, 'mehmet@okul.com', 'Mehmet Öğretmen', 'teacher']]) {
  await put(`users/${uid}`, { email, displayName: name, createdAt: daysAgo(40) });
  await put(`roles/${uid}`, { role });
}
await put('classes/K7M2QX', { name: '7-A', teacherId: teacher, createdAt: daysAgo(30) });
await put('classes/P4R8TW', { name: '8-B', teacherId: teacher2, createdAt: daysAgo(30) });

const W = [
  ['apple','elma','I eat an apple every day.','Yiyecek','A1'],['bread','ekmek','We buy fresh bread.','Yiyecek','A1'],
  ['cheese','peynir','This cheese is delicious.','Yiyecek','A1'],['vegetable','sebze','Eat more vegetables.','Yiyecek','A2'],
  ['dog','köpek','The dog is barking.','Hayvanlar','A1'],['cat','kedi','My cat sleeps a lot.','Hayvanlar','A1'],
  ['bird','kuş','A bird is singing.','Hayvanlar','A1'],['horse','at','She rides a horse.','Hayvanlar','A2'],
  ['elephant','fil','Elephants are huge.','Hayvanlar','A2'],['school','okul','I go to school by bus.','Okul','A1'],
  ['teacher','öğretmen','Our teacher is kind.','Okul','A1'],['homework','ödev','I finished my homework.','Okul','A2'],
  ['library','kütüphane','The library is quiet.','Okul','A2'],['experiment','deney','We did an experiment.','Okul','B1'],
  ['mother','anne','My mother is a doctor.','Aile','A1'],['brother','erkek kardeş','My brother is ten.','Aile','A1'],
  ['grandfather','büyükbaba','My grandfather tells stories.','Aile','A2'],['cousin','kuzen','My cousin lives in Izmir.','Aile','A2'],
  ['weather','hava durumu','The weather is nice today.','Doğa','A2'],['mountain','dağ','We climbed the mountain.','Doğa','A2'],
  ['river','nehir','The river is long.','Doğa','A2'],['environment','çevre','Protect the environment.','Doğa','B1'],
  ['journey','yolculuk','The journey took six hours.','Seyahat','B1'],['luggage','bagaj','My luggage is heavy.','Seyahat','B1'],
  ['although','rağmen','Although it rained, we went out.','Bağlaçlar','B1'],['achieve','başarmak','You can achieve your goals.','Fiiller','B1'],
  ['improve','geliştirmek','Practice to improve.','Fiiller','B1'],['remember','hatırlamak','I remember your name.','Fiiller','A2'],
  ['borrow','ödünç almak','Can I borrow your pen?','Fiiller','A2'],['nevertheless','yine de','It was hard; nevertheless, we won.','Bağlaçlar','B2'],
];
const ids = [];
for (const [i, [english, turkish, example, category, level]] of W.entries()) {
  const id = `w${String(i + 1).padStart(2, '0')}`; ids.push(id);
  await put(`words/${id}`, { english, turkish, example, category, level, createdBy: i < 22 ? teacher : teacher2, createdAt: daysAgo(30 - (i % 10)) });
}
const Q = [
  ['q1', 'Hayvanlar', 'Evcil ve vahşi hayvanlar', ids.slice(4, 9), 'A1', true, teacher],
  ['q2', 'Yiyecekler', 'Kahvaltı ve sofrada', ids.slice(0, 4), 'A1', true, teacher],
  ['q3', 'Okul ve aile', '', ids.slice(9, 18), 'A2', true, teacher],
  ['q4', 'B1 fiiller (taslak)', 'Hafta sonu ödevi', [ids[25], ids[26], ids[27], ids[28]], 'B1', false, teacher2],
];
for (const [id, title, description, wordIds, level, published, by] of Q)
  await put(`quizzes/${id}`, { title, description, wordIds, level, published, createdBy: by, createdAt: daysAgo(20) });

const names = [['Ali Yılmaz','K7M2QX',0.85],['Zeynep Kaya','K7M2QX',0.92],['Emre Demir','K7M2QX',0.55],['Elif Şahin','K7M2QX',0.74],
  ['Mert Çelik','K7M2QX',0.38],['Ayşe Arslan','K7M2QX',0.66],['Can Koç','P4R8TW',0.8],['Deniz Aydın','P4R8TW',0.6],
  ['Selin Öztürk','P4R8TW',0.7],['Burak Kurt',null,0.5]];
let n = 0;
for (const [name, classId, skill] of names) {
  const email = name.split(' ')[0].toLowerCase().replace('ş','s').replace('ü','u').replace('ç','c') + '@ogrenci.com';
  const uid = await account(email, name);
  await put(`users/${uid}`, { email, displayName: name, ...(classId ? { classId } : {}), createdAt: daysAgo(25) });
  for (let d = 13; d >= 0; d--) {
    if (rnd() < 0.45) continue;
    const per = rnd() < 0.3 ? 2 : 1;
    for (let k = 0; k < per; k++) {
      const q = rnd() < 0.4 ? null : pick(Q.slice(0, 3));
      const total = q ? q[3].length : 10;
      const trend = Math.min(1, skill + (13 - d) * 0.012);
      let score = 0; const wrong = [];
      const pool = q ? q[3] : Array.from({ length: 10 }, () => pick(ids));
      for (const wid of pool) { if (rnd() < trend) score++; else wrong.push(W[ids.indexOf(wid)][0]); }
      await put(`users/${uid}/quizResults/r${++n}`, {
        score, total, wrongWords: [...new Set(wrong)], createdAt: daysAgo(d, 9 + Math.floor(rnd() * 9)),
        ...(q ? { quizId: q[0], quizTitle: q[1] } : {}), ...(classId ? { classId } : {}),
      });
    }
  }
}
console.log('seed tamam:', n, 'sonuç');
