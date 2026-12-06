import 'package:flutter_test/flutter_test.dart';
import 'package:learn_core/learn_core.dart';
import 'package:learn_core/testing.dart';
import 'package:learn_english/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

Future<void> _pumpApp(WidgetTester tester, MemoryBackend b) async {
  await tester.pumpWidget(LearnEnglishApp(services: onlineServices(b)));
  await tester.pumpAndSettle();
}

Future<void> _tapText(WidgetTester tester, String text) async {
  final f = find.text(text);
  await tester.ensureVisible(f);
  await tester.tap(f);
  await tester.pumpAndSettle();
}

/// Açık olan quiz sorusunu doğru (ya da [wrong] ise yanlış) cevaplayıp ilerler.
Future<void> _answer(
  WidgetTester tester, {
  bool wrong = false,
  required bool last,
}) async {
  final word = testWords.firstWhere(
    (w) => find.text(w.english).evaluate().isNotEmpty,
  );
  final option = wrong
      ? testWords
            .firstWhere(
              (w) => w != word && find.text(w.turkish).evaluate().isNotEmpty,
            )
            .turkish
      : word.turkish;
  await _tapText(tester, option);
  await _tapText(tester, last ? 'Sonucu gör' : 'Sonraki soru');
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('Supabase hata kodları Türkçe mesaja çevrilir', () {
    expect(authErrorMessage('provider_disabled'), contains('Google'));
    expect(authErrorMessage('bilinmeyen'), contains('bilinmeyen'));
  });

  group('giriş', () {
    testWidgets('giriş yapılmamışsa giriş ekranı; Google ile ana ekran', (
      tester,
    ) async {
      final b = seededBackend();
      await _pumpApp(tester, b);
      expect(find.text('Hesabına giriş yap'), findsOneWidget);

      // Google penceresi kapatılırsa giriş ekranında kalınır.
      await _tapText(tester, 'Google ile giriş yap');
      expect(find.text('Hesabına giriş yap'), findsOneWidget);

      b.googleAccount = aliEmail;
      await _tapText(tester, 'Google ile giriş yap');
      expect(find.text('Kelime Kartları'), findsOneWidget);
      expect(find.text('Profil'), findsOneWidget);
    });

    testWidgets('yeni Google hesabıyla ilk girişte profil açılır', (
      tester,
    ) async {
      final b = seededBackend()..googleAccount = 'ayse@okul.com';
      await _pumpApp(tester, b);
      await _tapText(tester, 'Google ile giriş yap');
      expect(b.profiles.values.map((p) => p.email), contains('ayse@okul.com'));
      // Sınıfı olmayan öğrenci önce sınıf kodunu girmelidir.
      expect(find.text('Sınıfına katıl'), findsOneWidget);
      expect(find.text('Kelime Kartları'), findsNothing);
    });

    testWidgets('sınıfı olmayan öğrenci 6 haneli kodu girmeden giremez', (
      tester,
    ) async {
      final b = seededBackend(signedIn: true, inClass: false);
      await _pumpApp(tester, b);
      expect(find.text('Sınıfına katıl'), findsOneWidget);
      expect(find.text('Kelime Kartları'), findsNothing);

      final field = find.widgetWithText(TextField, 'Sınıf kodu');
      await tester.enterText(field, 'ABC');
      await _tapText(tester, 'Katıl');
      expect(find.text('Kod 6 karakter olmalı.'), findsOneWidget);

      await tester.enterText(field, 'YANLIS');
      await _tapText(tester, 'Katıl');
      expect(find.text('Bu kodla bir sınıf bulunamadı.'), findsOneWidget);
      expect(find.text('Kelime Kartları'), findsNothing);

      await tester.enterText(field, 'abc234');
      await _tapText(tester, 'Katıl');
      expect(b.profiles[aliUid]!.classId, aliClass);
      expect(find.text('Kelime Kartları'), findsOneWidget);
    });

    testWidgets('profili silinmiş öğrencinin profili yeniden açılır', (
      tester,
    ) async {
      final b = seededBackend(signedIn: true)..profiles.remove(aliUid);
      await _pumpApp(tester, b);
      expect(b.profiles[aliUid]?.email, aliEmail);
      expect(find.text('Sınıfına katıl'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, 'Sınıf kodu'),
        aliClass,
      );
      await _tapText(tester, 'Katıl');
      expect(find.text('Kelime Kartları'), findsOneWidget);
    });

    testWidgets('profil yüklenemezse sonsuz beklemez, çıkış önerir', (
      tester,
    ) async {
      final b = seededBackend(signedIn: true)..failingReads.add('profiles');
      await _pumpApp(tester, b);
      expect(find.text('Profil yüklenemedi. Sayfayı yenile.'), findsOneWidget);
      await _tapText(tester, 'Çıkış yap');
      expect(find.text('Hesabına giriş yap'), findsOneWidget);
    });

    testWidgets('öğretmen ve admin sınıf kodu olmadan girer', (tester) async {
      final b = seededBackend()
        ..addUser('hoca@okul.com', role: Role.teacher)
        ..auth.signInAs('hoca@okul.com');
      await _pumpApp(tester, b);
      expect(find.text('Kelime Kartları'), findsOneWidget);
    });
  });

  group('içerik', () {
    testWidgets('kelimeler sunucudan gelir; seviye filtresi kartları süzer', (
      tester,
    ) async {
      await _pumpApp(tester, seededBackend(signedIn: true));

      expect(find.text('1 / 4'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilterChip, 'A2'));
      await tester.pumpAndSettle();
      expect(find.text('1 / 2'), findsOneWidget);
      expect(find.text('house'), findsOneWidget);
    });

    testWidgets('kelimeler cihazda saklanır; sürüm değişince yenilenir', (
      tester,
    ) async {
      final b = seededBackend(signedIn: true);
      await _pumpApp(tester, b);
      expect(find.text('1 / 4'), findsOneWidget);

      // Sunucu okunamasa da sürüm aynıyken önbellekten açılır.
      b.words.clear();
      await tester.pumpWidget(const SizedBox());
      await _pumpApp(tester, b);
      expect(find.text('1 / 4'), findsOneWidget);

      b.addWords(testWords.take(2));
      await tester.pumpWidget(const SizedBox());
      await _pumpApp(tester, b);
      expect(find.text('1 / 2'), findsOneWidget);
    });

    testWidgets('sunucuda 2\'den az kelime varsa örnek liste kullanılır', (
      tester,
    ) async {
      await _pumpApp(tester, seededBackend(words: [], signedIn: true));
      expect(find.text('1 / 20'), findsOneWidget);
    });

    testWidgets('kelimeler alınamazsa uyarı ve örnek liste', (tester) async {
      final b = seededBackend(signedIn: true)..failingReads.add('words');
      await _pumpApp(tester, b);
      expect(
        find.text('Kelimeler sunucudan alınamadı, örnek liste kullanılıyor.'),
        findsOneWidget,
      );
      expect(find.text('1 / 20'), findsOneWidget);
    });
  });

  group('quiz sonuçları', () {
    testWidgets('rastgele quiz: sonuç, yanlış kelimeler ve sınıf kaydedilir', (
      tester,
    ) async {
      final b = seededBackend(signedIn: true);
      await _pumpApp(tester, b);

      await tester.tap(find.text('Quiz').last);
      await tester.pumpAndSettle();
      await _tapText(tester, 'Başla (4 kelimeden)');
      for (var i = 0; i < 4; i++) {
        await _answer(tester, wrong: i == 0, last: i == 3);
      }
      expect(find.text('3 / 4 doğru'), findsOneWidget);

      final saved = b.results.single;
      expect((saved.uid, saved.score, saved.total), (aliUid, 3, 4));
      expect(saved.wrongWords, hasLength(1));
      expect(saved.classId, 'ABC234');
      expect(saved.quizId, isNull);
    });

    testWidgets(
      'hazır quiz listelenir; taslak görünmez; çözülünce quiz bilgisiyle kaydedilir',
      (tester) async {
        final b = seededBackend(signedIn: true);
        final q1 = b.addQuiz(
          const QuizDef(
            title: 'Ünite 1',
            description: 'Yiyecekler',
            wordIds: ['1', '4'],
            levels: ['A1'],
            published: true,
          ),
        );
        b.addQuiz(const QuizDef(title: 'Taslak quiz', wordIds: ['1', '2']));
        await _pumpApp(tester, b);

        await tester.tap(find.text('Quiz').last);
        await tester.pumpAndSettle();
        expect(find.text('Taslak quiz'), findsNothing);
        expect(find.text('Yiyecekler • 2 soru'), findsOneWidget);

        await _tapText(tester, 'Ünite 1');
        for (var i = 0; i < 2; i++) {
          await _answer(tester, last: i == 1);
        }
        final saved = b.results.single;
        expect(
          (saved.quizId, saved.quizTitle, saved.score),
          (q1, 'Ünite 1', 2),
        );
        expect(saved.classId, aliClass);
      },
    );

    testWidgets('sınıfa atanmış quizi yalnızca o sınıfın öğrencisi görür', (
      tester,
    ) async {
      final b = seededBackend(signedIn: true);
      void quiz(String title, List<String> classIds) => b.addQuiz(
        QuizDef(
          title: title,
          wordIds: const ['1', '2'],
          published: true,
          classIds: classIds,
        ),
      );
      quiz('Herkese açık', []);
      quiz('Benim sınıfım', ['ABC234', 'XYZ789']);
      quiz('Başka sınıf', ['DEF456']);
      await _pumpApp(tester, b);

      await tester.tap(find.text('Quiz').last);
      await tester.pumpAndSettle();
      expect(find.text('Herkese açık'), findsOneWidget);
      expect(find.text('Benim sınıfım'), findsOneWidget);
      expect(find.text('Başka sınıf'), findsNothing);

      // Sınıftan ayrılınca kod ekranına dönülür; sınıf quizleri görünmez.
      await b.account.leaveClass(aliUid);
      await tester.pumpAndSettle();
      expect(find.text('Benim sınıfım'), findsNothing);
      expect(find.text('Sınıfına katıl'), findsOneWidget);
    });
  });

  group('profil', () {
    testWidgets('sonuçları gösterir; çıkış yapınca giriş ekranına dönülür', (
      tester,
    ) async {
      final b = seededBackend(signedIn: true);
      b.results.addAll([
        QuizResult(
          uid: aliUid,
          score: 3,
          total: 10,
          createdAt: DateTime(2026, 12, 4, 18, 5),
        ),
        QuizResult(
          uid: aliUid,
          score: 8,
          total: 10,
          quizTitle: 'Ünite 1',
          createdAt: DateTime(2026, 12, 5, 9, 30),
        ),
      ]);
      await _pumpApp(tester, b);

      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();
      expect(find.text('2 quiz • ortalama %55'), findsOneWidget);
      expect(find.text('Ünite 1 • 8 / 10 doğru'), findsOneWidget);
      expect(find.text('Rastgele quiz • 3 / 10 doğru'), findsOneWidget);
      expect(find.text('05.12.2026 09:30'), findsOneWidget);

      await _tapText(tester, 'Çıkış yap');
      expect(find.text('Hesabına giriş yap'), findsOneWidget);
    });

    testWidgets('sınıfını gösterir; sınıf değiştirince kod ekranına döner', (
      tester,
    ) async {
      final b = seededBackend(signedIn: true);
      await _pumpApp(tester, b);
      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();
      expect(find.text('5-A / Ayşe Hoca'), findsOneWidget);
      expect(find.text('Sınıf kodu: ABC234'), findsOneWidget);

      await _tapText(tester, 'Sınıf değiştir');
      await _tapText(tester, 'Vazgeç');
      expect(b.profiles[aliUid]!.classId, aliClass);

      await _tapText(tester, 'Sınıf değiştir');
      await _tapText(tester, 'Sınıftan ayrıl');
      expect(b.profiles[aliUid]!.classId, isNull);
      expect(find.text('Sınıfına katıl'), findsOneWidget);
    });

    testWidgets('adını değiştirir', (tester) async {
      await _pumpApp(tester, seededBackend(signedIn: true));
      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Adını düzenle'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Ali Yılmaz');
      await _tapText(tester, 'Kaydet');
      expect(find.text('Ali Yılmaz'), findsOneWidget);
    });
  });

  testWidgets(
    'sunucu yoksa (çevrimdışı) giriş istenmez, Profil sekmesi olmaz',
    (tester) async {
      await tester.pumpWidget(const LearnEnglishApp());
      await tester.pumpAndSettle();
      expect(find.text('Kelime Kartları'), findsOneWidget);
      expect(find.text('Hesabına giriş yap'), findsNothing);
      expect(find.text('Profil'), findsNothing);
    },
  );
}
