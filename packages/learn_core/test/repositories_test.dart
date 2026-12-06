import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:learn_core/learn_core.dart';
import 'package:learn_core/testing.dart';
import 'package:supabase/supabase.dart';

void main() {
  group('satırdan model', () {
    test('Word: seviye büyük harf, geçersiz seviye boş, kimlik metin', () {
      final w = Word.fromRow({
        'id': 7,
        'english': ' cat ',
        'turkish': 'kedi',
        'level': 'b1',
        'created_by': 'u1',
      })!;
      expect((w.id, w.english, w.level, w.createdBy), ('7', 'cat', 'B1', 'u1'));
      expect(
        Word.fromRow({'english': 'cat', 'turkish': 'kedi', 'level': null})!
            .level,
        '',
      );
      expect(Word.fromRow({'english': 'cat'}), isNull);
      expect(Word.fromRow({'english': ' ', 'turkish': 'kedi'}), isNull);
    });

    test('Word önbellek biçimi geri okunur', () {
      const w = Word(id: '3', english: 'cat', turkish: 'kedi', level: 'A1');
      final back = Word.fromRow(jsonDecode(jsonEncode(w.toJson())))!;
      expect((back.id, back.english, back.level), ('3', 'cat', 'A1'));
    });

    test('QuizDef: kelimeler sırayla, seviyeler sıralı, sınıflar', () {
      final q = QuizDef.fromRow({
        'id': 5,
        'title': 'T',
        'levels': ['C1', 'A1', 'A2'],
        'published': true,
        'created_at': '2026-03-01T10:00:00+00:00',
        'quiz_words': [
          {'word_id': 9, 'position': 1},
          {'word_id': 4, 'position': 0},
        ],
        'quiz_classes': [
          {'class_code': 'ABC234'},
        ],
      });
      expect(q.id, '5');
      expect(q.wordIds, ['4', '9']);
      expect(q.levelLabel, 'A1, A2, C1');
      expect(q.classIds, ['ABC234']);
      expect(q.createdAt!.toUtc(), DateTime.utc(2026, 3, 1, 10));
    });

    test('QuizResult, UserProfile ve ClassRoom', () {
      final r = QuizResult.fromRow({
        'id': 1,
        'user_id': 'u1',
        'score': 3,
        'total': 4,
        'wrong_words': ['cat'],
        'quiz_id': 12,
        'class_code': 'ABC234',
      });
      expect(
        (r.uid, r.quizId, r.classId, r.ratio),
        ('u1', '12', 'ABC234', .75),
      );
      final p = UserProfile.fromRow({
        'id': 'u1',
        'email': 'a@b.com',
        'display_name': '',
        'class_id': null,
      });
      expect((p.label, p.classId), ('a@b.com', null));
      final c = ClassRoom.fromRow({
        'code': 'ABC234',
        'name': '5-A',
        'teacher_id': 't1',
      });
      expect((c.id, c.teacherId), ('ABC234', 't1'));
    });

    test('quiz sınıf hedefi: seçilmemişse herkes, seçilmişse o sınıflar', () {
      const all = QuizDef(title: 'T', wordIds: ['a', 'b']);
      expect(all.visibleTo(null), isTrue);
      const some = QuizDef(title: 'T', wordIds: ['a', 'b'], classIds: ['C1']);
      expect(some.visibleTo('C1'), isTrue);
      expect(some.visibleTo('C2'), isFalse);
      expect(some.visibleTo(null), isFalse);
    });
  });

  group('mesajlar', () {
    test('şifre kuralı', () {
      expect(passwordProblem('Kisa1'), contains('8 karakter'));
      expect(passwordProblem('sifre1234'), contains('büyük harf'));
      expect(passwordProblem('SIFRE1234'), contains('küçük harf'));
      expect(passwordProblem('SifreSifre'), contains('rakam'));
      expect(passwordProblem('Sifre1234'), isNull);
    });

    test('Supabase hata kodları Türkçe', () {
      expect(
        authErrorMessage('invalid_credentials'),
        'E-posta veya şifre hatalı.',
      );
      expect(authErrorMessage('user_already_exists'), contains('zaten'));
      expect(authErrorMessage('email_not_confirmed'), contains('onaylanmadı'));
      expect(
        dbErrorMessage(
          const PostgrestException(
            message: 'new row violates row-level security policy',
            code: '42501',
          ),
        ),
        'Bu işlem için yetkin yok.',
      );
      expect(
        dbErrorMessage(
          const PostgrestException(
            message: 'Bir quiz en fazla 5 sınıfa atanabilir.',
            code: '23514',
          ),
        ),
        'Bir quiz en fazla 5 sınıfa atanabilir.',
      );
      expect(dbErrorMessage(Exception('socket')), contains('İnternet'));
    });
  });

  group('kelime önbelleği', () {
    test('sürüm aynıysa cihazdan, değişince sunucudan okunur', () async {
      final b = MemoryBackend();
      final teacher = b.addUser('t@x.com', role: Role.teacher);
      b.auth.signInAs('t@x.com');
      b.addWords(const [Word(english: 'cat', turkish: 'kedi')]);
      String? stored;
      Future<({List<Word> words, bool fromCache})> load() => loadWordsCached(
        b.content,
        read: () async => stored,
        write: (s) async => stored = s,
      );

      var r = await load();
      expect((r.fromCache, r.words.single.english), (false, 'cat'));
      r = await load();
      expect((r.fromCache, r.words.single.english), (true, 'cat'));

      await b.content.addWord(
        const Word(english: 'dog', turkish: 'köpek'),
        uid: teacher,
      );
      r = await load();
      expect((r.fromCache, r.words.length), (false, 2));

      stored = 'bozuk';
      r = await load();
      expect((r.fromCache, r.words.length), (false, 2));
    });
  });

  group('MemoryBackend', () {
    late MemoryBackend b;
    late String teacher;

    setUp(() {
      b = MemoryBackend();
      teacher = b.addUser('t@x.com', role: Role.teacher);
      b.auth.signInAs('t@x.com');
    });

    test('içe aktarmada var olan kelimeler atlanır', () async {
      await b.content.addWord(
        const Word(english: 'Cat', turkish: 'kedi'),
        uid: teacher,
      );
      final res = await b.content.importWords(const [
        Word(english: 'cat', turkish: 'kedi'),
        Word(english: 'dog', turkish: 'köpek'),
        Word(english: 'bird', turkish: 'kuş'),
      ], uid: teacher);
      expect((res.added, res.skipped), (2, 1));
      expect((await b.content.loadWords()).map((w) => w.english), [
        'Cat',
        'bird',
        'dog',
      ]);
    });

    test('öğrenci yalnız yayındaki ve kendisine açık quizleri görür', () async {
      final ids = b.addWords(const [
        Word(english: 'a', turkish: 'a'),
        Word(english: 'b', turkish: 'b'),
      ]);
      b.addClass('ABC234', '5-A', teacherId: teacher);
      for (final (title, published, classes) in [
        ('Herkes', true, <String>[]),
        ('Taslak', false, <String>[]),
        ('5-A', true, ['ABC234']),
      ]) {
        await b.content.saveQuiz(
          QuizDef(
            title: title,
            wordIds: ids,
            published: published,
            classIds: classes,
          ),
          uid: teacher,
        );
      }
      b.addUser('s@x.com');
      b.auth.signInAs('s@x.com');
      expect((await b.content.loadPublishedQuizzes()).map((q) => q.title), [
        'Herkes',
      ]);
      await b.account.joinClass(uid: 'uid-s@x.com', code: ' abc234 ');
      expect((await b.content.loadPublishedQuizzes()).map((q) => q.title), [
        '5-A',
        'Herkes',
      ]);
      expect(
        () => b.account.joinClass(uid: 'uid-s@x.com', code: 'YOKYOK'),
        throwsA(isA<AppFailure>()),
      );
    });

    test(
      'sonuca sınıf sunucuda yazılır; sınıf silinince öğrenci sınıfsız',
      () async {
        final code = await b.admin.createClass(name: '5-A', teacherId: teacher);
        expect(code, matches(RegExp(r'^[A-HJ-NP-Z2-9]{6}$')));
        final s = b.addUser('s@x.com', classId: code);
        await b.progress.saveQuizResult(uid: s, score: 3, total: 4);
        expect(
          (await b.admin.watchRecentResults(classId: code).first).single.uid,
          s,
        );
        await b.admin.deleteClass(code);
        expect((await b.account.watchProfile(s).first)!.classId, isNull);
      },
    );

    test('kayıt: e-posta onayı istenirse oturum açılmaz', () async {
      final b2 = MemoryBackend(requireEmailConfirmation: true);
      expect(
        await b2.auth.register(email: 'y@x.com', password: 'Sifre1234'),
        isTrue,
      );
      expect(b2.auth.currentUser, isNull);
      await expectLater(
        b2.auth.signIn(email: 'y@x.com', password: 'Sifre1234'),
        throwsA(isA<AuthFailure>()),
      );
      b2.confirmEmail('y@x.com');
      await b2.auth.signIn(email: 'y@x.com', password: 'Sifre1234');
      expect(b2.auth.currentUser!.email, 'y@x.com');
      expect(b2.profiles[b2.auth.currentUser!.uid], isNotNull);
    });
  });

  group('SupabaseBackend (sahte HTTP)', () {
    late List<http.Request> requests;
    late SupabaseBackend backend;

    SupabaseBackend make(http.Response Function(http.Request) handler) {
      requests = [];
      final client = SupabaseClient(
        'https://test.supabase.co',
        'anon',
        httpClient: MockClient((req) async {
          requests.add(req);
          final res = handler(req);
          return http.Response.bytes(
            res.bodyBytes,
            res.statusCode,
            headers: res.headers,
            request: req,
          );
        }),
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      );
      return SupabaseBackend(client);
    }

    http.Response json(Object body, {int status = 200}) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

    test('kelimeler 1000\'erli sayfalarla okunur', () async {
      backend = make((req) {
        final from = int.parse(req.url.queryParameters['offset']!);
        expect(req.url.queryParameters['limit'], '1000');
        final n = from == 0 ? 1000 : 3;
        return json([
          for (var i = 0; i < n; i++)
            {'id': from + i, 'english': 'w${from + i}', 'turkish': 't'},
        ]);
      });
      final words = await backend.content.loadWords();
      expect(words.length, 1003);
      expect(requests.length, 2);
      expect(
        requests.first.url.queryParameters['order'],
        'english.asc.nullslast,id.asc.nullslast',
      );
    });

    test('quiz save_quiz ile tek seferde kaydedilir', () async {
      backend = make((_) => json(42));
      final id = await backend.content.saveQuiz(
        const QuizDef(
          id: '7',
          title: ' Ünite ',
          wordIds: ['3', '1'],
          levels: ['A1'],
          classIds: ['ABC234'],
        ),
        uid: 'u1',
      );
      expect(id, '42');
      final req = requests.single;
      expect(req.url.path, '/rest/v1/rpc/save_quiz');
      expect(jsonDecode(req.body), {
        'p_id': 7,
        'p_title': 'Ünite',
        'p_description': '',
        'p_levels': ['A1'],
        'p_published': false,
        'p_word_ids': [3, 1],
        'p_class_codes': ['ABC234'],
      });
    });

    test('yetki hatası Türkçe AppFailure olur', () async {
      backend = make(
        (_) => json({
          'code': '42501',
          'message': 'new row violates row-level security policy',
        }, status: 403),
      );
      await expectLater(
        backend.content.deleteWord('1'),
        throwsA(
          isA<AppFailure>().having(
            (e) => e.message,
            'message',
            'Bu işlem için yetkin yok.',
          ),
        ),
      );
    });

    test('rol: önce güncellenir, satır yoksa eklenir', () async {
      backend = make(
        (req) => req.method == 'PATCH' ? json([]) : http.Response('', 201),
      );
      await backend.admin.setRole('u1', Role.teacher);
      expect(requests.map((r) => r.method), ['PATCH', 'POST']);
      expect(jsonDecode(requests.last.body), {
        'user_id': 'u1',
        'role': 'teacher',
      });
    });

    test('sonuç kaydında sınıf ve zaman gönderilmez', () async {
      backend = make((_) => http.Response('', 201));
      await backend.progress.saveQuizResult(
        uid: 'u1',
        score: 1,
        total: 2,
        wrongWords: ['a', 'b', 'c'],
        quizId: '5',
        quizTitle: 'T',
      );
      expect(jsonDecode(requests.single.body), {
        'user_id': 'u1',
        'score': 1,
        'total': 2,
        'wrong_words': ['a', 'b'],
        'quiz_id': 5,
        'quiz_title': 'T',
      });
    });
  });
}
