// toRows için birim testleri: node --test
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { toRows } from './transform.mjs';

let n = 0;
const newId = () => `00000000-0000-0000-0000-${String(++n).padStart(12, '0')}`;
const sample = () => ({
  exportedAt: '2026-12-05T20:00:00.000Z',
  authUsers: [
    { uid: 'A', email: 'Admin@Okul.com', disabled: false, createdAt: '2026-01-01T00:00:00.000Z', lastSignInAt: null },
    { uid: 'T', email: 't@okul.com', disabled: false, createdAt: '2026-01-02T00:00:00.000Z' },
    { uid: 'S', email: 's@okul.com', disabled: true, createdAt: '2026-01-03T00:00:00.000Z' },
    { uid: 'X', email: null, disabled: false, createdAt: '2026-01-04T00:00:00.000Z' },
  ],
  roles: [{ id: 'A', role: 'admin' }, { id: 'T', role: 'teacher' }, { id: 'Z', role: 'teacher' }],
  users: [
    { id: 'S', email: 's@okul.com', displayName: ' Ali ', classId: 'ABCDEF', createdAt: '2026-01-03T00:00:00.000Z' },
    { id: 'T', email: 't@okul.com', displayName: '', classId: 'YOKKOD' },
  ],
  classes: [
    { id: 'ABCDEF', name: '5-A', teacherId: 'T', createdAt: '2026-02-01T00:00:00.000Z' },
    { id: 'bad', name: 'x', teacherId: 'T' },
  ],
  words: [
    { id: 'w1', english: 'cat', turkish: 'kedi', level: 'a1', category: 'Hayvanlar', createdBy: 'T' },
    { id: 'w2', english: 'Cat ', turkish: 'pisi' },
    { id: 'w3', english: 'dog', turkish: 'köpek', level: 'Z9' },
    { id: 'w4', english: '', turkish: 'boş' },
  ],
  quizzes: [
    { id: 'q1', title: 'Ünite 1', wordIds: ['w1', 'w2', 'w3', 'yok'], levels: ['C1', 'A1', 'C1'], published: true, classIds: ['ABCDEF', 'bad'], createdBy: 'T' },
    { id: 'q2', title: '', wordIds: ['w3', 'w1'], level: 'B1', published: false },
  ],
  quizResults: [
    { id: 'r1', uid: 'S', score: 12, total: 10, wrongWords: ['cat', 3, 'dog'], quizId: 'q1', quizTitle: 'Ünite 1', classId: 'ABCDEF', createdAt: '2026-03-01T00:00:00.000Z' },
    { id: 'r2', uid: 'S', score: 1, total: 0 },
    { id: 'r3', uid: 'nobody', score: 1, total: 2 },
  ],
});

test('kullanıcılar: e-postasız atlanır, e-posta küçük harfe çevrilir, uid eşlenir', () => {
  const r = toRows(sample(), newId);
  assert.deepEqual(r.users.map((u) => u.email), ['admin@okul.com', 't@okul.com', 's@okul.com']);
  assert.equal(r.users[2].disabled, true);
  assert.deepEqual(r.roles.map((x) => x.role), ['admin', 'teacher']);
  assert.equal(r.skipped['kullanıcısı olmayan rol'], 1);
});

test('sınıflar ve profiller: geçersiz kod atlanır, olmayan sınıf null olur', () => {
  const r = toRows(sample(), newId);
  assert.deepEqual(r.classes.map((c) => c.code), ['ABCDEF']);
  // Her kullanıcının profili var; belgesi olmayanın tarihi Auth kaydından.
  assert.deepEqual(r.profiles.map((p) => [p.displayName, p.classId, p.createdAt.slice(0, 10)]), [
    ['', null, '2026-01-01'], ['', null, '2026-01-02'], ['Ali', 'ABCDEF', '2026-01-03'],
  ]);
});

test('kelimeler: yinelenen tek kayıt olur, geçersiz seviye null, eksik atlanır', () => {
  const r = toRows(sample(), newId);
  assert.deepEqual(r.words.map((w) => [w.id, w.english, w.level]), [[1, 'cat', 'A1'], [2, 'dog', null]]);
  assert.equal(r.skipped['yinelenen kelime'], 1);
  assert.equal(r.skipped['eksik kelime'], 1);
});

test('quizler: kelimeler eşlenir ve tekilleşir, seviyeler sıralanır, sınıflar süzülür', () => {
  const r = toRows(sample(), newId);
  assert.deepEqual(r.quizzes.map((q) => [q.title, q.levels, q.published]),
    [['Ünite 1', ['A1', 'C1'], true], ['Adsız quiz', ['B1'], false]]);
  assert.deepEqual(r.quizWords.filter((x) => x.quizId === 1).map((x) => [x.wordId, x.position]), [[1, 0], [2, 1]]);
  assert.deepEqual(r.quizWords.filter((x) => x.quizId === 2).map((x) => x.wordId), [2, 1]);
  assert.deepEqual(r.quizClasses, [{ quizId: 1, classCode: 'ABCDEF' }]);
});

test('sonuçlar: puan sınırlanır, geçersizler atlanır, bağlar eşlenir', () => {
  const r = toRows(sample(), newId);
  assert.equal(r.results.length, 1);
  const [x] = r.results;
  assert.deepEqual([x.score, x.total, x.quizId, x.classCode, x.wrongWords], [10, 10, 1, 'ABCDEF', ['cat', 'dog']]);
  assert.equal(r.skipped['geçersiz sonuç'], 1);
  assert.equal(r.skipped['kullanıcısı olmayan sonuç'], 1);
});
