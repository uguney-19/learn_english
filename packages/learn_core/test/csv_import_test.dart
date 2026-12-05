import 'package:flutter_test/flutter_test.dart';
import 'package:learn_core/learn_core.dart';

void main() {
  test('İngilizce başlıklı, virgüllü CSV', () {
    final r = parseWordsCsv(
      'english,turkish,example,category,level\n'
      'cat,kedi,The cat sleeps.,Hayvanlar,a1\n'
      'dog,köpek,,Hayvanlar,A1\n',
    );
    expect(r.errors, isEmpty);
    expect(r.words, hasLength(2));
    expect(r.words.first.english, 'cat');
    expect(r.words.first.level, 'A1');
    expect(r.words.first.category, 'Hayvanlar');
    expect(r.words.last.example, '');
  });

  test(
    'Türkçe başlıklı, noktalı virgüllü (Excel TR) CSV ve farklı sütun sırası',
    () {
      final r = parseWordsCsv(
        'Türkçe;İngilizce;Seviye\r\n'
        'elma;apple;A1\r\n',
      );
      expect(r.errors, isEmpty);
      expect(r.words.single.english, 'apple');
      expect(r.words.single.turkish, 'elma');
    },
  );

  test('başlıksız CSV varsayılan sütun sırasını kullanır', () {
    final r = parseWordsCsv('sun,güneş,The sun is hot.\nmoon,ay\n');
    expect(r.words.map((w) => w.english), ['sun', 'moon']);
    expect(r.words.first.example, 'The sun is hot.');
  });

  test('tırnak içindeki virgül, kaçışlı tırnak ve çok satırlı hücre', () {
    final r = parseWordsCsv(
      'english,turkish,example\n'
      'say,"söylemek, demek","He said ""hi"".\nThen left."\n'
      'go,gitmek,\n',
    );
    expect(r.errors, isEmpty);
    expect(r.words.first.turkish, 'söylemek, demek');
    expect(r.words.first.example, 'He said "hi".\nThen left.');
    expect(r.words.last.english, 'go');
  });

  test('hatalı satırlar satır numarasıyla raporlanır, geçerliler alınır', () {
    final r = parseWordsCsv(
      'english,turkish,level\n'
      'cat,kedi,A1\n'
      ',boş,A1\n'
      'dog,köpek,Z9\n'
      'CAT,kedi,A2\n'
      '\n'
      'bird,kuş,\n',
    );
    expect(r.words.map((w) => w.english), ['cat', 'bird']);
    expect(r.errors.map((e) => e.line), [3, 4, 5]);
    expect(r.errors[1].message, contains('Z9'));
    expect(r.errors[2].message, contains('birden fazla'));
  });

  test('UTF-8 BOM ve boş metin', () {
    expect(
      parseWordsCsv('\uFEFFenglish,turkish\nhi,selam').words.single.english,
      'hi',
    );
    expect(parseWordsCsv('').words, isEmpty);
  });
}
