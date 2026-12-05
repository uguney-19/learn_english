import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learn_english/main.dart';
import 'package:learn_english/services/auth_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

Future<void> _pumpApp(
  WidgetTester tester, {
  required FakeAuthService auth,
  FakeFirebaseFirestore? db,
}) async {
  await tester.pumpWidget(
    LearnEnglishApp(services: onlineServices(auth, db ?? await seededDb())),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapText(WidgetTester tester, String text) async {
  final f = find.text(text);
  await tester.ensureVisible(f);
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Finder _field(String label) => find.widgetWithText(TextFormField, label);

const _ali = AppUser(uid: 'u1', email: 'ali@okul.com');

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

  test('Firebase hata kodları Türkçe mesaja çevrilir', () {
    expect(
      authErrorMessage('invalid-credential'),
      'E-posta veya şifre hatalı.',
    );
    expect(authErrorMessage('bilinmeyen'), contains('bilinmeyen'));
  });

  group('giriş', () {
    testWidgets(
      'giriş yapılmamışsa giriş ekranı; doğru şifreyle ana ekran ve profil belgesi',
      (tester) async {
        final db = await seededDb();
        final auth = FakeAuthService(accounts: {'ali@okul.com': 'gizli123'});
        await _pumpApp(tester, auth: auth, db: db);

        expect(find.text('Hesabına giriş yap'), findsOneWidget);
        await tester.enterText(_field('E-posta'), 'ali@okul.com');
        await tester.enterText(_field('Şifre'), 'gizli123');
        await _tapText(tester, 'Giriş yap');

        expect(find.text('Kelime Kartları'), findsOneWidget);
        expect(find.text('Profil'), findsOneWidget);
        final profile = await db
            .collection('users')
            .doc('uid-ali@okul.com')
            .get();
        expect(profile.data()?['email'], 'ali@okul.com');
      },
    );

    testWidgets('yanlış şifrede Türkçe hata gösterilir', (tester) async {
      final auth = FakeAuthService(accounts: {'ali@okul.com': 'gizli123'});
      await _pumpApp(tester, auth: auth);

      await tester.enterText(_field('E-posta'), 'ali@okul.com');
      await tester.enterText(_field('Şifre'), 'yanlis99');
      await _tapText(tester, 'Giriş yap');

      expect(find.text('E-posta veya şifre hatalı.'), findsOneWidget);
      expect(find.text('Kelime Kartları'), findsNothing);
    });

    testWidgets('form doğrulaması: geçersiz e-posta ve kısa şifre', (
      tester,
    ) async {
      await _pumpApp(tester, auth: FakeAuthService());
      await tester.enterText(_field('E-posta'), 'ali');
      await tester.enterText(_field('Şifre'), '123');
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
      await tester.enterText(_field('E-posta'), 'ayse@okul.com');
      await tester.enterText(_field('Şifre'), 'sifre123');
      await tester.enterText(_field('Şifre (tekrar)'), 'baska123');
      await _tapText(tester, 'Kayıt ol');
      expect(find.text('Şifreler aynı değil.'), findsOneWidget);

      await tester.enterText(_field('Şifre (tekrar)'), 'sifre123');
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

        await tester.enterText(_field('E-posta'), 'ali@okul.com');
        await _tapText(tester, 'Şifremi unuttum');
        expect(auth.resetRequests, ['ali@okul.com']);
      },
    );
  });

  group('içerik', () {
    testWidgets('kelimeler sunucudan gelir; seviye filtresi kartları süzer', (
      tester,
    ) async {
      await _pumpApp(tester, auth: FakeAuthService(signedIn: _ali));

      expect(find.text('1 / 4'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilterChip, 'A2'));
      await tester.pumpAndSettle();
      expect(find.text('1 / 2'), findsOneWidget);
      expect(find.text('house'), findsOneWidget);
    });

    testWidgets('sunucuda 2\'den az kelime varsa örnek liste kullanılır', (
      tester,
    ) async {
      await _pumpApp(
        tester,
        auth: FakeAuthService(signedIn: _ali),
        db: FakeFirebaseFirestore(),
      );
      expect(find.text('1 / 20'), findsOneWidget);
    });

    testWidgets('kelimeler alınamazsa uyarı ve örnek liste', (tester) async {
      await _pumpApp(
        tester,
        auth: FakeAuthService(signedIn: _ali),
        db: _BrokenWordsDb(),
      );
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
      final db = await seededDb();
      await db.collection('classes').doc('C1').set({
        'name': '5-A',
        'teacherId': 't1',
      });
      await db.collection('users').doc('u1').set({
        'email': 'ali@okul.com',
        'displayName': '',
        'classId': 'C1',
      });
      await _pumpApp(
        tester,
        auth: FakeAuthService(signedIn: _ali),
        db: db,
      );

      await tester.tap(find.text('Quiz').last);
      await tester.pumpAndSettle();
      await _tapText(tester, 'Başla (4 kelimeden)');
      for (var i = 0; i < 4; i++) {
        await _answer(tester, wrong: i == 0, last: i == 3);
      }
      expect(find.text('3 / 4 doğru'), findsOneWidget);

      final saved = (await db.collection('users/u1/quizResults').get())
          .docs
          .single
          .data();
      expect(saved['score'], 3);
      expect(saved['total'], 4);
      expect((saved['wrongWords'] as List), hasLength(1));
      expect(saved['classId'], 'C1');
      expect(saved.containsKey('quizId'), isFalse);
    });

    testWidgets(
      'hazır quiz listelenir; taslak görünmez; çözülünce quiz bilgisiyle kaydedilir',
      (tester) async {
        final db = await seededDb();
        await db.collection('quizzes').doc('q1').set({
          'title': 'Ünite 1',
          'description': 'Yiyecekler',
          'wordIds': ['w0', 'w3'],
          'level': 'A1',
          'published': true,
        });
        await db.collection('quizzes').doc('q2').set({
          'title': 'Taslak quiz',
          'wordIds': ['w0', 'w1'],
          'published': false,
        });
        await _pumpApp(
          tester,
          auth: FakeAuthService(signedIn: _ali),
          db: db,
        );

        await tester.tap(find.text('Quiz').last);
        await tester.pumpAndSettle();
        expect(find.text('Taslak quiz'), findsNothing);
        expect(find.text('Yiyecekler • 2 soru'), findsOneWidget);

        await _tapText(tester, 'Ünite 1');
        for (var i = 0; i < 2; i++) {
          await _answer(tester, last: i == 1);
        }
        final saved = (await db.collection('users/u1/quizResults').get())
            .docs
            .single
            .data();
        expect(saved['quizId'], 'q1');
        expect(saved['quizTitle'], 'Ünite 1');
        expect(saved['score'], 2);
        expect(saved.containsKey('classId'), isFalse);
      },
    );

    testWidgets('sınıfa atanmış quizi yalnızca o sınıfın öğrencisi görür', (
      tester,
    ) async {
      final db = await seededDb();
      await db.collection('users').doc('u1').set({
        'email': 'ali@okul.com',
        'displayName': 'Ali',
        'classId': 'C1',
      });
      Future<void> quiz(String id, String title, List<String> classIds) =>
          db.collection('quizzes').doc(id).set({
            'title': title,
            'wordIds': ['w0', 'w1'],
            'published': true,
            'classIds': classIds,
          });
      await quiz('q1', 'Herkese açık', []);
      await quiz('q2', 'Benim sınıfım', ['C1', 'C9']);
      await quiz('q3', 'Başka sınıf', ['C2']);
      await _pumpApp(
        tester,
        auth: FakeAuthService(signedIn: _ali),
        db: db,
      );

      await tester.tap(find.text('Quiz').last);
      await tester.pumpAndSettle();
      expect(find.text('Herkese açık'), findsOneWidget);
      expect(find.text('Benim sınıfım'), findsOneWidget);
      expect(find.text('Başka sınıf'), findsNothing);

      // Sınıftan ayrılınca yalnızca herkese açık quiz kalır.
      await db.collection('users').doc('u1').update({'classId': null});
      await tester.pumpAndSettle();
      expect(find.text('Benim sınıfım'), findsNothing);
      expect(find.text('Herkese açık'), findsOneWidget);
    });
  });

  group('profil', () {
    testWidgets('sonuçları gösterir; çıkış yapınca giriş ekranına dönülür', (
      tester,
    ) async {
      final db = await seededDb();
      await db.collection('users/u1/quizResults').add({
        'score': 8,
        'total': 10,
        'quizTitle': 'Ünite 1',
        'createdAt': Timestamp.fromDate(DateTime(2026, 12, 5, 9, 30)),
      });
      await db.collection('users/u1/quizResults').add({
        'score': 3,
        'total': 10,
        'createdAt': Timestamp.fromDate(DateTime(2026, 12, 4, 18, 5)),
      });
      await _pumpApp(
        tester,
        auth: FakeAuthService(signedIn: _ali),
        db: db,
      );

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
      final db = await seededDb();
      await db.collection('classes').doc('ABC234').set({
        'name': '5-A',
        'teacherId': 't1',
      });
      await _pumpApp(
        tester,
        auth: FakeAuthService(signedIn: _ali),
        db: db,
      );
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
      expect((await db.doc('users/u1').get()).data()?['classId'], 'ABC234');

      await _tapText(tester, 'Ayrıl');
      expect(find.text('Sınıfına katıl'), findsOneWidget);
    });

    testWidgets('adını değiştirir', (tester) async {
      final db = await seededDb();
      await _pumpApp(
        tester,
        auth: FakeAuthService(signedIn: _ali),
        db: db,
      );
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

/// `words` koleksiyonunu okurken hata veren sahte veritabanı (ağ hatası benzetimi).
class _BrokenWordsDb extends FakeFirebaseFirestore {
  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      path == 'words'
      ? throw FirebaseException(plugin: 'test', code: 'unavailable')
      : super.collection(path);
}
