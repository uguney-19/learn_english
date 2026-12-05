import 'package:cloud_firestore/cloud_firestore.dart';

/// Bitirilmiş bir quiz'in sonucu.
class QuizResult {
  const QuizResult({
    required this.score,
    required this.total,
    required this.createdAt,
  });

  final int score;
  final int total;

  /// Sunucu zamanı henüz yazılmadıysa null olabilir.
  final DateTime? createdAt;
}

/// Öğrencinin quiz sonuçlarını saklar.
abstract class ProgressRepository {
  Future<void> saveQuizResult({
    required String uid,
    required int score,
    required int total,
  });

  /// En yeni sonuçlar önce gelecek şekilde son [limit] sonuç.
  Stream<List<QuizResult>> watchResults(String uid, {int limit = 20});
}

/// Sonuçları `users/{uid}/quizResults` altında tutar.
class FirestoreProgressRepository implements ProgressRepository {
  FirestoreProgressRepository([FirebaseFirestore? db])
    : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _results(String uid) =>
      _db.collection('users').doc(uid).collection('quizResults');

  @override
  Future<void> saveQuizResult({
    required String uid,
    required int score,
    required int total,
  }) async {
    await _results(uid).add({
      'score': score,
      'total': total,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Stream<List<QuizResult>> watchResults(String uid, {int limit = 20}) =>
      _results(uid)
          .orderBy('createdAt', descending: true)
          .limit(limit)
          .snapshots()
          .map(
            (s) => s.docs.map((d) {
              final data = d.data();
              final ts = data['createdAt'];
              return QuizResult(
                score: (data['score'] as num?)?.toInt() ?? 0,
                total: (data['total'] as num?)?.toInt() ?? 0,
                createdAt: ts is Timestamp ? ts.toDate() : null,
              );
            }).toList(),
          );
}
