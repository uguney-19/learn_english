// Firestore güvenlik kurallarının emülatör testleri. Çalıştırma: npm test
import { readFileSync } from 'node:fs';
import { describe, test, before, after, beforeEach } from 'node:test';
import {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} from '@firebase/rules-unit-testing';
import {
  doc, getDoc, setDoc, addDoc, updateDoc, deleteDoc, collection, collectionGroup,
  getDocs, query, where, orderBy, limit, serverTimestamp, Timestamp, writeBatch, increment,
} from 'firebase/firestore';

// Kurallar dosyası: package.json'daki test betiği RULES_PATH'i ayarlar.
const rulesPath = process.env.RULES_PATH ?? new URL('../firestore.rules', import.meta.url).pathname;
let env;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-learn-english',
    firestore: { rules: readFileSync(rulesPath, 'utf8'), host: '127.0.0.1', port: 8080 },
  });
});
after(async () => env.cleanup());

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    const b = writeBatch(db);
    const now = Timestamp.now();
    b.set(doc(db, 'roles/admin1'), { role: 'admin' });
    b.set(doc(db, 'roles/t1'), { role: 'teacher' });
    b.set(doc(db, 'roles/t2'), { role: 'teacher' });
    b.set(doc(db, 'classes/C1'), { name: '5-A', teacherId: 't1', createdAt: now });
    b.set(doc(db, 'classes/C2'), { name: '6-B', teacherId: 't2', createdAt: now });
    b.set(doc(db, 'users/s1'), { email: 's1@x.com', displayName: 'Ali', classId: 'C1', createdAt: now });
    b.set(doc(db, 'users/s2'), { email: 's2@x.com', displayName: 'Ayşe', classId: 'C2', createdAt: now });
    b.set(doc(db, 'users/s3'), { email: 's3@x.com', displayName: '', createdAt: now });
    b.set(doc(db, 'users/s1/quizResults/r1'), { score: 5, total: 10, createdAt: now, classId: 'C1', wrongWords: ['cat'] });
    b.set(doc(db, 'users/s2/quizResults/r2'), { score: 7, total: 10, createdAt: now, classId: 'C2' });
    b.set(doc(db, 'users/s3/quizResults/r3'), { score: 1, total: 2, createdAt: now });
    b.set(doc(db, 'words/w1'), { english: 'cat', turkish: 'kedi', example: '', category: '', level: 'A1', createdBy: 't1', createdAt: now });
    b.set(doc(db, 'words/w2'), { english: 'dog', turkish: 'köpek', example: '', category: '', level: 'A1', createdBy: 't2', createdAt: now });
    b.set(doc(db, 'quizzes/q1'), { title: 'Ünite 1', description: '', wordIds: ['w1', 'w2'], level: '', published: true, createdBy: 't1', createdAt: now });
    b.set(doc(db, 'quizzes/q2'), { title: 'Taslak', description: '', wordIds: ['w1', 'w2'], level: '', published: false, createdBy: 't1', createdAt: now });
    await b.commit();
  });
});

const as = (uid) => env.authenticatedContext(uid, { email: `${uid}@x.com` }).firestore();
const anon = () => env.unauthenticatedContext().firestore();
const word = (o = {}) => ({ english: 'sun', turkish: 'güneş', example: '', category: 'Doğa', level: 'A1', createdBy: 't1', createdAt: serverTimestamp(), ...o });
const quiz = (o = {}) => ({ title: 'Yeni', description: '', wordIds: ['w1', 'w2'], level: '', published: false, createdBy: 't1', createdAt: serverTimestamp(), ...o });
const result = (o = {}) => ({ score: 7, total: 10, createdAt: serverTimestamp(), ...o });

