import 'package:cloud_firestore/cloud_firestore.dart';

import '../data/sample_words.dart';
import '../data/word.dart';

/// Öğrenilecek kelimelerin kaynağı.
abstract class WordRepository {
  Future<List<Word>> loadWords();
}

/// Firebase olmadan kullanılan yerel örnek liste.
class LocalWordRepository implements WordRepository {
  const LocalWordRepository();

  @override
  Future<List<Word>> loadWords() async => sampleWords;
}

/// Kelimeleri Firestore'daki `words` koleksiyonundan okur.
/// Koleksiyon boşsa ya da 2'den az geçerli kelime varsa örnek listeye döner.
class FirestoreWordRepository implements WordRepository {
  FirestoreWordRepository([FirebaseFirestore? db])
    : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  @override
  Future<List<Word>> loadWords() async {
    final snapshot = await _db.collection('words').orderBy('english').get();
    final words = snapshot.docs
        .map((d) => Word.fromMap(d.data()))
        .whereType<Word>()
        .toList();
    return words.length >= 2 ? words : sampleWords;
  }
}
