import 'package:flutter_test/flutter_test.dart';
import 'package:learn_core/learn_core.dart';

QuizResult r(
  String uid,
  int score,
  int total,
  DateTime at, [
  List<String> wrong = const [],
]) => QuizResult(
  uid: uid,
  score: score,
  total: total,
  createdAt: at,
  wrongWords: wrong,
);

void main() {
  final now = DateTime(2026, 12, 5, 15);

  test('son 14 günü gün gün özetler, eski sonuçları dışarıda bırakır', () {
    final s = DashboardStats.compute([
      r('a', 8, 10, DateTime(2026, 12, 5, 9), ['cat', 'dog']),
      r('b', 2, 10, DateTime(2026, 12, 5, 10), ['cat']),
      r('a', 5, 5, DateTime(2026, 11, 22, 8), ['sun']),
      r('c', 0, 10, DateTime(2026, 11, 21, 23), ['eski']), // 15 gün önce
    ], now: now);

    expect(s.days, hasLength(14));
    expect(s.days.first.day, DateTime(2026, 11, 22));
    expect(s.days.last.day, DateTime(2026, 12, 5));
    expect(s.days.last.quizCount, 2);
    expect(s.days.last.averageRatio, closeTo(0.5, 1e-9));
    expect(s.days[1].quizCount, 0);
    expect(s.days[1].averageRatio, isNull);

    expect(s.quizCount, 3);
    expect(s.activeStudents, 2);
    expect(s.averageRatio, closeTo(15 / 25, 1e-9));
    expect(s.missedWords.first.english, 'cat');
    expect(s.missedWords.first.count, 2);
    expect(s.missedWords.map((m) => m.english), isNot(contains('eski')));
  });

  test('sonuç yoksa ortalama null', () {
    final s = DashboardStats.compute(const [], now: now);
    expect(s.quizCount, 0);
    expect(s.averageRatio, isNull);
    expect(s.missedWords, isEmpty);
  });

  test('kelimeler seviyeye göre gruplanır', () {
    final m = wordsByLevel(const [
      Word(english: 'a', turkish: 'a', level: 'A1'),
      Word(english: 'b', turkish: 'b', level: 'A1'),
      Word(english: 'c', turkish: 'c'),
    ]);
    expect(m['A1'], 2);
    expect(m['B2'], 0);
    expect(m['—'], 1);
    expect(m.keys.first, 'A1');
  });
}
