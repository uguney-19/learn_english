import 'dart:convert';

import 'models.dart';

/// CSV dosyasının baytlarını metne çevirir. Önce UTF-8 denenir; olmazsa Türkçe
/// Excel'in kullandığı Windows-1254 kodlaması varsayılır (ğ, ı, ş, İ bozulmasın diye).
String decodeCsvBytes(List<int> bytes) {
  try {
    return utf8.decode(bytes);
  } on FormatException {
    return String.fromCharCodes(bytes.map((b) => _cp1254[b] ?? b));
  }
}

/// Windows-1254'ün Latin-1'den farklı olan Türkçe harfleri.
const _cp1254 = {
  0xD0: 0x011E, // Ğ
  0xF0: 0x011F, // ğ
  0xDD: 0x0130, // İ
  0xFD: 0x0131, // ı
  0xDE: 0x015E, // Ş
  0xFE: 0x015F, // ş
};

/// CSV'deki hatalı bir satır.
class CsvRowError {
  const CsvRowError(this.line, this.message);

  /// 1'den başlayan satır numarası.
  final int line;
  final String message;

  @override
  String toString() => '$line. satır: $message';
}

class CsvImportResult {
  const CsvImportResult(this.words, this.errors);

  final List<Word> words;
  final List<CsvRowError> errors;
}

/// Başlık adlarının kabul edilen yazılışları (küçük harf, Türkçe karakterler korunur).
const _headerAliases = {
  'english': ['english', 'ingilizce', 'word', 'kelime', 'en'],
  'turkish': ['turkish', 'türkçe', 'turkce', 'anlam', 'meaning', 'tr'],
  'example': ['example', 'örnek', 'ornek', 'örnek cümle', 'sentence'],
  'category': ['category', 'kategori', 'konu'],
  'level': ['level', 'seviye'],
};

/// Kelime listesini CSV metninden okur.
///
/// - Ayırıcı virgül ya da noktalı virgül olabilir (Türkçe Excel `;` kullanır).
/// - İlk satır başlıksa sütunlar başlığa göre eşlenir (İngilizce ya da Türkçe adlar);
///   başlık yoksa sıra: ingilizce, türkçe, örnek, kategori, seviye.
/// - Tırnak içindeki ayırıcılar ve `""` kaçışı desteklenir.
/// - Aynı İngilizce kelime dosyada iki kez geçerse ikincisi hata sayılır.
CsvImportResult parseWordsCsv(String text) {
  final rows = _parseRows(text.replaceFirst('\uFEFF', ''));
  final words = <Word>[];
  final errors = <CsvRowError>[];
  if (rows.isEmpty) return CsvImportResult(words, errors);

  var columns = {
    'english': 0,
    'turkish': 1,
    'example': 2,
    'category': 3,
    'level': 4,
  };
  var start = 0;
  final header = _headerColumns(rows.first.cells);
  if (header != null) {
    columns = header;
    start = 1;
  }

  final seen = <String>{};
  for (final row in rows.skip(start)) {
    String cell(String name) {
      final i = columns[name];
      return i != null && i < row.cells.length ? row.cells[i].trim() : '';
    }

    if (row.cells.every((c) => c.trim().isEmpty)) continue;
    final english = cell('english');
    final turkish = cell('turkish');
    if (english.isEmpty || turkish.isEmpty) {
      errors.add(
        CsvRowError(row.line, 'İngilizce ve Türkçe alanları zorunlu.'),
      );
      continue;
    }
    final level = cell('level').toUpperCase();
    if (level.isNotEmpty && !kLevels.contains(level)) {
      errors.add(
        CsvRowError(
          row.line,
          'Seviye "$level" geçersiz (${kLevels.join(', ')}).',
        ),
      );
      continue;
    }
    if (!seen.add(english.toLowerCase())) {
      errors.add(
        CsvRowError(row.line, '"$english" dosyada birden fazla kez var.'),
      );
      continue;
    }
    words.add(
      Word(
        english: english,
        turkish: turkish,
        example: cell('example'),
        category: cell('category'),
        level: level,
      ),
    );
  }
  return CsvImportResult(words, errors);
}

Map<String, int>? _headerColumns(List<String> cells) {
  final result = <String, int>{};
  for (var i = 0; i < cells.length; i++) {
    final name = cells[i].trim().toLowerCase();
    for (final entry in _headerAliases.entries) {
      if (entry.value.contains(name)) result.putIfAbsent(entry.key, () => i);
    }
  }
  return result.containsKey('english') && result.containsKey('turkish')
      ? result
      : null;
}

class _Row {
  _Row(this.line, this.cells);
  final int line;
  final List<String> cells;
}

List<_Row> _parseRows(String text) {
  final firstLine = text.split('\n').first;
  final delimiter =
      ';'.allMatches(firstLine).length > ','.allMatches(firstLine).length
      ? ';'
      : ',';

  final rows = <_Row>[];
  var cells = <String>[];
  final cell = StringBuffer();
  var inQuotes = false;
  var line = 1;
  var rowStartLine = 1;

  void endCell() {
    cells.add(cell.toString());
    cell.clear();
  }

  void endRow() {
    endCell();
    rows.add(_Row(rowStartLine, cells));
    cells = [];
  }

  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (inQuotes) {
      if (c == '"') {
        if (i + 1 < text.length && text[i + 1] == '"') {
          cell.write('"');
          i++;
        } else {
          inQuotes = false;
        }
      } else {
        if (c == '\n') line++;
        cell.write(c);
      }
    } else if (c == '"') {
      inQuotes = true;
    } else if (c == delimiter) {
      endCell();
    } else if (c == '\r') {
      // \r\n satır sonlarında \r yok sayılır.
    } else if (c == '\n') {
      endRow();
      line++;
      rowStartLine = line;
    } else {
      cell.write(c);
    }
  }
  if (cell.isNotEmpty || cells.isNotEmpty) endRow();
  return rows;
}