describe('roller', () => {
  test('kişi kendi rolünü okur', () => assertSucceeds(getDoc(doc(as('t1'), 'roles/t1'))));
  test('rol belgesi olmayan kişi kendi (olmayan) rolünü okuyabilir', () => assertSucceeds(getDoc(doc(as('s1'), 'roles/s1'))));
  test('başkasının rolünü okuyamaz', () => assertFails(getDoc(doc(as('t1'), 'roles/t2'))));
  test('öğretmen rolleri listeleyemez', () => assertFails(getDocs(collection(as('t1'), 'roles'))));
  test('admin rolleri listeler', () => assertSucceeds(getDocs(collection(as('admin1'), 'roles'))));
  test('öğrenci kendini admin yapamaz', () => assertFails(setDoc(doc(as('s1'), 'roles/s1'), { role: 'admin' })));
  test('öğretmen kendini admin yapamaz', () => assertFails(setDoc(doc(as('t1'), 'roles/t1'), { role: 'admin' })));
  test('admin öğretmen atar', () => assertSucceeds(setDoc(doc(as('admin1'), 'roles/s3'), { role: 'teacher' })));
  test('admin geçersiz rol yazamaz', () => assertFails(setDoc(doc(as('admin1'), 'roles/s3'), { role: 'süper' })));
  test('admin rolü geri alır', () => assertSucceeds(deleteDoc(doc(as('admin1'), 'roles/t2'))));
  test('admin kendi admin rolünü silemez', () => assertFails(deleteDoc(doc(as('admin1'), 'roles/admin1'))));
});

describe('profiller', () => {
  test('öğrenci kendi profilini oluşturur', () => assertSucceeds(setDoc(doc(as('new'), 'users/new'), { email: 'new@x.com', displayName: '', createdAt: serverTimestamp() })));
  test('profil başka e-postayla oluşturulamaz', () => assertFails(setDoc(doc(as('new'), 'users/new'), { email: 'baska@x.com', displayName: '', createdAt: serverTimestamp() })));
  test('profil oluştururken sınıf atanamaz', () => assertFails(setDoc(doc(as('new'), 'users/new'), { email: 'new@x.com', displayName: '', classId: 'C1', createdAt: serverTimestamp() })));
  test('başkasının profili oluşturulamaz', () => assertFails(setDoc(doc(as('new'), 'users/other'), { email: 'new@x.com', displayName: '', createdAt: serverTimestamp() })));
  test('öğrenci adını değiştirir', () => assertSucceeds(updateDoc(doc(as('s3'), 'users/s3'), { displayName: 'Can' })));
  test('öğrenci var olan sınıfa katılır', () => assertSucceeds(updateDoc(doc(as('s3'), 'users/s3'), { classId: 'C2' })));
  test('öğrenci olmayan sınıfa katılamaz', () => assertFails(updateDoc(doc(as('s3'), 'users/s3'), { classId: 'YOK' })));
  test('öğrenci sınıftan ayrılır', () => assertSucceeds(updateDoc(doc(as('s1'), 'users/s1'), { classId: null })));
  test('öğrenci e-postasını değiştiremez', () => assertFails(updateDoc(doc(as('s1'), 'users/s1'), { email: 'x@y.com' })));
  test('öğrenci başkasının profilini okuyamaz', () => assertFails(getDoc(doc(as('s1'), 'users/s2'))));
  test('öğrenci profilleri listeleyemez', () => assertFails(getDocs(collection(as('s1'), 'users'))));
  test('öğretmen kendi sınıfındaki öğrenciyi okur', () => assertSucceeds(getDoc(doc(as('t1'), 'users/s1'))));
  test('öğretmen başka sınıftaki öğrenciyi okuyamaz', () => assertFails(getDoc(doc(as('t1'), 'users/s2'))));
  test('öğretmen kendi sınıfını süzerek listeler', () => assertSucceeds(getDocs(query(collection(as('t1'), 'users'), where('classId', '==', 'C1')))));
  test('öğretmen başka sınıfı süzerek listeleyemez', () => assertFails(getDocs(query(collection(as('t1'), 'users'), where('classId', '==', 'C2')))));
  test('öğretmen tüm öğrencileri listeleyemez', () => assertFails(getDocs(collection(as('t1'), 'users'))));
  test('admin tüm öğrencileri listeler', () => assertSucceeds(getDocs(collection(as('admin1'), 'users'))));
  test('admin öğrenciyi başka sınıfa taşır', () => assertSucceeds(updateDoc(doc(as('admin1'), 'users/s1'), { classId: 'C2' })));
  test('öğretmen öğrenciyi taşıyamaz', () => assertFails(updateDoc(doc(as('t1'), 'users/s1'), { classId: 'C2' })));
  test('profil silinemez', () => assertFails(deleteDoc(doc(as('s1'), 'users/s1'))));
});

