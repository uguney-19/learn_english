import 'models.dart';

/// Bir günün quiz özeti.
class DayStat {
  const DayStat(this.day, this.quizCount, this.averageRatio);

  /// Yerel saatle günün başlangıcı.
  final DateTime day;
  final int quizCount;

  /// O gün hiç quiz yoksa null.
  final double? averageRatio;
}

class MissedWord {
  const MissedWord(this.english, this.count);
  final String english;
  final int count;
}

/// Dashboard için quiz sonuçlarından hesaplanan özet.
class DashboardStats {
  DashboardStats._({
    required this.days,
    required this.quizCount,
    required this.averageRatio,
    required this.activeStudents,
    required this.missedWords,
  });

  /// [results] içinden [now] dahil son [dayCount] günün istatistiklerini çıkarır.
  factory DashboardStats.compute(
    List<QuizResult> results, {
    required DateTime now,
    int dayCount = 14,
    int topMissed = 10,
  }) {
    final today = DateTime(now.year, now.month, now.day);
    final first = today.subtract(Duration(days: dayCount - 1));
    final inRange = results.where((r) {
      final d = r.createdAt?.toLocal();
      return d != null && !d.isBefore(first) && r.total > 0;
    }).toList();

    final days = List.generate(dayCount, (i) {
      final day = DateTime(first.year, first.month, first.day + i);
      final ofDay = inRange.where((r) {
        final d = r.createdAt!.toLocal();
        return d.year == day.year && d.month == day.month && d.day == day.day;
      }).toList();
      return DayStat(day, ofDay.length, _average(ofDay));
    });

    final missed = <String, int>{};
    for (final r in inRange) {
      for (final w in r.wrongWords) {
        missed[w] = (missed[w] ?? 0) + 1;
      }
    }
    final top = missed.entries.toList()
      ..sort(
        (a, b) => b.value != a.value
            ? b.value.compareTo(a.value)
            : a.key.compareTo(b.key),
      );

    return DashboardStats._(
      days: days,
      quizCount: inRange.length,
      averageRatio: _average(inRange),
      activeStudents: inRange.map((r) => r.uid).toSet().length,
      missedWords: [
        for (final e in top.take(topMissed)) MissedWord(e.key, e.value),
      ],
    );
  }

  final List<DayStat> days;
  final int quizCount;
  final double? averageRatio;
  final int activeStudents;
  final List<MissedWord> missedWords;

  /// Toplam doğru / toplam soru (quiz başına ortalama değil, soru başına).
  static double? _average(List<QuizResult> results) {
    final total = results.fold<int>(0, (s, r) => s + r.total);
    if (total == 0) return null;
    return results.fold<int>(0, (s, r) => s + r.score) / total;
  }
}

/// Kelime sayısını seviyeye göre gruplar ([kLevels] sırasıyla; seviyesizler "—").
Map<String, int> wordsByLevel(List<Word> words) {
  final map = {for (final l in kLevels) l: 0, '—': 0};
  for (final w in words) {
    final key = w.level.isEmpty ? '—' : w.level;
    map[key] = (map[key] ?? 0) + 1;
  }
  return map;
}
