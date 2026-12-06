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

Finder _field(String label) => find.widgetWithText(TextFormField, label);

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
    expect(
      authErrorMessage('invalid_credentials'),
      'E-posta veya şifre hatalı.',
    );
    expect(authErrorMessage('bilinmeyen'), contains('bilinmeyen'));
  });

  group('giriş', () {
    testWidgets('giriş yapılmamışsa giriş ekranı; doğru şifreyle ana ekran', (
      tester,
    ) async {
      await _pumpApp(tester, seededBackend());

      expect(find.text('Hesabına giriş yap'), findsOneWidget);
      await tester.enterText(_field('E-posta'), aliEmail);
      await tester.enterText(_field('Şifre'), aliPassword);
      await _tapText(tester, 'Giriş yap');

      expect(find.text('Kelime Kartları'), findsOneWidget);
      expect(find.text('Profil'), findsOneWidget);
    });

    testWidgets('yanlış şifrede Türkçe hata gösterilir', (tester) async {
      await _pumpApp(tester, seededBackend());

      await tester.enterText(_field('E-posta'), aliEmail);
      await tester.enterText(_field('Şifre'), 'Yanlis999');
      await _tapText(tester, 'Giriş yap');

      expect(find.text('E-posta veya şifre hatalı.'), findsOneWidget);
      expect(find.text('Kelime Kartları'), findsNothing);
    });

    testWidgets('form doğrulaması: geçersiz e-posta, boş şifre', (
      tester,
    ) async {
      await _pumpApp(tester, seededBackend());
      await tester.enterText(_field('E-posta'), 'ali');
      await _tapText(tester, 'Giriş yap');

      expect(find.text('Geçerli bir e-posta yaz.'), findsOneWidget);
      expect(find.text('Şifre gerekli.'), findsOneWidget);
    });

    testWidgets(
      'kayıt: şifre kuralı ve eşleşme denetlenir; onay e-postası beklenir',
      (tester) async {
        final b = MemoryBackend(requireEmailConfirmation: true);
        await _pumpApp(tester, b);

        await _tapText(tester, 'Hesabın yok mu? Kayıt ol');
        expect(find.text(kPasswordRule), findsOneWidget);
        await tester.enterText(_field('E-posta'), 'ayse@okul.com');
        await tester.enterText(_field('Şifre'), 'sifre123');
        await tester.enterText(_field('Şifre (tekrar)'), 'baska123');
        await _tapText(tester, 'Kayıt ol');
        expect(
          find.text('Şifrede en az bir büyük harf olmalı.'),
          findsOneWidget,
        );
        expect(find.text('Şifreler aynı değil.'), findsOneWidget);

        await tester.enterText(_field('Şifre'), 'Sifre1234');
        await tester.enterText(_field('Şifre (tekrar)'), 'Sifre1234');
        await _tapText(tester, 'Kayıt ol');
        expect(find.text('E-postanı onayla'), findsOneWidget);
        expect(find.textContaining('ayse@okul.com adresine'), findsOneWidget);
        expect(b.profiles.values.single.email, 'ayse@okul.com');

        // Onaylamadan giriş denerse uyarılır; onaydan sonra girer.
        await _tapText(tester, 'Giriş ekranına dön');
        await tester.enterText(_field('Şifre'), 'Sifre1234');
        await _tapText(tester, 'Giriş yap');
        expect(find.textContaining('onaylanmadı'), findsOneWidget);
        b.confirmEmail('ayse@okul.com');
        await _tapText(tester, 'Giriş yap');
        expect(find.text('Kelime Kartları'), findsOneWidget);
      },
    );

    testWidgets('e-posta onayı kapalıysa kayıttan sonra doğrudan girilir', (
      tester,
    ) async {
      await _pumpApp(tester, seededBackend());
      await _tapText(tester, 'Hesabın yok mu? Kayıt ol');
      await tester.enterText(_field('E-posta'), 'ayse@okul.com');
      await tester.enterText(_field('Şifre'), 'Sifre1234');
      await tester.enterText(_field('Şifre (tekrar)'), 'Sifre1234');
      await _tapText(tester, 'Kayıt ol');
      expect(find.text('Kelime Kartları'), findsOneWidget);
    });

    testWidgets(
      'şifremi unuttum: e-posta yoksa uyarır, varsa bağlantı gönderir',
      (tester) async {
        final b = seededBackend();
        await _pumpApp(tester, b);

        await _tapText(tester, 'Şifremi unuttum');
        expect(
          find.text('Şifre sıfırlamak için önce e-postanı yaz.'),
          findsOneWidget,
        );

        await tester.enterText(_field('E-posta'), aliEmail);
        await _tapText(tester, 'Şifremi unuttum');
        expect(b.resetRequests, [aliEmail]);
      },
    );

    testWidgets('sıfırlama bağlantısıyla gelince yeni şifre istenir', (
      tester,
    ) async {
      final b = seededBackend();
      await _pumpApp(tester, b);
      b.auth.openRecoveryLink(aliEmail);
      await tester.pumpAndSettle();

      expect(find.text('Yeni şifre belirle'), findsOneWidget);
      await tester.enterText(_field('Yeni şifre'), 'kisa');
      await tester.enterText(_field('Yeni şifre (tekrar)'), 'kisa');
      await _tapText(tester, 'Şifreyi kaydet');
      expect(find.text('Şifre en az 8 karakter olmalı.'), findsOneWidget);

      await tester.enterText(_field('Yeni şifre'), 'YeniSifre9');
      await tester.enterText(_field('Yeni şifre (tekrar)'), 'YeniSifre9');
      await _tapText(tester, 'Şifreyi kaydet');
      expect(find.text('Kelime Kartları'), findsOneWidget);
      expect(b.accounts[aliEmail]!.password, 'YeniSifre9');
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
      final b = seededBackend(signedIn: true, aliClass: 'ABC234')
        ..addClass('ABC234', '5-A', teacherId: 't1');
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
        expect(saved.classId, isNull);
      },
    );

    testWidgets('sınıfa atanmış quizi yalnızca o sınıfın öğrencisi görür', (
      tester,
    ) async {
      final b = seededBackend(signedIn: true, aliClass: 'ABC234');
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

      // Sınıftan ayrılınca yalnızca herkese açık quiz kalır.
      await b.account.leaveClass(aliUid);
      await tester.pumpAndSettle();
      expect(find.text('Benim sınıfım'), findsNothing);
      expect(find.text('Herkese açık'), findsOneWidget);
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

    testWidgets('sınıf koduyla katılır, yanlış kodda uyarır, ayrılabilir', (
      tester,
    ) async {
      final b = seededBackend(signedIn: true)
        ..addClass('ABC234', '5-A', teacherId: 't1');
      await _pumpApp(tester, b);
      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Sınıf kodu'),
        'YANLIS',
      );
      await _tapText(tester, 'Katıl');
      expect(find.text('Bu kodla bir sınıf bulunamadı.'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, 'Sınıf kodu'),
        'abc234',
      );
      await _tapText(tester, 'Katıl');
      expect(find.text('5-A'), findsOneWidget);
      expect(find.text('Sınıf kodu: ABC234'), findsOneWidget);
      expect(b.profiles[aliUid]!.classId, 'ABC234');

      await _tapText(tester, 'Ayrıl');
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