describe('quiz sonuçları', () => {
  test('öğrenci kendi sonuçlarını okur', () => assertSucceeds(getDocs(collection(as('s1'), 'users/s1/quizResults'))));
  test('öğrenci başkasının sonuçlarını okuyamaz', () => assertFails(getDocs(collection(as('s1'), 'users/s2/quizResults'))));
  test('giriş yapmayan okuyamaz', () => assertFails(getDoc(doc(anon(), 'users/s1/quizResults/r1'))));
  test('öğrenci sınıfıyla ve yanlış kelimelerle sonuç ekler', () => assertSucceeds(addDoc(collection(as('s1'), 'users/s1/quizResults'), result({ classId: 'C1', wrongWords: ['cat'], quizId: 'q1', quizTitle: 'Ünite 1' }))));
  test('sınıfsız öğrenci sınıfsız sonuç ekler', () => assertSucceeds(addDoc(collection(as('s3'), 'users/s3/quizResults'), result())));
  test('başka sınıf adına sonuç yazılamaz', () => assertFails(addDoc(collection(as('s1'), 'users/s1/quizResults'), result({ classId: 'C2' }))));
  test('başkasının adına sonuç eklenemez', () => assertFails(addDoc(collection(as('s2'), 'users/s1/quizResults'), result())));
  test('puan toplamdan büyük olamaz', () => assertFails(addDoc(collection(as('s3'), 'users/s3/quizResults'), result({ score: 11 }))));
  test('negatif puan olamaz', () => assertFails(addDoc(collection(as('s3'), 'users/s3/quizResults'), result({ score: -1 }))));
  test('toplam 0 olamaz', () => assertFails(addDoc(collection(as('s3'), 'users/s3/quizResults'), result({ score: 0, total: 0 }))));
  test('öğretmen öğrencinin sonuçlarını kendi sınıfıyla süzerek okur', () => assertSucceeds(getDocs(query(collection(as('t1'), 'users/s1/quizResults'), where('classId', '==', 'C1'), orderBy('createdAt', 'desc'), limit(50)))));
  test('öğretmen öğrencinin sonuçlarını süzmeden okuyamaz', () => assertFails(getDocs(query(collection(as('t1'), 'users/s1/quizResults'), orderBy('createdAt', 'desc'), limit(50)))));
  test('ondalık puan olamaz', () => assertFails(addDoc(collection(as('s3'), 'users/s3/quizResults'), result({ score: 7.5 }))));
  test('tarih uydurulamaz', () => assertFails(addDoc(collection(as('s3'), 'users/s3/quizResults'), result({ createdAt: Timestamp.fromDate(new Date('2020-01-01')) }))));
  test('fazladan alan eklenemez', () => assertFails(addDoc(collection(as('s3'), 'users/s3/quizResults'), result({ admin: true }))));
  test('yanlış kelime sayısı soru sayısını geçemez', () => assertFails(addDoc(collection(as('s3'), 'users/s3/quizResults'), result({ total: 1, score: 0, wrongWords: ['a', 'b'] }))));
  test('sonuç değiştirilemez', () => assertFails(updateDoc(doc(as('s1'), 'users/s1/quizResults/r1'), { score: 10 })));
  test('sonuç silinemez', () => assertFails(deleteDoc(doc(as('s1'), 'users/s1/quizResults/r1'))));

  test('öğretmen kendi sınıfının sonucunu okur', () => assertSucceeds(getDoc(doc(as('t1'), 'users/s1/quizResults/r1'))));
  test('öğretmen başka sınıfın sonucunu okuyamaz', () => assertFails(getDoc(doc(as('t1'), 'users/s2/quizResults/r2'))));
  test('öğretmen sınıfsız öğrencinin sonucunu okuyamaz', () => assertFails(getDoc(doc(as('t1'), 'users/s3/quizResults/r3'))));
  test('öğretmen dashboard sorgusu: kendi sınıfı', () => assertSucceeds(getDocs(query(collectionGroup(as('t1'), 'quizResults'), where('classId', '==', 'C1'), orderBy('createdAt', 'desc')))));
  test('öğretmen dashboard sorgusu: başka sınıf reddedilir', () => assertFails(getDocs(query(collectionGroup(as('t1'), 'quizResults'), where('classId', '==', 'C2')))));
  test('öğretmen tüm okulun sonuçlarını okuyamaz', () => assertFails(getDocs(collectionGroup(as('t1'), 'quizResults'))));
  test('öğrenci collectionGroup ile sonuç okuyamaz', () => assertFails(getDocs(collectionGroup(as('s1'), 'quizResults'))));
  test('admin tüm okulun sonuçlarını okur', () => assertSucceeds(getDocs(query(collectionGroup(as('admin1'), 'quizResults'), orderBy('createdAt', 'desc')))));
});

