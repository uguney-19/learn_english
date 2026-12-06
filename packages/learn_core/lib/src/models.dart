/// Avrupa Ortak Dil Çerçevesi seviyeleri.
const kLevels = ['A1', 'A2', 'B1', 'B2', 'C1', 'C2'];

/// Supabase'ten gelen zaman (ISO metni) ya da DateTime.
DateTime? readDate(Object? value) => switch (value) {
  DateTime d => d,
  String s => DateTime.tryParse(s)?.toLocal(),
  _ => null,
};

/// Veritabanı kimliği (bigint) ya da metin -> uygulamadaki metin kimlik.
String _id(Object? v) => v == null ? '' : '$v';

String _str(Object? v) => v is String ? v.trim() : '';
String? _optStr(Object? v) {
  final s = _str(v);
  return s.isEmpty ? null : s;
}

List<String> _strList(Object? v) =>
    v is List ? v.whereType<String>().toList() : const [];

int _int(Object? v) => v is num ? v.toInt() : 0;

/// Kullanıcı rolü. `user_roles` tablosunda satırı yoksa kullanıcı öğrencidir.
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

  /// `words` satırından (ya da [toJson] çıktısından) kelime oluşturur;
  /// zorunlu alan eksikse null döner.
  static Word? fromRow(Map<String, dynamic> row) {
    final english = row['english'];
    final turkish = row['turkish'];
    if (english is! String || turkish is! String) return null;
    if (english.trim().isEmpty || turkish.trim().isEmpty) return null;
    final level = _str(row['level']).toUpperCase();
    return Word(
      id: _id(row['id']),
      english: english.trim(),
      turkish: turkish.trim(),
      example: _str(row['example']),
      category: _str(row['category']),
      level: kLevels.contains(level) ? level : '',
      createdBy: _optStr(row['created_by']),
    );
  }

  /// Cihazdaki önbellek için ([fromRow] ile geri okunur).
  Map<String, dynamic> toJson() => {
    'id': id,
    'english': english,
    'turkish': turkish,
    'example': example,
    'category': category,
    'level': level,
    'created_by': createdBy,
  };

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

  /// `quizzes` satırı; `quiz_words(word_id, position)` ve
  /// `quiz_classes(class_code)` gömülü gelir.
  factory QuizDef.fromRow(Map<String, dynamic> row) {
    final words = [
      for (final w in (row['quiz_words'] as List? ?? const []))
        if (w is Map) w,
    ]..sort((a, b) => _int(a['position']).compareTo(_int(b['position'])));
    return QuizDef(
      id: _id(row['id']),
      title: _str(row['title']),
      description: _str(row['description']),
      wordIds: [for (final w in words) _id(w['word_id'])],
      levels: sortLevels(_strList(row['levels'])),
      published: row['published'] == true,
      classIds: [
        for (final c in (row['quiz_classes'] as List? ?? const []))
          if (c is Map && c['class_code'] is String) c['class_code'] as String,
      ],
      createdBy: _optStr(row['created_by']),
      createdAt: readDate(row['created_at']),
    );
  }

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

  /// Ekranda gösterim: "A1, A2, C1" (seviye yoksa boş).
  String get levelLabel => levels.join(', ');

  /// Quizi görecek sınıflar. Boşsa tüm öğrenciler görür.
  final List<String> classIds;
  final String? createdBy;
  final DateTime? createdAt;

  /// [classId] sınıfındaki (ya da sınıfsız, `null`) öğrenci bu quizi görür mü?
  bool visibleTo(String? classId) =>
      classIds.isEmpty || (classId != null && classIds.contains(classId));

  QuizDef copyWith({
    String? id,
    List<String>? wordIds,
    bool? published,
    String? createdBy,
  }) => QuizDef(
    id: id ?? this.id,
    title: title,
    description: description,
    wordIds: wordIds ?? this.wordIds,
    levels: levels,
    published: published ?? this.published,
    classIds: classIds,
    createdBy: createdBy ?? this.createdBy,
    createdAt: createdAt,
  );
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

  /// `quiz_results` satırı.
  factory QuizResult.fromRow(Map<String, dynamic> row) => QuizResult(
    id: _id(row['id']),
    uid: _str(row['user_id']),
    score: _int(row['score']),
    total: _int(row['total']),
    createdAt: readDate(row['created_at']),
    wrongWords: _strList(row['wrong_words']),
    quizId: row['quiz_id'] == null ? null : _id(row['quiz_id']),
    quizTitle: _optStr(row['quiz_title']),
    classId: _optStr(row['class_code']),
  );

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

/// Kullanıcının profili (`profiles` tablosu).
class UserProfile {
  const UserProfile({
    required this.uid,
    required this.email,
    this.displayName = '',
    this.classId,
    this.createdAt,
  });

  factory UserProfile.fromRow(Map<String, dynamic> row) => UserProfile(
    uid: _str(row['id']),
    email: _str(row['email']),
    displayName: _str(row['display_name']),
    classId: _optStr(row['class_id']),
    createdAt: readDate(row['created_at']),
  );

  final String uid;
  final String email;
  final String displayName;
  final String? classId;
  final DateTime? createdAt;

  /// Ad yoksa e-posta.
  String get label => displayName.isNotEmpty ? displayName : email;
}

/// Bir öğretmenin sınıfı. Kimliği öğrencilerin girdiği katılma kodudur.
class ClassRoom {
  const ClassRoom({
    required this.id,
    required this.name,
    required this.teacherId,
    this.teacherName,
    this.createdAt,
  });

  /// `classes` satırı; öğretmenin profili `teacher` adıyla gömülü gelebilir
  /// (yalnızca okuyanın görebildiği profiller için).
  factory ClassRoom.fromRow(Map<String, dynamic> row) {
    final teacher = row['teacher'];
    String? teacherName;
    if (teacher is Map) {
      teacherName =
          _optStr(teacher['display_name']) ?? _optStr(teacher['email']);
    }
    return ClassRoom(
      id: _str(row['code']),
      name: _str(row['name']),
      teacherId: _str(row['teacher_id']),
      teacherName: teacherName,
      createdAt: readDate(row['created_at']),
    );
  }

  final String id;
  final String name;
  final String teacherId;

  /// Sınıfı açan öğretmenin adı (ya da e-postası); bilinmiyorsa null.
  final String? teacherName;
  final DateTime? createdAt;

  /// Listelerde gösterim: "5-A · Ayşe Hoca".
  String get label => teacherName == null ? name : '$name · $teacherName';
}
