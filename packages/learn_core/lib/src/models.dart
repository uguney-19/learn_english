import 'package:cloud_firestore/cloud_firestore.dart';

/// Avrupa Ortak Dil Çerçevesi seviyeleri.
const kLevels = ['A1', 'A2', 'B1', 'B2', 'C1', 'C2'];

/// Firestore koleksiyon adları.
abstract final class Paths {
  static const roles = 'roles';
  static const users = 'users';
  static const classes = 'classes';
  static const words = 'words';
  static const quizzes = 'quizzes';
  static const quizResults = 'quizResults';
  static const meta = 'meta';
}

DateTime? readDate(Object? value) => switch (value) {
  Timestamp t => t.toDate(),
  DateTime d => d,
  _ => null,
};

String _str(Object? v) => v is String ? v.trim() : '';
String? _optStr(Object? v) {
  final s = _str(v);
  return s.isEmpty ? null : s;
}

List<String> _strList(Object? v) =>
    v is List ? v.whereType<String>().toList() : const [];

int _int(Object? v) => v is num ? v.toInt() : 0;

/// Kullanıcı rolü. `roles/{uid}` belgesi yoksa kullanıcı öğrencidir.
enum Role {
  student('Öğrenci'),
  teacher('Öğretmen'),
  admin('Admin');

  const Role(this.label);
  final String label;

  static Role parse(Object? value) =>
      Role.values.firstWhere((r) => r.name == value, orElse: () => student);

  bool get isStaff => this != student;
}

/// Öğrenilecek tek bir kelime.
class Word {
  const Word({
    this.id = '',
    required this.english,
    required this.turkish,
    this.example = '',
    this.category = '',
    this.level = '',
    this.createdBy,
  });

  /// Firestore belgesinden kelime oluşturur; zorunlu alan eksikse null döner.
  static Word? fromMap(Map<String, dynamic> data, {String id = ''}) {
    final english = data['english'];
    final turkish = data['turkish'];
    if (english is! String || turkish is! String) return null;
    if (english.trim().isEmpty || turkish.trim().isEmpty) return null;
    final level = _str(data['level']).toUpperCase();
    return Word(
      id: id,
      english: english.trim(),
      turkish: turkish.trim(),
      example: _str(data['example']),
      category: _str(data['category']),
      level: kLevels.contains(level) ? level : '',
      createdBy: _optStr(data['createdBy']),
    );
  }

  final String id;
  final String english;
  final String turkish;

  /// Kelimenin İngilizce bir cümle içinde kullanımı.
  final String example;

  /// Ör. "Hayvanlar", "Okul". Boş olabilir.
  final String category;

  /// [kLevels] içinden biri ya da boş.
  final String level;

  /// Kelimeyi ekleyen öğretmen/admin.
  final String? createdBy;

  Map<String, dynamic> toMap() => {
    'english': english,
    'turkish': turkish,
    'example': example,
    'category': category,
    'level': level,
  };

  Word copyWith({
    String? id,
    String? english,
    String? turkish,
    String? example,
    String? category,
    String? level,
    String? createdBy,
  }) => Word(
    id: id ?? this.id,
    english: english ?? this.english,
    turkish: turkish ?? this.turkish,
    example: example ?? this.example,
    category: category ?? this.category,
    level: level ?? this.level,
    createdBy: createdBy ?? this.createdBy,
  );
}

/// Öğretmenin hazırladığı, adlandırılmış kelime seti.
class QuizDef {
  const QuizDef({
    this.id = '',
    required this.title,
    this.description = '',
    required this.wordIds,
    this.levels = const [],
    this.published = false,
    this.classIds = const [],
    this.createdBy,
    this.createdAt,
  });

  factory QuizDef.fromMap(Map<String, dynamic> data, {String id = ''}) =>
      QuizDef(
        id: id,
        title: _str(data['title']),
        description: _str(data['description']),
        wordIds: _strList(data['wordIds']),
        levels: _readLevels(data),
        published: data['published'] == true,
        classIds: _strList(data['classIds']),
        createdBy: _optStr(data['createdBy']),
        createdAt: readDate(data['createdAt']),
      );

  final String id;
  final String title;
  final String description;
  final List<String> wordIds;

  /// Quizin seviyeleri (ör. A1, A2, C1), [kLevels] sırasıyla. Boş olabilir.
  final List<String> levels;
  final bool published;

