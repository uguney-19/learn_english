import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:learn_english/data/word.dart';
import 'package:learn_english/main.dart';
import 'package:learn_english/services/app_services.dart';
import 'package:learn_english/services/auth_service.dart';
import 'package:learn_english/services/progress_repository.dart';

import 'fakes.dart';

Future<void> _pumpApp(
  WidgetTester tester, {
  required FakeAuthService auth,
  FakeWordRepository? words,
  FakeProgressRepository? progress,
}) async {
  await tester.pumpWidget(
    LearnEnglishApp(
      services: AppServices(
        auth: auth,
        words: words ?? FakeWordRepository(),
        progress: progress ?? FakeProgressRepository(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapText(WidgetTester tester, String text) async {
  final f = find.text(text);
  await tester.ensureVisible(f);
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  group('Word.fromMap', () {
    test('geçerli belgeyi okur, boşlukları kırpar', () {
      final w = Word.fromMap({
        'english': ' cat ',
        'turkish': 'kedi',
        'example': 'A cat.',
      });
      expect(w?.english, 'cat');
      expect(w?.turkish, 'kedi');
    });

    test('örnek cümle yoksa boş kabul eder', () {
      expect(Word.fromMap({'english': 'cat', 'turkish': 'kedi'})?.example, '');
    });

    test('eksik ya da hatalı alanlarda null döner', () {
      expect(Word.fromMap({'english': 'cat'}), isNull);
      expect(Word.fromMap({'english': 1, 'turkish': 'kedi'}), isNull);
      expect(Word.fromMap({'english': ' ', 'turkish': 'kedi'}), isNull);
    });
  });

  test('Firebase hata kodları Türkçe mesaja çevrilir', () {
    expect(
      authErrorMessage('invalid-credential'),
      'E-posta veya şifre hatalı.',
    );
    expect(authErrorMessage('bilinmeyen'), contains('bilinmeyen'));
  });

  testWidgets(
    'giriş yapılmamışsa giriş ekranı açılır; doğru şifreyle ana ekrana geçilir',
    (tester) async {
      final auth = FakeAuthService(accounts: {'ali@okul.com': 'gizli123'});
      await _pumpApp(tester, auth: auth);

      expect(find.text('Hesabına giriş yap'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'E-posta'),
        'ali@okul.com',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Şifre'),
        'gizli123',
      );
      await _tapText(tester, 'Giriş yap');

      expect(find.text('Kelime Kartları'), findsOneWidget);
      expect(find.text('Profil'), findsOneWidget);
    },
  );

  testWidgets('yanlış şifrede Türkçe hata gösterilir', (tester) async {
    final auth = FakeAuthService(accounts: {'ali@okul.com': 'gizli123'});
    await _pumpApp(tester, auth: auth);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'E-posta'),
      'ali@okul.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Şifre'),
      'yanlis99',
    );
    await _tapText(tester, 'Giriş yap');

    expect(find.text('E-posta veya şifre hatalı.'), findsOneWidget);
    expect(find.text('Kelime Kartları'), findsNothing);
  });

  testWidgets('form doğrulaması: geçersiz e-posta ve kısa şifre', (
    tester,
  ) async {
    await _pumpApp(tester, auth: FakeAuthService());

    await tester.enterText(
      find.widgetWithText(TextFormField, 'E-posta'),
      'ali',
    );
    await tester.enterText(find.widgetWithText(TextFormField, 'Şifre'), '123');
    await _tapText(tester, 'Giriş yap');

    expect(find.text('Geçerli bir e-posta yaz.'), findsOneWidget);
    expect(find.text('Şifre en az 6 karakter olmalı.'), findsOneWidget);
  });

  testWidgets('kayıt: şifreler aynı değilse uyarır, aynıysa hesap açılır', (
    tester,
  ) async {
    final auth = FakeAuthService();
    await _pumpApp(tester, auth: auth);

    await _tapText(tester, 'Hesabın yok mu? Kayıt ol');
    expect(find.text('Yeni hesap oluştur'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'E-posta'),
      'ayse@okul.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Şifre'),
      'sifre123',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Şifre (tekrar)'),
      'baska123',
    );
    await _tapText(tester, 'Kayıt ol');
    expect(find.text('Şifreler aynı değil.'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Şifre (tekrar)'),
      'sifre123',
    );
    await _tapText(tester, 'Kayıt ol');

    expect(auth.accounts['ayse@okul.com'], 'sifre123');
    expect(find.text('Kelime Kartları'), findsOneWidget);
  });

  testWidgets(
    'şifremi unuttum: e-posta yoksa uyarır, varsa bağlantı gönderir',
    (tester) async {
      final auth = FakeAuthService();
      await _pumpApp(tester, auth: auth);

      await _tapText(tester, 'Şifremi unuttum');
      expect(
        find.text('Şifre sıfırlamak için önce e-postanı yaz.'),
        findsOneWidget,
      );
      expect(auth.resetRequests, isEmpty);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'E-posta'),
        'ali@okul.com',
      );
      await _tapText(tester, 'Şifremi unuttum');
      expect(auth.resetRequests, ['ali@okul.com']);
      expect(
        find.text('Şifre sıfırlama bağlantısı e-postana gönderildi.'),
        findsOneWidget,
      );
    },
  );

  testWidgets('bitirilen quiz sonucu öğrencinin hesabına kaydedilir', (
    tester,
  ) async {
    final progress = FakeProgressRepository();
    final auth = FakeAuthService(
      signedIn: const AppUser(uid: 'u1', email: 'ali@okul.com'),
    );
    await _pumpApp(tester, auth: auth, progress: progress);

    await tester.tap(find.text('Quiz').last);
    await tester.pumpAndSettle();

    for (var i = 0; i < testWords.length; i++) {
      final word = testWords.firstWhere(
        (w) => find.text(w.english).evaluate().isNotEmpty,
      );
      await _tapText(tester, word.turkish);
      await _tapText(
        tester,
        i == testWords.length - 1 ? 'Sonucu gör' : 'Sonraki soru',
      );
    }

    expect(find.text('Quiz bitti!'), findsOneWidget);
    expect(progress.saved, hasLength(1));
    expect(progress.saved.single.uid, 'u1');
    expect(progress.saved.single.score, 4);
    expect(progress.saved.single.total, 4);
  });

  testWidgets(
    'profil sonuçları gösterir; çıkış yapınca giriş ekranına dönülür',
    (tester) async {
      final progress = FakeProgressRepository()
        ..setResults([
          QuizResult(
            score: 8,
            total: 10,
            createdAt: DateTime(2026, 12, 5, 9, 30),
          ),
          QuizResult(
            score: 3,
            total: 10,
            createdAt: DateTime(2026, 12, 4, 18, 5),
          ),
        ]);
      final auth = FakeAuthService(
        signedIn: const AppUser(uid: 'u1', email: 'ali@okul.com'),
      );
      await _pumpApp(tester, auth: auth, progress: progress);

      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();

      expect(find.text('ali@okul.com'), findsOneWidget);
      expect(find.text('2 quiz • ortalama %55'), findsOneWidget);
      expect(find.text('8 / 10 doğru'), findsOneWidget);
      expect(find.text('05.12.2026 09:30'), findsOneWidget);

      await _tapText(tester, 'Çıkış yap');
      expect(find.text('Hesabına giriş yap'), findsOneWidget);
    },
  );

  testWidgets('kelimeler sunucudan alınamazsa örnek listeyle devam edilir', (
    tester,
  ) async {
    final auth = FakeAuthService(
      signedIn: const AppUser(uid: 'u1', email: 'ali@okul.com'),
    );
    await _pumpApp(tester, auth: auth, words: FakeWordRepository(fail: true));

    expect(
      find.text('Kelimeler sunucudan alınamadı, örnek liste kullanılıyor.'),
      findsOneWidget,
    );
    expect(find.text('1 / 20'), findsOneWidget);
  });

  testWidgets(
    'Firebase yoksa (çevrimdışı) giriş istenmez, Profil sekmesi olmaz',
    (tester) async {
      await tester.pumpWidget(const LearnEnglishApp());
      await tester.pumpAndSettle();

      expect(find.text('Kelime Kartları'), findsOneWidget);
      expect(find.text('Hesabına giriş yap'), findsNothing);
      expect(find.text('Profil'), findsNothing);
    },
  );
}
