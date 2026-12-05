import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learn_core/learn_core.dart';
import 'package:learn_english_admin/main.dart';
import 'package:learn_english_admin/pages/dashboard_page.dart';
import 'package:learn_english_admin/pages/quizzes_page.dart';
import 'package:learn_english_admin/pages/words_page.dart';
import 'package:learn_english_admin/session.dart';
import 'package:learn_english_admin/theme.dart';
import 'package:learn_english_admin/widgets/common.dart';
import 'package:material_ui/material_ui.dart';

Future<FakeFirebaseFirestore> _seed() async {
  final db = FakeFirebaseFirestore();
  await db.doc('roles/admin1').set({'role': 'admin'});
  await db.doc('roles/t1').set({'role': 'teacher'});
  await db.doc('users/admin1').set({
    'email': 'admin@okul.com',
    'displayName': 'Müdür',
  });
  await db.doc('users/t1').set({
    'email': 'ogretmen@okul.com',
    'displayName': 'Ayşe Hoca',
  });
  await db.doc('users/s1').set({
    'email': 'ali@okul.com',
    'displayName': 'Ali',
    'classId': 'C1',
  });
  await db.doc('users/s2').set({
    'email': 'veli@okul.com',
    'displayName': 'Veli',
    'classId': 'C1',
  });
  await db.doc('users/s3').set({'email': 'can@okul.com', 'displayName': ''});
  await db.doc('classes/C1').set({'name': '5-A', 'teacherId': 't1'});
  for (final (i, w) in [
    ('cat', 'kedi', 'A1'),
    ('dog', 'köpek', 'A1'),
    ('bird', 'kuş', 'A2'),
  ].indexed) {
    await db.doc('words/w$i').set({
      'english': w.$1,
      'turkish': w.$2,
      'level': w.$3,
      'category': 'Hayvanlar',
      'createdBy': 't1',
    });
  }
  await db.doc('quizzes/q1').set({
    'title': 'Hayvanlar',
    'wordIds': ['w0', 'w1'],
    'published': true,
    'createdBy': 't1',
  });
  final now = DateTime.now();
  Timestamp at(int daysAgo) =>
      Timestamp.fromDate(now.subtract(Duration(days: daysAgo)));
  await db.collection('users/s1/quizResults').add({
    'score': 8,
    'total': 10,
    'createdAt': at(0),
    'classId': 'C1',
    'wrongWords': ['cat', 'dog'],
  });
  await db.collection('users/s2/quizResults').add({
    'score': 4,
    'total': 10,
    'createdAt': at(1),
    'classId': 'C1',
    'wrongWords': ['cat'],
  });
  await db.collection('users/s3/quizResults').add({
    'score': 3,
    'total': 5,
    'createdAt': at(2),
  });
  return db;
}

MockFirebaseAuth _auth(String uid, String email) => MockFirebaseAuth(
  signedIn: true,
  mockUser: MockUser(uid: uid, email: email),
);

Future<void> _pump(WidgetTester tester, Widget app) async {
  tester.view.physicalSize = const Size(1600, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app);
  await tester.pumpAndSettle();
}