  /// Seviyeleri [kLevels] sırasına dizer, geçersiz ve yinelenenleri atar.
  static List<String> sortLevels(Iterable<String> levels) {
    final set = levels.map((l) => l.trim().toUpperCase()).toSet();
    return [
      for (final l in kLevels)
        if (set.contains(l)) l,
    ];
  }

  /// Eski belgelerde tek `level` alanı vardı; yenilerde `levels` listesi.
  static List<String> _readLevels(Map<String, dynamic> data) {
    final list = sortLevels(_strList(data['levels']));
    if (list.isNotEmpty) return list;
    return sortLevels([_str(data['level'])]);
  }

  /// Ekranda gösterim: "A1, A2, C1" (seviye yoksa boş).
  String get levelLabel => levels.join(', ');

  /// Quizi görecek sınıflar. Boşsa tüm öğrenciler görür.
  final List<String> classIds;
  final String? createdBy;
  final DateTime? createdAt;

  /// [classId] sınıfındaki (ya da sınıfsız, `null`) öğrenci bu quizi görür mü?
  bool visibleTo(String? classId) =>
      classIds.isEmpty || (classId != null && classIds.contains(classId));

  QuizDef copyWith({List<String>? wordIds, bool? published}) => QuizDef(
    id: id,
    title: title,
    description: description,
    wordIds: wordIds ?? this.wordIds,
    levels: levels,
    published: published ?? this.published,
    classIds: classIds,
    createdBy: createdBy,
    createdAt: createdAt,
  );

  Map<String, dynamic> toMap() => {
    'title': title,
    'description': description,
    'wordIds': wordIds,
    'levels': levels,
    // Eski sürümler için tek seviye alanı da yazılır (ilk seviye).
    'level': levels.isEmpty ? '' : levels.first,
    'published': published,
    'classIds': classIds,
  };
}

/// Bitirilmiş bir quiz'in sonucu.
class QuizResult {
  const QuizResult({
    this.id = '',
    this.uid = '',
    required this.score,
    required this.total,
    this.createdAt,
    this.wrongWords = const [],
    this.quizId,
    this.quizTitle,
    this.classId,
  });

  /// [uid] belgenin yolundan (`users/{uid}/quizResults/{id}`) okunur.
  factory QuizResult.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const {};
    return QuizResult(
      id: doc.id,
      uid: doc.reference.parent.parent?.id ?? '',
      score: _int(data['score']),
      total: _int(data['total']),
      createdAt: readDate(data['createdAt']),
      wrongWords: _strList(data['wrongWords']),
      quizId: _optStr(data['quizId']),
      quizTitle: _optStr(data['quizTitle']),
      classId: _optStr(data['classId']),
    );
  }

  final String id;
  final String uid;
  final int score;
  final int total;

  /// Sunucu zamanı henüz yazılmadıysa null olabilir.
  final DateTime? createdAt;

  /// Yanlış cevaplanan kelimelerin İngilizcesi.
  final List<String> wrongWords;

  /// Hazır quiz çözüldüyse kimliği ve başlığı; rastgele quiz'de null.
  final String? quizId;
  final String? quizTitle;

  /// Öğrencinin o anki sınıfı (öğretmenin sonuçları görebilmesi için).
  final String? classId;

  double get ratio => total == 0 ? 0 : score / total;
}

/// Öğrencinin profil belgesi (`users/{uid}`).
class UserProfile {
  const UserProfile({
    required this.uid,
    required this.email,
    this.displayName = '',
    this.classId,
    this.createdAt,
  });

  factory UserProfile.fromMap(
    Map<String, dynamic> data, {
    required String uid,
  }) => UserProfile(
    uid: uid,
    email: _str(data['email']),
    displayName: _str(data['displayName']),
    classId: _optStr(data['classId']),
    createdAt: readDate(data['createdAt']),
  );

  final String uid;
  final String email;
  final String displayName;
  final String? classId;
  final DateTime? createdAt;

  /// Ad yoksa e-posta.
  String get label => displayName.isNotEmpty ? displayName : email;
}

/// Bir öğretmenin sınıfı. Belge kimliği öğrencilerin girdiği katılma kodudur.
class ClassRoom {
  const ClassRoom({
    required this.id,
    required this.name,
    required this.teacherId,
    this.createdAt,
  });

  factory ClassRoom.fromMap(Map<String, dynamic> data, {required String id}) =>
      ClassRoom(
        id: id,
        name: _str(data['name']),
        teacherId: _str(data['teacherId']),
        createdAt: readDate(data['createdAt']),
      );

  final String id;
  final String name;
  final String teacherId;
  final DateTime? createdAt;
}