describe('sınıflar', () => {
  test('öğrenci kodla tek sınıfı okur', () => assertSucceeds(getDoc(doc(as('s3'), 'classes/C1'))));
  test('giriş yapmayan sınıf okuyamaz', () => assertFails(getDoc(doc(anon(), 'classes/C1'))));
  test('öğrenci sınıfları listeleyemez', () => assertFails(getDocs(collection(as('s3'), 'classes'))));
  test('öğretmen kendi sınıflarını listeler', () => assertSucceeds(getDocs(query(collection(as('t1'), 'classes'), where('teacherId', '==', 't1')))));
  test('öğretmen tüm sınıfları listeleyemez', () => assertFails(getDocs(collection(as('t1'), 'classes'))));
  test('admin tüm sınıfları listeler', () => assertSucceeds(getDocs(collection(as('admin1'), 'classes'))));
  test('öğretmen kendine sınıf açar', () => assertSucceeds(setDoc(doc(as('t1'), 'classes/NEW123'), { name: '7-C', teacherId: 't1', createdAt: serverTimestamp() })));
  test('öğretmen başkasına sınıf açamaz', () => assertFails(setDoc(doc(as('t1'), 'classes/NEW123'), { name: '7-C', teacherId: 't2', createdAt: serverTimestamp() })));
  test('admin bir öğretmene sınıf açar', () => assertSucceeds(setDoc(doc(as('admin1'), 'classes/NEW123'), { name: '7-C', teacherId: 't2', createdAt: serverTimestamp() })));
  test('admin öğretmen olmayana sınıf açamaz', () => assertFails(setDoc(doc(as('admin1'), 'classes/NEW123'), { name: '7-C', teacherId: 's1', createdAt: serverTimestamp() })));
  test('öğrenci sınıf açamaz', () => assertFails(setDoc(doc(as('s1'), 'classes/NEW123'), { name: 'x', teacherId: 's1', createdAt: serverTimestamp() })));
  test('öğretmen kendi sınıfının adını değiştirir', () => assertSucceeds(updateDoc(doc(as('t1'), 'classes/C1'), { name: '5-A Grubu' })));
  test('öğretmen sınıfını başkasına devredemez', () => assertFails(updateDoc(doc(as('t1'), 'classes/C1'), { teacherId: 't2' })));
  test('öğretmen başkasının sınıfını silemez', () => assertFails(deleteDoc(doc(as('t1'), 'classes/C2'))));
  test('admin sınıfı başka öğretmene verir', () => assertSucceeds(updateDoc(doc(as('admin1'), 'classes/C1'), { teacherId: 't2' })));
});

