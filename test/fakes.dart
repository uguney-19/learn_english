import 'package:learn_core/learn_core.dart';
import 'package:learn_core/testing.dart';
import 'package:learn_english/services/app_services.dart';

const testWords = [
  Word(
    english: 'apple',
    turkish: 'elma',
    example: 'I eat an apple.',
    level: 'A1',
    category: 'Yiyecek',
  ),
  Word(
    english: 'book',
    turkish: 'kitap',
    example: 'I read a book.',
    level: 'A1',
    category: 'Okul',
  ),
  Word(
    english: 'house',
    turkish: 'ev',
    example: 'This is my house.',
    level: 'A2',
    category: 'Ev',
  ),
  Word(
    english: 'water',
    turkish: 'su',
    example: 'I drink water.',
    level: 'A2',
    category: 'Yiyecek',
  ),
];

/// Öğrenci Ali'nin hesabı.
const aliEmail = 'ali@okul.com';
const aliUid = 'u1';

const aliClass = 'ABC234';

/// Test kelimelerini (kimlikleri 1..4), "5-A" sınıfını (ABC234) ve Ali'nin
/// hesabını içeren arka uç. [inClass] yanlışsa Ali henüz sınıfa katılmamıştır.
MemoryBackend seededBackend({
  List<Word> words = testWords,
  bool signedIn = false,
  bool inClass = true,
}) {
  final b = MemoryBackend();
  if (words.isNotEmpty) b.addWords(words);
  b.addUser(
    'ogretmen@okul.com',
    uid: 't1',
    role: Role.teacher,
    displayName: 'Ayşe Hoca',
  );
  b.addClass(aliClass, '5-A', teacherId: 't1');
  b.addUser(aliEmail, uid: aliUid, classId: inClass ? aliClass : null);
  if (signedIn) b.auth.signInAs(aliEmail);
  return b;
}

AppServices onlineServices(MemoryBackend b) => AppServices(b);
