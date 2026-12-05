/// Öğrenilecek tek bir kelime.
class Word {
  const Word({
    required this.english,
    required this.turkish,
    required this.example,
  });

  /// Firestore belgesinden kelime oluşturur; eksik ya da hatalı alan varsa null döner.
  static Word? fromMap(Map<String, dynamic> data) {
    final english = data['english'];
    final turkish = data['turkish'];
    final example = data['example'] ?? '';
    if (english is! String || turkish is! String || example is! String) {
      return null;
    }
    if (english.trim().isEmpty || turkish.trim().isEmpty) return null;
    return Word(
      english: english.trim(),
      turkish: turkish.trim(),
      example: example.trim(),
    );
  }

  final String english;
  final String turkish;

  /// Kelimenin İngilizce bir cümle içinde kullanımı.
  final String example;

  Map<String, dynamic> toMap() => {
    'english': english,
    'turkish': turkish,
    'example': example,
  };
}