/// Sol menüdeki sayfa bağlantısı (aynı metin sayfada da geçebilir).
Finder _nav(String label) => find.descendant(
  of: find.byType(NavigationRail),
  matching: find.text(label),
);

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  test('kota dolunca anlaşılır hata mesajı', () {
    expect(
      firestoreErrorMessage(
        FirebaseException(
          plugin: 'cloud_firestore',
          code: 'resource-exhausted',
        ),
      ),
      contains('günlük kullanım kotası doldu'),
    );
  });

  testWidgets('sayfa değiştirip geri dönünce sayfa yeniden kurulmaz', (
    tester,
  ) async {
    final db = await _seed();
    await _pump(
      tester,
      AdminApp(auth: _auth('admin1', 'admin@okul.com'), db: db),
    );
    await _tap(tester, _nav('Kelimeler'));
    final state = tester.state(find.byType(WordsPage));
    await _tap(tester, _nav('Quizler'));
    expect(find.byType(WordsPage), findsNothing); // gizli
    await _tap(tester, _nav('Kelimeler'));
    expect(tester.state(find.byType(WordsPage)), same(state));
  });

  testWidgets('giriş yapılmamışsa giriş sayfası', (tester) async {
    await _pump(
      tester,
      AdminApp(auth: MockFirebaseAuth(), db: FakeFirebaseFirestore()),
    );
    expect(find.text('Yönetim Paneli'), findsOneWidget);
  });

  testWidgets('öğretmen kaydında şifre iki kez istenir ve eşleşmeli', (
    tester,
  ) async {
    final auth = MockFirebaseAuth();
    await _pump(tester, AdminApp(auth: auth, db: FakeFirebaseFirestore()));
    expect(find.text('Şifre (tekrar)'), findsNothing); // girişte yok

    await _tap(tester, find.text('Öğretmen hesabın yok mu? Oluştur'));
    await tester.enterText(
      find.widgetWithText(TextFormField, 'E-posta'),
      'yeni@okul.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Şifre'),
      'sifre123',
    );
    await _tap(tester, find.text('Hesap oluştur').last);
    expect(find.text('Şifreyi tekrar yaz.'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Şifre (tekrar)'),
      'sifre124',
    );
    await _tap(tester, find.text('Hesap oluştur').last);
    expect(find.text('Şifreler aynı değil.'), findsOneWidget);
    expect(auth.currentUser, isNull);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Şifre (tekrar)'),
      'sifre123',
    );
    await _tap(tester, find.text('Hesap oluştur').last);
    expect(find.text('Şifreler aynı değil.'), findsNothing);
    expect(auth.currentUser?.email, 'yeni@okul.com');
  });

  testWidgets('öğrenci hesabı panele giremez; profil belgesi oluşturulur', (
    tester,
  ) async {
    final db = FakeFirebaseFirestore();
    await _pump(tester, AdminApp(auth: _auth('s9', 'ogr@okul.com'), db: db));
    expect(find.text('Bu panele erişim yetkin yok'), findsOneWidget);
    expect((await db.doc('users/s9').get()).data()?['email'], 'ogr@okul.com');
  });

  testWidgets(
    'admin: dashboard tüm okulun sayılarını ve grafiklerini gösterir',
    (tester) async {
      final db = await _seed();
      await _pump(
        tester,
        AdminApp(auth: _auth('admin1', 'admin@okul.com'), db: db),
      );

      expect(find.text('Genel Bakış'), findsWidgets);
      expect(find.text('Kullanıcılar'), findsOneWidget); // yalnız admin
      // 3 öğrenci (öğretmen/admin sayılmaz), 3 kelime, 1 yayında quiz, 3 quiz, başarı 15/25.
      expect(find.text('Öğrenciler'), findsWidgets);
      expect(find.text('3 öğrenci son 14 günde aktif'), findsOneWidget);
      expect(find.text('1 kategori'), findsOneWidget);
      expect(find.text('%60'), findsWidgets);
      expect(find.text('Günlük çözülen quiz'), findsOneWidget);
      expect(find.text('Günlük ortalama başarı'), findsOneWidget);
      // En çok yanlış yapılan: cat (2), dog (1).
      expect(find.byTooltip('cat: 2 yanlış'), findsOneWidget);
      expect(find.text('Ali'), findsOneWidget);
    },
  );

  testWidgets(
    'öğretmen: dashboard yalnız kendi sınıfını gösterir; Kullanıcılar menüsü yok',
    (tester) async {
      final db = await _seed();
      await _pump(
        tester,
        AdminApp(auth: _auth('t1', 'ogretmen@okul.com'), db: db),
      );

      expect(find.text('Sınıfının son 14 günü'), findsOneWidget);
      expect(find.text('Kullanıcılar'), findsNothing);
      expect(find.text('2 öğrenci son 14 günde aktif'), findsOneWidget);
      expect(find.text('Bilinmeyen öğrenci'), findsNothing);
    },
  );

  testWidgets('öğretmenin sınıfı yoksa sınıf açması istenir', (tester) async {
    final db = FakeFirebaseFirestore();
    await db.doc('roles/t2').set({'role': 'teacher'});
    await _pump(tester, AdminApp(auth: _auth('t2', 'yeni@okul.com'), db: db));
    expect(find.textContaining('Henüz sınıfın yok'), findsOneWidget);
  });

  testWidgets('kelime ekler; aynı kelimeyi ikinci kez eklemeye izin vermez', (
    tester,
  ) async {
    final db = await _seed();
    await _pump(
      tester,
      AdminApp(auth: _auth('t1', 'ogretmen@okul.com'), db: db),
    );
    await _tap(tester, _nav('Kelimeler'));
    expect(find.text('3 kelime'), findsOneWidget);

    await _tap(tester, find.text('Kelime ekle'));
    await tester.enterText(
      find.widgetWithText(TextFormField, 'İngilizce *'),
      'Cat',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Türkçe anlamı *'),
      'kedi',
    );
    await _tap(tester, find.text('Kaydet'));
    expect(find.text('Bu kelime zaten listede.'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'İngilizce *'),
      'horse',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Türkçe anlamı *'),
      'at',
    );
    await _tap(tester, find.text('Kaydet'));
    expect(find.text('4 kelime'), findsOneWidget);
    final added =
        (await db
                .collection('words')
                .where('english', isEqualTo: 'horse')
                .get())
            .docs
            .single
            .data();
    expect(added['createdBy'], 't1');
  });

  testWidgets('CSV yapıştırınca önizler; yalnız yeni kelimeleri içe aktarır', (
    tester,
  ) async {
    final db = await _seed();
    await _pump(
      tester,
      AdminApp(auth: _auth('admin1', 'admin@okul.com'), db: db),
    );
    await _tap(tester, _nav('Kelimeler'));
    await _tap(tester, find.text('CSV içe aktar').first);

    await tester.enterText(
      find.byType(TextField).last,
      'ingilizce;türkçe;seviye\ncat;kedi;A1\nfish;balık;A1\nfrog;kurbağa;Z9\nlion;aslan;A2\n',
    );
    await tester.pumpAndSettle();
    expect(find.text('2 kelimeyi içe aktar'), findsOneWidget);
    expect(find.textContaining('Seviye "Z9" geçersiz'), findsOneWidget);

    await _tap(tester, find.text('2 kelimeyi içe aktar'));
    expect(find.text('5 kelime'), findsOneWidget);
    expect(
      find.text('2 kelime eklendi, 1 kelime zaten vardı (atlandı).'),
      findsOneWidget,
    );
  });

  testWidgets('quiz oluşturur: en az 2 kelime ister, kaydedince listeler', (
    tester,
  ) async {
    final db = await _seed();
    await _pump(
      tester,
      AdminApp(auth: _auth('t1', 'ogretmen@okul.com'), db: db),
    );
    await _tap(tester, _nav('Quizler'));
    expect(find.text('Yayında'), findsOneWidget);

    await _tap(tester, find.text('Quiz oluştur'));
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Başlık *'),
      'Kuşlar ve köpekler',
    );
    await _tap(tester, find.text('bird – kuş'));
    await _tap(tester, find.text('Kaydet'));
    expect(find.text('En az 2, en fazla 100 kelime seç.'), findsOneWidget);

    await _tap(tester, find.text('dog – köpek'));
    // Birden çok seviye seçilebilir; sıra seçim sırasından bağımsızdır.
    await _tap(tester, find.widgetWithText(FilterChip, 'C1'));
    await _tap(tester, find.widgetWithText(FilterChip, 'A1'));
    // Yalnızca öğretmenin kendi sınıfı seçilebilir.
    expect(find.widgetWithText(FilterChip, '5-A'), findsOneWidget);
    await _tap(tester, find.widgetWithText(FilterChip, '5-A'));
    await _tap(tester, find.text('Kaydet'));
    expect(find.text('Kuşlar ve köpekler'), findsOneWidget);
    expect(find.text('Taslak'), findsOneWidget);
    expect(find.text('5-A'), findsOneWidget); // yeni quizin kartında
    expect(find.text('Tüm öğrenciler'), findsOneWidget); // eski quiz

    final saved =
        (await db
                .collection('quizzes')
                .where('title', isEqualTo: 'Kuşlar ve köpekler')
                .get())
            .docs
            .single
            .data();
    expect(saved['wordIds'], ['w2', 'w1']); // kelime listesi sırası: bird, dog
    expect(saved['published'], false);
    expect(saved['createdBy'], 't1');
    expect(saved['classIds'], ['C1']);
    expect(saved['levels'], ['A1', 'C1']);
    expect(saved['level'], 'A1');
    expect(find.text('A1, C1'), findsOneWidget); // kartta
  });

  testWidgets('quiz penceresinde kategoriye göre süzüp hepsini seçer', (
    tester,
  ) async {
    final db = await _seed();
    for (final (id, en, tr) in [
      ('f1', 'apple', 'elma'),
      ('f2', 'bread', 'ekmek'),
    ]) {
      await db.doc('words/$id').set({
        'english': en,
        'turkish': tr,
        'level': 'A1',
        'category': 'Yiyecek',
        'createdBy': 't1',
      });
    }
    await _pump(
      tester,
      AdminApp(auth: _auth('t1', 'ogretmen@okul.com'), db: db),
    );
    await _tap(tester, _nav('Quizler'));
    await _tap(tester, find.text('Quiz oluştur'));
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Başlık *'),
      'Yiyecekler',
    );
    expect(find.text('Görünen 5 kelimeyi seç'), findsOneWidget);

    await _tap(tester, find.byType(DropdownMenu<String>).last); // Kategori
    await _tap(tester, find.text('Yiyecek (2)').last);
    expect(find.text('apple – elma'), findsOneWidget);
    expect(find.text('cat – kedi'), findsNothing);

    // Seviye süzgeci çoklu: A1 seçili, sonra A2 eklenir.
    await _tap(tester, find.text('Seviye: Tümü'));
    await _tap(tester, find.text('A2 (1)'));
    expect(find.text('apple – elma'), findsNothing); // Yiyecek + A2: yok
    await _tap(tester, find.text('A1 (4)'));
    expect(find.text('Seviye: A1, A2'), findsOneWidget);
    await tester.tap(find.text('Quiz oluştur').last); // menüyü kapat
    await tester.pumpAndSettle();
    expect(find.text('apple – elma'), findsOneWidget);

    await _tap(tester, find.text('Görünen 2 kelimeyi seç'));
    expect(find.text('2 seçili'), findsOneWidget);
    await _tap(tester, find.text('Kaydet'));

    final saved =
        (await db
                .collection('quizzes')
                .where('title', isEqualTo: 'Yiyecekler')
                .get())
            .docs
            .single
            .data();
    expect(saved['wordIds'], ['f1', 'f2']);
  });

  testWidgets('quiz penceresinde istenen sayıda rastgele kelime seçer', (
    tester,
  ) async {
    final db = await _seed();
    for (var i = 0; i < 4; i++) {
      await db.doc('words/x$i').set({
        'english': 'word$i',
        'turkish': 'kelime$i',
        'level': 'B1',
        'category': 'Fiiller',
        'createdBy': 't1',
      });
    }
    await _pump(
      tester,
      AdminApp(auth: _auth('t1', 'ogretmen@okul.com'), db: db),
    );
    await _tap(tester, _nav('Quizler'));
    await _tap(tester, find.text('Quiz oluştur'));
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Başlık *'),
      'Rastgele fiiller',
    );
    // Yalnızca B1 (4 kelime) listelensin.
    await _tap(tester, find.text('Seviye: Tümü'));
    await _tap(tester, find.text('B1 (4)'));
    await tester.tap(find.text('Quiz oluştur').last); // menüyü kapat
    await tester.pumpAndSettle();

    final count = find.byKey(const ValueKey('random-count'));
    await tester.enterText(count, '3');
    await _tap(tester, find.text('Rastgele seç'));
    expect(find.text('3 seçili'), findsOneWidget);
    expect(find.text('3 kelime rastgele seçildi.'), findsOneWidget);

    // Seçilmemiş yalnızca 1 kelime kaldı: hepsi alınır, yinelenen olmaz.
    await _tap(tester, find.text('Rastgele seç'));
    expect(find.text('4 seçili'), findsOneWidget);
    expect(
      find.text('Listede seçilmemiş 1 kelime vardı; hepsi seçildi.'),
      findsOneWidget,
    );

    // Seçimi temizle, 2 rastgele kelimeyle kaydet.
    await _tap(tester, find.byTooltip('Seçimi temizle'));
    expect(find.text('0 seçili'), findsOneWidget);
    await tester.enterText(count, '2');
    await _tap(tester, find.text('Rastgele seç'));
    await _tap(tester, find.text('Kaydet'));

    final saved =
        (await db
                .collection('quizzes')
                .where('title', isEqualTo: 'Rastgele fiiller')
                .get())
            .docs
            .single
            .data();
    final ids = (saved['wordIds'] as List).cast<String>();
    expect(ids, hasLength(2));
    expect(ids.every((id) => id.startsWith('x')), isTrue); // yalnız B1
  });

  testWidgets('telefonda quiz penceresi tam ekran açılır ve taşmaz', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final words = [
      for (var i = 0; i < 30; i++)
        Word(
          id: 'w$i',
          english: 'word$i',
          turkish: 'kelime$i',
          level: i.isEven ? 'A1' : 'B1',
          category: 'Kategori ${i % 3}',
        ),
    ];
    QuizDef? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await showDialog<QuizDef>(
              context: context,
              builder: (_) => QuizDialog(
                words: words,
                classes: const [
                  ClassRoom(id: 'C1', name: '5-A', teacherId: 't1'),
                  ClassRoom(id: 'C2', name: '6-B', teacherId: 't1'),
                ],
                maxClasses: 5,
              ),
            ),
            child: const Text('aç'),
          ),
        ),
      ),
    );
    await _tap(tester, find.text('aç'));
    expect(find.byType(Scaffold), findsOneWidget); // tam ekran pencere
    expect(tester.takeException(), isNull);

    // Başlık boşken kaydetmez.
    await _tap(tester, find.text('Görünen 30 kelimeyi seç'));
    await _tap(tester, find.text('Kaydet'));
    expect(find.text('Başlık zorunlu.'), findsOneWidget);
    expect(result, isNull);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Başlık *'),
      'Telefon quizi',
    );
    // Listenin sonuna kaydır: başlık alanı ekrandan çıksa da kaydeder.
    await tester.scrollUntilVisible(
      find.text('word29 – kelime29'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('word29 – kelime29'));
    await tester.pump();
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(result?.title, 'Telefon quizi');
    expect(result?.wordIds, hasLength(29));
    expect(result?.wordIds, isNot(contains('w29')));
  });

  testWidgets('sınıf açar ve katılma kodunu gösterir', (tester) async {
    final db = await _seed();
    await _pump(
      tester,
      AdminApp(auth: _auth('t1', 'ogretmen@okul.com'), db: db),
    );
    await _tap(tester, _nav('Sınıflar'));
    expect(find.text('5-A'), findsOneWidget);
    expect(find.text('2 öğrenci'), findsOneWidget);

    await _tap(tester, find.text('Sınıf aç'));
    await tester.enterText(find.widgetWithText(TextField, 'Sınıf adı'), '6-B');
    await _tap(tester, find.text('Aç'));

    final created =
        (await db.collection('classes').where('name', isEqualTo: '6-B').get())
            .docs
            .single;
    expect(created.data()['teacherId'], 't1');
    expect(find.text(created.id), findsOneWidget);
  });

  testWidgets('öğrenciler tablosu ve öğrenci ayrıntısı', (tester) async {
    final db = await _seed();
    await _pump(
      tester,
      AdminApp(auth: _auth('t1', 'ogretmen@okul.com'), db: db),
    );
    await _tap(tester, _nav('Öğrenciler'));
    expect(find.text('Ali'), findsOneWidget);
    expect(find.text('Veli'), findsOneWidget);
    expect(find.text('can@okul.com'), findsNothing); // başka sınıf/sınıfsız

    await _tap(tester, find.text('Ali'));
    expect(find.text('Rastgele quiz • 8 / 10'), findsOneWidget);
    expect(find.textContaining('Yanlış: cat, dog'), findsOneWidget);
  });

  testWidgets('admin rol değiştirir; kendi rolünü değiştiremez', (
    tester,
  ) async {
    final db = await _seed();
    await _pump(
      tester,
      AdminApp(auth: _auth('admin1', 'admin@okul.com'), db: db),
    );
    await _tap(tester, _nav('Kullanıcılar'));
    expect(find.text('Admin (sen)'), findsOneWidget);

    // Aramayla tek satıra indir, o satırın rol menüsünü aç.
    await tester.enterText(
      find.widgetWithText(TextField, 'Ad ya da e-posta ara'),
      'can@',
    );
    await tester.pumpAndSettle();
    await _tap(tester, find.byType(DropdownButton<Role>));
    await _tap(tester, find.text('Öğretmen').last);
    expect((await db.doc('roles/s3').get()).data()?['role'], 'teacher');
  });

  testWidgets('dashboard grafikleri koyu temada da çizilir', (tester) async {
    final db = await _seed();
    tester.view.physicalSize = const Size(1600, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.dark),
        home: Scaffold(
          body: DashboardPage(
            session: AdminSession(
              auth: _auth('admin1', 'admin@okul.com'),
              db: db,
              uid: 'admin1',
              email: 'admin@okul.com',
              role: Role.admin,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Günlük çözülen quiz'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