describe('kelimeler', () => {
  test('giriş yapan okur', () => assertSucceeds(getDocs(collection(as('s1'), 'words'))));
  test('giriş yapmayan okuyamaz', () => assertFails(getDoc(doc(anon(), 'words/w1'))));
  test('öğrenci kelime ekleyemez', () => assertFails(addDoc(collection(as('s1'), 'words'), word({ createdBy: 's1' }))));
  test('öğretmen kelime ekler', () => assertSucceeds(addDoc(collection(as('t1'), 'words'), word())));
  test('öğretmen başkası adına ekleyemez', () => assertFails(addDoc(collection(as('t1'), 'words'), word({ createdBy: 't2' }))));
  test('geçersiz seviye reddedilir', () => assertFails(addDoc(collection(as('t1'), 'words'), word({ level: 'Z9' }))));
  test('boş Türkçe reddedilir', () => assertFails(addDoc(collection(as('t1'), 'words'), word({ turkish: '' }))));
  test('öğretmen kendi kelimesini düzenler', () => assertSucceeds(updateDoc(doc(as('t1'), 'words/w1'), { turkish: 'pisi' })));
  test('öğretmen başkasının kelimesini düzenleyemez', () => assertFails(updateDoc(doc(as('t1'), 'words/w2'), { turkish: 'it' })));
  test('öğretmen başkasının kelimesini silemez', () => assertFails(deleteDoc(doc(as('t1'), 'words/w2'))));
  test('ekleyen bilgisi değiştirilemez', () => assertFails(updateDoc(doc(as('t1'), 'words/w1'), { createdBy: 't2' })));
  test('admin her kelimeyi düzenler ve siler', async () => {
    await assertSucceeds(updateDoc(doc(as('admin1'), 'words/w2'), { level: 'A2' }));
    await assertSucceeds(deleteDoc(doc(as('admin1'), 'words/w2')));
  });
});

describe('kelime sürümü', () => {
  const bump = () => ({ wordsVersion: increment(1), updatedAt: serverTimestamp() });
  test('öğrenci okur', () => assertSucceeds(getDoc(doc(as('s1'), 'meta/content'))));
  test('giriş yapmayan okuyamaz', () => assertFails(getDoc(doc(anon(), 'meta/content'))));
  test('öğrenci sürümü değiştiremez', () => assertFails(setDoc(doc(as('s1'), 'meta/content'), bump(), { merge: true })));
  test('öğretmen kelimeyle birlikte sürümü artırır', async () => {
    const db = as('t1');
    const b = writeBatch(db);
    b.set(doc(collection(db, 'words')), word());
    b.set(doc(db, 'meta/content'), bump(), { merge: true });
    await assertSucceeds(b.commit());
    await assertSucceeds(setDoc(doc(db, 'meta/content'), bump(), { merge: true }));
    const v = (await getDoc(doc(db, 'meta/content'))).data().wordsVersion;
    if (v !== 2) throw new Error(`sürüm 2 olmalı, ${v}`);
  });
  test('sürüm geri alınamaz, başka alan yazılamaz', async () => {
    const db = as('t1');
    await assertSucceeds(setDoc(doc(db, 'meta/content'), bump(), { merge: true }));
    await assertFails(setDoc(doc(db, 'meta/content'), { wordsVersion: 0, updatedAt: serverTimestamp() }));
    await assertFails(setDoc(doc(db, 'meta/content'), { a: 1, ...bump() }, { merge: true }));
  });
});

