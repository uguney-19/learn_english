import 'dart:math';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learn_core/learn_core.dart';

void main() {
  late FakeFirebaseFirestore db;

  setUp(() => db = FakeFirebaseFirestore());

  group('Word.fromMap', () {
    test(
      'alanları okur, seviyeyi büyük harfe çevirir, geçersiz seviyeyi boşaltır',
      () {
        expect(
          Word.fromMap({'english': 'cat', 'turkish': 'kedi', 'level': 'b1'})!
              .level,
          'B1',
        );
        expect(
          Word.fromMap({'english': 'cat', 'turkish': 'kedi', 'level': 'X'})!
              .level,
          '',
        );
      },
    );
    test('zorunlu alan eksikse null', () {
      expect(Word.fromMap({'english': 'cat'}), isNull);
      expect(Word.fromMap({'english': ' ', 'turkish': 'kedi'}), isNull);
    });
  });

  group('QuizDef seviyeleri', () {
    test('birden çok seviye; sıralanır, geçersizler atılır', () {
      final q = QuizDef.fromMap({
        'title': 'T',
        'wordIds': ['a', 'b'],
        'levels': ['C1', 'a1', 'X', 'A2', 'A1'],
      });
      expect(q.levels, ['A1', 'A2', 'C1']);
      expect(q.levelLabel, 'A1, A2, C1');
      expect(q.toMap()['levels'], ['A1', 'A2', 'C1']);
      expect(q.toMap()['level'], 'A1');
    });

    test('eski tek seviyeli quiz okunur', () {
      final q = QuizDef.fromMap({
        'title': 'T',
        'wordIds': ['a', 'b'],
        'level': 'B1',
      });
      expect(q.levels, ['B1']);
    });

    test('seviyesiz quiz', () {
      final q = QuizDef.fromMap({
        'title': 'T',
        'wordIds': ['a', 'b'],
      });
      expect(q.levels, isEmpty);
      expect(q.toMap()['level'], '');
    });
  });

  group('QuizDef sınıf hedefi', () {
    test('sınıf seçilmemişse herkes görür', () {
      const q = QuizDef(title: 'T', wordIds: ['a', 'b']);
      expect(q.visibleTo(null), isTrue);
      expect(q.visibleTo('C1'), isTrue);
    });

    test('sınıf seçilmişse yalnızca o sınıflar görür', () {
      const q = QuizDef(
        title: 'T',
        wordIds: ['a', 'b'],
        classIds: ['C1', 'C2'],
      );
      expect(q.visibleTo('C1'), isTrue);
      expect(q.visibleTo('C2'), isTrue);
      expect(q.visibleTo('C3'), isFalse);
      expect(q.visibleTo(null), isFalse);
    });

    test('kaydedilir, okunur; eski belgelerde alan yoksa boş liste', () async {
      final db = FakeFirebaseFirestore();
      final repo = ContentRepository(db);
      await repo.saveQuiz(
        const QuizDef(title: 'T', wordIds: ['a', 'b'], classIds: ['C1']),
        uid: 't1',
      );
      await db.collection('quizzes').doc('old').set({
        'title': 'Eski',
        'wordIds': ['a', 'b'],
        'published': true,
      });
      final all = await repo.watchQuizzes().first;
      expect(all.firstWhere((q) => q.title == 'T').classIds, ['C1']);
      expect(all.firstWhere((q) => q.id == 'old').classIds, isEmpty);

      final toggled = all
          .firstWhere((q) => q.title == 'T')
          .copyWith(published: true);
      expect(toggled.classIds, ['C1']);
    });
  });

  group('ContentRepository', () {
    test(
      'kelime değişince sürüm artar; aynı sürümde önbellek kullanılır',
      () async {
        final db = FakeFirebaseFirestore();
        final repo = ContentRepository(db);
        expect(await repo.wordsVersion(), 0);

        await repo.addWord(
          const Word(english: 'cat', turkish: 'kedi'),
          uid: 't1',
        );
        await repo.importWords(const [
          Word(english: 'dog', turkish: 'köpek'),
        ], uid: 't1');
        expect(await repo.wordsVersion(), 2);

        // Cihazdaki sürüm eskiyse sunucudan indirir.
        var r = await repo.loadWordsCached(syncedVersion: 1);
        expect((r.fromCache, r.version, r.words.length), (false, 2, 2));
        // İlk açılış (sürüm yok) da sunucudan indirir.
        r = await repo.loadWordsCached();
        expect(r.fromCache, isFalse);
        // Sürüm aynıysa önbellekten.
        r = await repo.loadWordsCached(syncedVersion: 2);
        expect((r.fromCache, r.words.length), (true, 2));

        final id = r.words.firstWhere((w) => w.english == 'cat').id;
        await repo.updateWord(Word(id: id, english: 'cat', turkish: 'pisi'));
        await repo.deleteWord(r.words.firstWhere((w) => w.english == 'dog').id);
        expect(await repo.wordsVersion(), 4);
        r = await repo.loadWordsCached(syncedVersion: 2);
        expect(r.fromCache, isFalse);
        expect(r.words.single.turkish, 'pisi');
      },
    );

    test('kelime ekler, günceller, siler', () async {
      final repo = ContentRepository(db);
      await repo.addWord(
        const Word(english: 'cat', turkish: 'kedi', level: 'A1'),
        uid: 't1',
      );
      var words = await repo.loadWords();
      expect(words.single.createdBy, 't1');

      await repo.updateWord(words.single.copyWith(turkish: 'pisi'));
      words = await repo.loadWords();
      expect(words.single.turkish, 'pisi');

      await repo.deleteWord(words.single.id);
      expect(await repo.loadWords(), isEmpty);
    });

    test('toplu içe aktarmada var olan kelimeler atlanır', () async {
      final repo = ContentRepository(db);
      await repo.addWord(
        const Word(english: 'Cat', turkish: 'kedi'),
        uid: 't1',
      );
      final res = await repo.importWords(const [
        Word(english: 'cat', turkish: 'kedi'),
        Word(english: 'dog', turkish: 'köpek'),
        Word(english: 'bird', turkish: 'kuş'),
      ], uid: 't1');
      expect(res.added, 2);
      expect(res.skipped, 1);
      expect((await repo.loadWords()).map((w) => w.english), [
        'Cat',
        'bird',
        'dog',
      ]);
    });

    test('yayınlanmamış quizler öğrenci listesinde görünmez', () async {
      final repo = ContentRepository(db);
      await repo.saveQuiz(
        const QuizDef(title: 'B', wordIds: ['1'], published: true),
        uid: 't',
      );
      await repo.saveQuiz(
        const QuizDef(title: 'Taslak', wordIds: ['1']),
        uid: 't',
      );
      await repo.saveQuiz(
        const QuizDef(title: 'a', wordIds: ['1'], published: true),
        uid: 't',
      );

      expect((await repo.loadPublishedQuizzes()).map((q) => q.title), [
        'a',
        'B',
      ]);
      expect((await repo.watchQuizzes().first).length, 3);

      final draft = (await repo.watchQuizzes().first).firstWhere(
        (q) => q.title == 'Taslak',
      );
      await repo.saveQuiz(
        QuizDef(
          id: draft.id,
          title: 'Taslak',
          wordIds: draft.wordIds,
          published: true,
        ),
        uid: 't',
      );
      expect((await repo.loadPublishedQuizzes()).length, 3);
    });
  });

  group('AccountRepository', () {
    test('profil yalnızca bir kez oluşturulur', () async {
      final repo = AccountRepository(db);
      await repo.ensureProfile(uid: 'u1', email: 'a@b.com');
      await repo.setDisplayName('u1', ' Ali ');
      await repo.ensureProfile(uid: 'u1', email: 'a@b.com');
      final p = await repo.watchProfile('u1').first;
      expect(p!.displayName, 'Ali');
      expect(p.label, 'Ali');
    });

    test('rol belgesi yoksa öğrenci', () async {
      final repo = AccountRepository(db);
      expect(await repo.loadRole('u1'), Role.student);
      await db.collection('roles').doc('u1').set({'role': 'teacher'});
      expect(await repo.loadRole('u1'), Role.teacher);
    });

    test('sınıfa kodla katılır; kod yanlışsa Türkçe hata', () async {
      final repo = AccountRepository(db);
      await repo.ensureProfile(uid: 'u1', email: 'a@b.com');
      await db.collection('classes').doc('ABC234').set({
        'name': '5-A',
        'teacherId': 't1',
      });

      expect(
        () => repo.joinClass(uid: 'u1', code: 'YOKYOK'),
        throwsA(
          isA<AppFailure>().having(
            (e) => e.message,
            'message',
            contains('bulunamadı'),
          ),
        ),
      );
      final room = await repo.joinClass(uid: 'u1', code: ' abc234 ');
      expect(room.name, '5-A');
      expect((await repo.watchProfile('u1').first)!.classId, 'ABC234');

      await repo.leaveClass('u1');
      expect((await repo.watchProfile('u1').first)!.classId, isNull);
    });
  });

  group('ProgressRepository + AdminRepository', () {
    test('sonuç sınıf ve yanlış kelimelerle kaydedilir; öğretmen sınıfına göre süzer', () async {
      final progress = ProgressRepository(db);
      await progress.saveQuizResult(
        uid: 'u1',
        score: 3,
        total: 4,
        wrongWords: ['cat'],
        quizId: 'q1',
        quizTitle: 'Ünite 1',
        classId: 'C1',
      );
      await progress.saveQuizResult(
        uid: 'u2',
        score: 1,
        total: 4,
        classId: 'C2',
      );
      await progress.saveQuizResult(uid: 'u3', score: 4, total: 4);

      final own = await progress.watchResults('u1').first;
      expect(own.single.wrongWords, ['cat']);
      expect(own.single.quizTitle, 'Ünite 1');
      expect(own.single.uid, 'u1');

      final admin = AdminRepository(db);
      expect((await admin.watchRecentResults().first).length, 3);
      final c1 = await admin.watchRecentResults(classId: 'C1').first;
      expect(c1.single.uid, 'u1');
    });

    test(
      'sınıf açar (benzersiz kod), öğretmene göre listeler, öğrenci taşır',
      () async {
        final admin = AdminRepository(db, random: Random(42));
        final code = await admin.createClass(name: ' 5-A ', teacherId: 't1');
        await admin.createClass(name: '6-B', teacherId: 't2');
        expect(code, matches(RegExp(r'^[A-HJ-NP-Z2-9]{6}$')));

        final mine = await admin.watchClasses(teacherId: 't1').first;
        expect(mine.single.name, '5-A');
        expect((await admin.watchClasses().first).length, 2);

        await AccountRepository(db).ensureProfile(uid: 's1', email: 's@x.com');
        await admin.moveStudent('s1', code);
        expect((await admin.watchClassStudents(code).first).single.uid, 's1');
      },
    );

    test('rol atanır ve öğrenciye geri alınır', () async {
      final admin = AdminRepository(db);
      await admin.setRole('u1', Role.teacher);
      expect(await admin.watchRoles().first, {'u1': Role.teacher});
      await admin.setRole('u1', Role.student);
      expect(await admin.watchRoles().first, isEmpty);
    });
  });
}
