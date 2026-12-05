import { readFileSync } from 'node:fs';
import { test, before, after, beforeEach } from 'node:test';
import {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} from '@firebase/rules-unit-testing';
import {
  doc, getDoc, setDoc, addDoc, updateDoc, deleteDoc, collection, getDocs,
  serverTimestamp, Timestamp,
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
    await setDoc(doc(db, 'words/apple'), { english: 'apple', turkish: 'elma', example: '' });
    await setDoc(doc(db, 'users/ali/quizResults/r1'), { score: 5, total: 10, createdAt: Timestamp.now() });
  });
});

const ali = () => env.authenticatedContext('ali').firestore();
const veli = () => env.authenticatedContext('veli').firestore();
const anon = () => env.unauthenticatedContext().firestore();
const result = (o = {}) => ({ score: 7, total: 10, createdAt: serverTimestamp(), ...o });

test('words: giriş yapan okur', () => assertSucceeds(getDocs(collection(ali(), 'words'))));
test('words: giriş yapmayan okuyamaz', () => assertFails(getDoc(doc(anon(), 'words/apple'))));
test('words: öğrenci yazamaz', () => assertFails(setDoc(doc(ali(), 'words/x'), { english: 'x', turkish: 'y' })));
test('words: öğrenci silemez', () => assertFails(deleteDoc(doc(ali(), 'words/apple'))));

test('sonuç: kendi sonuçlarını okur', () => assertSucceeds(getDocs(collection(ali(), 'users/ali/quizResults'))));
test('sonuç: başkasının sonuçlarını okuyamaz', () => assertFails(getDocs(collection(veli(), 'users/ali/quizResults'))));
test('sonuç: giriş yapmayan okuyamaz', () => assertFails(getDoc(doc(anon(), 'users/ali/quizResults/r1'))));

test('sonuç: kendine geçerli sonuç ekler', () => assertSucceeds(addDoc(collection(ali(), 'users/ali/quizResults'), result())));
test('sonuç: başkasının adına ekleyemez', () => assertFails(addDoc(collection(veli(), 'users/ali/quizResults'), result())));
test('sonuç: puan toplamdan büyük olamaz', () => assertFails(addDoc(collection(ali(), 'users/ali/quizResults'), result({ score: 11 }))));
test('sonuç: negatif puan olamaz', () => assertFails(addDoc(collection(ali(), 'users/ali/quizResults'), result({ score: -1 }))));
test('sonuç: toplam 0 olamaz', () => assertFails(addDoc(collection(ali(), 'users/ali/quizResults'), result({ score: 0, total: 0 }))));
test('sonuç: ondalık puan olamaz', () => assertFails(addDoc(collection(ali(), 'users/ali/quizResults'), result({ score: 7.5 }))));
test('sonuç: tarih uydurulamaz', () => assertFails(addDoc(collection(ali(), 'users/ali/quizResults'), result({ createdAt: Timestamp.fromDate(new Date('2020-01-01')) }))));
test('sonuç: fazladan alan eklenemez', () => assertFails(addDoc(collection(ali(), 'users/ali/quizResults'), result({ admin: true }))));
test('sonuç: eksik alanla eklenemez', () => assertFails(addDoc(collection(ali(), 'users/ali/quizResults'), { score: 1, total: 2 })));
test('sonuç: sonradan değiştirilemez', () => assertFails(updateDoc(doc(ali(), 'users/ali/quizResults/r1'), { score: 10 })));
test('sonuç: silinemez', () => assertFails(deleteDoc(doc(ali(), 'users/ali/quizResults/r1'))));

test('diğer: kullanıcı belgesine yazılamaz', () => assertFails(setDoc(doc(ali(), 'users/ali'), { role: 'admin' })));
test('diğer: bilinmeyen koleksiyon okunamaz', () => assertFails(getDocs(collection(ali(), 'secrets'))));