describe('hazır quizler', () => {
  test('öğrenci yayınlanmış quizi okur', () => assertSucceeds(getDoc(doc(as('s1'), 'quizzes/q1'))));
  test('öğrenci taslağı okuyamaz', () => assertFails(getDoc(doc(as('s1'), 'quizzes/q2'))));
  test('öğrenci yayınlanmışları süzerek listeler', () => assertSucceeds(getDocs(query(collection(as('s1'), 'quizzes'), where('published', '==', true)))));
  test('öğrenci süzmeden listeleyemez', () => assertFails(getDocs(collection(as('s1'), 'quizzes'))));
  test('öğretmen tüm quizleri listeler', () => assertSucceeds(getDocs(collection(as('t2'), 'quizzes'))));
  test('öğretmen quiz ekler', () => assertSucceeds(addDoc(collection(as('t1'), 'quizzes'), quiz())));
  test('2 kelimeden az quiz reddedilir', () => assertFails(addDoc(collection(as('t1'), 'quizzes'), quiz({ wordIds: ['w1'] }))));
  test('öğrenci quiz ekleyemez', () => assertFails(addDoc(collection(as('s1'), 'quizzes'), quiz({ createdBy: 's1' }))));
  test('öğretmen kendi quizini yayınlar', () => assertSucceeds(updateDoc(doc(as('t1'), 'quizzes/q2'), { published: true })));
  test('öğretmen başkasının quizini değiştiremez', () => assertFails(updateDoc(doc(as('t2'), 'quizzes/q1'), { published: false })));
  test('admin her quizi siler', () => assertSucceeds(deleteDoc(doc(as('admin1'), 'quizzes/q1'))));
  test('quiz birden çok seviye alır', () => assertSucceeds(addDoc(collection(as('t1'), 'quizzes'), quiz({ levels: ['A1', 'A2', 'C1'], level: 'A1' }))));
  test('geçersiz seviye reddedilir', () => assertFails(addDoc(collection(as('t1'), 'quizzes'), quiz({ levels: ['A1', 'D9'] }))));
  test('seviyeler liste olmalı', () => assertFails(addDoc(collection(as('t1'), 'quizzes'), quiz({ levels: 'A1' }))));
  test('öğretmen quizinin seviyelerini değiştirir', () => assertSucceeds(updateDoc(doc(as('t1'), 'quizzes/q2'), { levels: ['B1', 'B2'], level: 'B1' })));
  test('öğretmen quizi kendi sınıfına atar', () => assertSucceeds(addDoc(collection(as('t1'), 'quizzes'), quiz({ classIds: ['C1'] }))));
  test('öğretmen quizi başka öğretmenin sınıfına atayamaz', () => assertFails(addDoc(collection(as('t1'), 'quizzes'), quiz({ classIds: ['C1', 'C2'] }))));
  test('öğretmen quizi olmayan sınıfa atayamaz', () => assertFails(addDoc(collection(as('t1'), 'quizzes'), quiz({ classIds: ['YOK'] }))));
  test('öğretmen en fazla 5 sınıf seçer', () => assertFails(addDoc(collection(as('t1'), 'quizzes'), quiz({ classIds: ['C1', 'C1', 'C1', 'C1', 'C1', 'C1'] }))));
  test('sınıf listesi liste olmalı', () => assertFails(addDoc(collection(as('t1'), 'quizzes'), quiz({ classIds: 'C1' }))));
  test('admin quizi herhangi bir sınıfa atar', () => assertSucceeds(addDoc(collection(as('admin1'), 'quizzes'), quiz({ createdBy: 'admin1', classIds: ['C1', 'C2'] }))));
  test('öğretmen kendi quizinin sınıfını değiştirir', () => assertSucceeds(updateDoc(doc(as('t1'), 'quizzes/q2'), { classIds: ['C1'] })));
  test('öğretmen kendi quizini başka sınıfa taşıyamaz', () => assertFails(updateDoc(doc(as('t1'), 'quizzes/q2'), { classIds: ['C2'] })));
  test('admin sınıf atadıysa öğretmen quizini yine düzenler', async () => {
    await assertSucceeds(updateDoc(doc(as('admin1'), 'quizzes/q1'), { classIds: ['C2'] }));
    await assertSucceeds(updateDoc(doc(as('t1'), 'quizzes/q1'), { title: 'Yeni ad', classIds: ['C2'] }));
  });
});

describe('diğer', () => {
  test('bilinmeyen koleksiyon okunamaz', () => assertFails(getDocs(collection(as('admin1'), 'secrets'))));
  test('bilinmeyen koleksiyona yazılamaz', () => assertFails(setDoc(doc(as('admin1'), 'secrets/x'), { a: 1 })));
});
