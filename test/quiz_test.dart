import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:learn_english/data/sample_words.dart';
import 'package:learn_core/learn_core.dart';
import 'package:learn_english/quiz/quiz.dart';

void main() {
  group('Quiz.fromWords', () {
    test('istenen sayıda, tekrar etmeyen soru üretir', () {
      final quiz = Quiz.fromWords(
        sampleWords,
        questionCount: 10,
        random: Random(1),
      );
      expect(quiz.length, 10);
      expect(quiz.questions.map((q) => q.word.english).toSet().length, 10);
    });

    test(
      'kelime sayısından fazla soru istenirse kelime sayısı kadar üretir',
      () {
        final quiz = Quiz.fromWords(
          sampleWords.take(3).toList(),
          questionCount: 10,
        );
        expect(quiz.length, 3);
      },
    );

    test('her soruda doğru cevap tam bir kez ve 4 farklı şık bulunur', () {
      final quiz = Quiz.fromWords(sampleWords, random: Random(7));
      for (final q in quiz.questions) {
        expect(q.options.length, 4);
        expect(q.options.toSet().length, 4);
        expect(q.options.where((o) => o == q.correctAnswer).length, 1);
      }
    });

    test('az kelimede şık sayısı kelime sayısıyla sınırlanır', () {
      final quiz = Quiz.fromWords(sampleWords.take(2).toList());
      for (final q in quiz.questions) {
        expect(q.options.length, 2);
      }
    });

    test('2 kelimeden az olursa hata verir', () {
      expect(
        () => Quiz.fromWords(const [
          Word(english: 'a', turkish: 'b', example: 'c'),
        ]),
        throwsArgumentError,
      );
    });
  });

  group('Quiz.answer', () {
    test('doğru cevaplar puanı artırır, yanlışlar artırmaz; sonunda biter', () {
      final quiz = Quiz.fromWords(
        sampleWords,
        questionCount: 3,
        random: Random(3),
      );

      expect(quiz.answer(quiz.current.correctAnswer), isTrue);
      final wrong = quiz.current.options.firstWhere(
        (o) => o != quiz.current.correctAnswer,
      );
      expect(quiz.answer(wrong), isFalse);
      expect(quiz.answer(quiz.current.correctAnswer), isTrue);

      expect(quiz.score, 2);
      expect(quiz.isFinished, isTrue);
      expect(() => quiz.answer('x'), throwsStateError);
    });
  });

  group('yanlış kelimeler ve şık havuzu', () {
    test('yanlış cevaplanan kelimeler sırasıyla tutulur', () {
      final quiz = Quiz.fromWords(
        sampleWords,
        questionCount: 3,
        random: Random(5),
      );
      final first = quiz.current.word.english;
      quiz.answer(
        quiz.current.options.firstWhere((o) => o != quiz.current.correctAnswer),
      );
      quiz.answer(quiz.current.correctAnswer);
      final third = quiz.current.word.english;
      quiz.answer(
        quiz.current.options.firstWhere((o) => o != quiz.current.correctAnswer),
      );
      expect(quiz.wrongWords, [first, third]);
    });

    test('2 kelimelik hazır quiz, havuzdan 4 şık alır; sorular yalnız quiz kelimelerinden', () {
      final two = sampleWords.take(2).toList();
      final quiz = Quiz.fromWords(
        two,
        questionCount: 2,
        optionPool: sampleWords,
        random: Random(9),
      );
      expect(quiz.length, 2);
      expect(
        quiz.questions.map((q) => q.word.english).toSet(),
        two.map((w) => w.english).toSet(),
      );
      for (final q in quiz.questions) {
        expect(q.options, hasLength(4));
      }
    });
  });
}
