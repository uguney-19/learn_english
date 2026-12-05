import 'dart:math';

import '../data/word.dart';

/// Tek bir çoktan seçmeli soru: İngilizce kelime, Türkçe şıklar.
class QuizQuestion {
  QuizQuestion({required this.word, required this.options})
    : assert(options.contains(word.turkish));

  final Word word;
  final List<String> options;

  String get correctAnswer => word.turkish;

  bool isCorrect(String answer) => answer == correctAnswer;
}

/// Kelime listesinden quiz soruları üretir ve puanı tutar.
class Quiz {
  Quiz._(this.questions);

  /// [words] içinden en fazla [questionCount] soru üretir.
  /// Her sorunun [optionCount] şıkkı olur (kelime sayısı yetmezse daha az).
  factory Quiz.fromWords(
    List<Word> words, {
    int questionCount = 10,
    int optionCount = 4,
    Random? random,
  }) {
    if (words.length < 2) {
      throw ArgumentError('Quiz için en az 2 kelime gerekir.');
    }
    final rng = random ?? Random();
    final picked = [...words]..shuffle(rng);
    final selected = picked.take(min(questionCount, words.length));

    final questions = selected.map((word) {
      final wrong =
          words
              .where((w) => w.turkish != word.turkish)
              .map((w) => w.turkish)
              .toSet()
              .toList()
            ..shuffle(rng);
      final options = [
        word.turkish,
        ...wrong.take(min(optionCount - 1, wrong.length)),
      ]..shuffle(rng);
      return QuizQuestion(word: word, options: options);
    }).toList();

    return Quiz._(questions);
  }

  final List<QuizQuestion> questions;
  int _index = 0;
  int _score = 0;

  int get index => _index;
  int get score => _score;
  int get length => questions.length;
  bool get isFinished => _index >= questions.length;
  QuizQuestion get current => questions[_index];

  /// Mevcut soruyu cevaplar, sonraki soruya geçer ve cevabın doğru olup olmadığını döner.
  bool answer(String option) {
    if (isFinished) throw StateError('Quiz bitti.');
    final correct = current.isCorrect(option);
    if (correct) _score++;
    _index++;
    return correct;
  }
}
