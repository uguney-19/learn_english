import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:learn_core/learn_core.dart';
import 'package:learn_english/main.dart';
import 'package:learn_english/screens/flashcards_screen.dart';
import 'package:learn_english/screens/quiz_screen.dart';

const _words = [
  Word(english: 'apple', turkish: 'elma', example: 'I eat an apple.'),
  Word(english: 'book', turkish: 'kitap', example: 'I read a book.'),
  Word(english: 'house', turkish: 'ev', example: 'This is my house.'),
  Word(english: 'water', turkish: 'su', example: 'I drink water.'),
];

Widget _wrap(Widget child) => MaterialApp(home: child);

void main() {
  testWidgets('uygulama açılır, Kartlar ve Quiz sekmeleri arasında geçilir', (
    tester,
  ) async {
    await tester.pumpWidget(const LearnEnglishApp());
    await tester.pumpAndSettle(); // kelimeler yüklenir
    expect(find.text('Kelime Kartları'), findsOneWidget);

    await tester.tap(find.text('Quiz').last);
    await tester.pumpAndSettle();
    expect(find.text('Rastgele quiz'), findsOneWidget);

    await tester.tap(find.textContaining('Başla'));
    await tester.pumpAndSettle();
    expect(find.text('Bu kelimenin anlamı nedir?'), findsOneWidget);
  });

  testWidgets('kart dokununca çevrilir, Sonraki ile ilerlenir', (tester) async {
    await tester.pumpWidget(_wrap(const FlashcardsScreen(words: _words)));

    expect(find.text('apple'), findsOneWidget);
    expect(find.text('1 / 4'), findsOneWidget);

    await tester.tap(find.text('apple'));
    await tester.pumpAndSettle();
    expect(find.text('elma'), findsOneWidget);
    expect(find.text('“I eat an apple.”'), findsOneWidget);

    await tester.tap(find.text('Sonraki'));
    await tester.pumpAndSettle();
    expect(find.text('book'), findsOneWidget);
    expect(find.text('2 / 4'), findsOneWidget);
  });

  testWidgets('quiz: doğru cevapla puan alınır ve sonuç ekranına ulaşılır', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(const QuizScreen(words: _words, questionCount: 2)),
    );

    for (var i = 0; i < 2; i++) {
      final english = _words
          .firstWhere((w) => find.text(w.english).evaluate().isNotEmpty)
          .turkish;
      await tester.tap(find.text(english));
      await tester.pump();
      expect(find.text('Doğru! 🎉'), findsOneWidget);
      final next = find.text(i == 0 ? 'Sonraki soru' : 'Sonucu gör');
      await tester.ensureVisible(next);
      await tester.tap(next);
      await tester.pumpAndSettle();
    }

    expect(find.text('Quiz bitti!'), findsOneWidget);
    expect(find.text('2 / 2 doğru'), findsOneWidget);

    await tester.tap(find.text('Tekrar başla'));
    await tester.pumpAndSettle();
    expect(find.text('Soru 1 / 2   •   Puan: 0'), findsOneWidget);
  });

  testWidgets('quiz: yanlış cevapta doğru cevap gösterilir', (tester) async {
    await tester.pumpWidget(
      _wrap(const QuizScreen(words: _words, questionCount: 1)),
    );

    final word = _words.firstWhere(
      (w) => find.text(w.english).evaluate().isNotEmpty,
    );
    final wrong = _words.firstWhere(
      (w) => w != word && find.text(w.turkish).evaluate().isNotEmpty,
    );
    await tester.tap(find.text(wrong.turkish));
    await tester.pump();

    expect(find.text('Yanlış. Doğru cevap: ${word.turkish}'), findsOneWidget);
  });
}
