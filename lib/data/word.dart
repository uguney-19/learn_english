/// Öğrenilecek tek bir kelime.
class Word {
  const Word({
    required this.english,
    required this.turkish,
    required this.example,
  });

  final String english;
  final String turkish;

  /// Kelimenin İngilizce bir cümle içinde kullanımı.
  final String example;
}
