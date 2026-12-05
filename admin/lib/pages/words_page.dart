import 'package:file_picker/file_picker.dart';
import 'package:learn_core/learn_core.dart';
import 'package:material_ui/material_ui.dart';

import '../session.dart';
import '../widgets/common.dart';
import '../widgets/responsive_grid.dart';

/// Kelime listesi: arama, filtre, ekle/düzenle/sil ve CSV ile içe aktarma.
class WordsPage extends StatefulWidget {
  const WordsPage({super.key, required this.session});

  final AdminSession session;

  @override
  State<WordsPage> createState() => _WordsPageState();
}

class _WordsPageState extends State<WordsPage> {
  late final Stream<List<Word>> _words = widget.session.content.watchWords();
  String _query = '';
  String _level = '';
  String _category = '';
  int _shown = 50;

  List<Word> _filter(List<Word> words) {
    final q = _query.trim().toLowerCase();
    return words.where((w) {
      if (_level.isNotEmpty && w.level != _level) return false;
      if (_category.isNotEmpty && w.category != _category) return false;
      if (q.isEmpty) return true;
      return w.english.toLowerCase().contains(q) ||
          w.turkish.toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _edit(List<Word> all, [Word? word]) async {
    final result = await showDialog<Word>(
      context: context,
      builder: (_) => WordDialog(word: word, existing: all),
    );
    if (result == null || !mounted) return;
    final s = widget.session;
    await runGuarded(
      context,
      () => word == null
          ? s.content.addWord(result, uid: s.uid)
          : s.content.updateWord(result.copyWith(id: word.id)),
      success: word == null
          ? '“${result.english}” eklendi.'
          : '“${result.english}” güncellendi.',
    );
  }

  Future<void> _delete(Word word) async {
    final ok = await confirm(
      context,
      title: 'Kelime silinsin mi?',
      message:
          '“${word.english} – ${word.turkish}” silinecek. Bu kelimeyi içeren '
          'quizlerden de düşer.',
    );
    if (!ok || !mounted) return;
    await runGuarded(
      context,
      () => widget.session.content.deleteWord(word.id),
      success: 'Kelime silindi.',
    );
  }

  Future<void> _import(List<Word> all) async {
    await showDialog<void>(
      context: context,
      builder: (_) => ImportDialog(session: widget.session, existing: all),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Word>>(
      stream: _words,
      builder: (context, snap) {
        final all = snap.data ?? const <Word>[];
        final header = PageHeader(
          title: 'Kelimeler',
          subtitle: snap.hasData ? '${all.length} kelime' : null,
          actions: [
            OutlinedButton.icon(
              onPressed: snap.hasData ? () => _import(all) : null,
              icon: const Icon(Icons.upload_file),
              label: const Text('CSV içe aktar'),
            ),
            FilledButton.icon(
              onPressed: snap.hasData ? () => _edit(all) : null,
              icon: const Icon(Icons.add),
              label: const Text('Kelime ekle'),
            ),
          ],
        );
        if (!snap.hasData) {
          return PageBody(children: [header, asyncState(snap)]);
        }

        final categories =
            all
                .map((w) => w.category)
                .where((c) => c.isNotEmpty)
                .toSet()
                .toList()
              ..sort();
        final filtered = _filter(all);
        final visible = filtered.take(_shown).toList();

        return PageBody(
          children: [
            header,
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SizedBox(
                          width: 280,
                          child: TextField(
                            decoration: const InputDecoration(
                              labelText: 'Ara (İngilizce ya da Türkçe)',
                              prefixIcon: Icon(Icons.search),
                            ),
                            onChanged: (v) => setState(() {
                              _query = v;
                              _shown = 50;
                            }),
                          ),
                        ),
                        DropdownMenu<String>(
                          width: 160,
                          initialSelection: _level,
                          label: const Text('Seviye'),
                          onSelected: (v) => setState(() => _level = v ?? ''),
                          dropdownMenuEntries: [
                            const DropdownMenuEntry(value: '', label: 'Tümü'),
                            for (final l in kLevels)
                              DropdownMenuEntry(value: l, label: l),
                          ],
                        ),
                        DropdownMenu<String>(
                          width: 200,
                          initialSelection: _category,
                          label: const Text('Kategori'),
                          onSelected: (v) =>
                              setState(() => _category = v ?? ''),
                          dropdownMenuEntries: [
                            const DropdownMenuEntry(value: '', label: 'Tümü'),
                            for (final c in categories)
                              DropdownMenuEntry(value: c, label: c),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (all.isEmpty)
                      EmptyState(
                        icon: Icons.translate,
                        message:
                            'Henüz kelime yok. Tek tek ekleyebilir ya da CSV ile toplu yükleyebilirsin.\n'
                            'Kelime eklenene kadar öğrenci uygulaması yerleşik örnek listeyi kullanır.',
                        action: FilledButton.icon(
                          onPressed: () => _import(all),
                          icon: const Icon(Icons.upload_file),
                          label: const Text('CSV içe aktar'),
                        ),
                      )
                    else if (filtered.isEmpty)
                      const EmptyState(
                        icon: Icons.search_off,
                        message: 'Bu aramaya uyan kelime yok.',
                      )
                    else
                      _WordsTable(
                        words: visible,
                        session: widget.session,
                        onEdit: (w) => _edit(all, w),
                        onDelete: _delete,
                      ),
                    if (filtered.length > visible.length)
                      Center(
                        child: TextButton(
                          onPressed: () => setState(() => _shown += 50),
                          child: Text(
                            '${filtered.length} kelimeden ${visible.length} gösteriliyor — daha fazla göster',
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _WordsTable extends StatelessWidget {
  const _WordsTable({
    required this.words,
    required this.session,
    required this.onEdit,
    required this.onDelete,
  });

  final List<Word> words;
  final AdminSession session;
  final ValueChanged<Word> onEdit;
  final ValueChanged<Word> onDelete;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columnSpacing: 28,
        columns: const [
          DataColumn(label: Text('İngilizce')),
          DataColumn(label: Text('Türkçe')),
          DataColumn(label: Text('Örnek cümle')),
          DataColumn(label: Text('Kategori')),
          DataColumn(label: Text('Seviye')),
          DataColumn(label: Text('')),
        ],
        rows: [
          for (final w in words)
            DataRow(
              cells: [
                DataCell(
                  Text(
                    w.english,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                DataCell(Text(w.turkish)),
                DataCell(
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 320),
                    child: Text(
                      w.example,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontStyle: FontStyle.italic),
                    ),
                  ),
                ),
                DataCell(Text(w.category.isEmpty ? '—' : w.category)),
                DataCell(
                  w.level.isEmpty
                      ? const Text('—')
                      : Chip(
                          label: Text(w.level),
                          visualDensity: VisualDensity.compact,
                        ),
                ),
                DataCell(
                  session.canEdit(w.createdBy)
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Düzenle',
                              icon: const Icon(Icons.edit_outlined),
                              onPressed: () => onEdit(w),
                            ),
                            IconButton(
                              tooltip: 'Sil',
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => onDelete(w),
                            ),
                          ],
                        )
                      : const Tooltip(
                          message: 'Başka bir öğretmenin eklediği kelime',
                          child: Icon(Icons.lock_outline, size: 18),
                        ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Kelime ekleme / düzenleme penceresi.
class WordDialog extends StatefulWidget {
  const WordDialog({super.key, this.word, required this.existing});

  final Word? word;
  final List<Word> existing;

  @override
  State<WordDialog> createState() => _WordDialogState();
}

class _WordDialogState extends State<WordDialog> {
  final _form = GlobalKey<FormState>();
  late final _english = TextEditingController(text: widget.word?.english);
  late final _turkish = TextEditingController(text: widget.word?.turkish);
  late final _example = TextEditingController(text: widget.word?.example);
  late final _category = TextEditingController(text: widget.word?.category);
  late String _level = widget.word?.level ?? '';

  @override
  void dispose() {
    for (final c in [_english, _turkish, _example, _category]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    Navigator.pop(
      context,
      Word(
        english: _english.text.trim(),
        turkish: _turkish.text.trim(),
        example: _example.text.trim(),
        category: _category.text.trim(),
        level: _level,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final categories =
        widget.existing
            .map((w) => w.category)
            .where((c) => c.isNotEmpty)
            .toSet()
            .toList()
          ..sort();

    return AlertDialog(
      title: Text(widget.word == null ? 'Kelime ekle' : 'Kelimeyi düzenle'),
      content: SizedBox(
        width: 460,
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _english,
                autofocus: true,
                maxLength: 80,
                decoration: const InputDecoration(labelText: 'İngilizce *'),
                validator: (v) {
                  final t = (v ?? '').trim();
                  if (t.isEmpty) return 'Zorunlu alan.';
                  final dup = widget.existing.any(
                    (w) =>
                        w.id != widget.word?.id &&
                        w.english.toLowerCase() == t.toLowerCase(),
                  );
                  return dup ? 'Bu kelime zaten listede.' : null;
                },
              ),
              TextFormField(
                controller: _turkish,
                maxLength: 120,
                decoration: const InputDecoration(labelText: 'Türkçe anlamı *'),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Zorunlu alan.' : null,
              ),
              TextFormField(
                controller: _example,
                maxLength: 300,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Örnek cümle (İngilizce)',
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _category,
                      maxLength: 40,
                      decoration: InputDecoration(
                        labelText: 'Kategori',
                        hintText: 'ör. Hayvanlar',
                        suffixIcon: categories.isEmpty
                            ? null
                            : PopupMenuButton<String>(
                                tooltip: 'Var olan kategoriler',
                                icon: const Icon(Icons.arrow_drop_down),
                                onSelected: (c) => _category.text = c,
                                itemBuilder: (_) => [
                                  for (final c in categories)
                                    PopupMenuItem(value: c, child: Text(c)),
                                ],
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  DropdownMenu<String>(
                    width: 140,
                    initialSelection: _level,
                    label: const Text('Seviye'),
                    onSelected: (v) => setState(() => _level = v ?? ''),
                    dropdownMenuEntries: [
                      const DropdownMenuEntry(value: '', label: '—'),
                      for (final l in kLevels)
                        DropdownMenuEntry(value: l, label: l),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Vazgeç'),
        ),
        FilledButton(onPressed: _save, child: const Text('Kaydet')),
      ],
    );
  }
}

const _csvTemplate =
    'ingilizce;türkçe;örnek;kategori;seviye\n'
    'cat;kedi;The cat is sleeping.;Hayvanlar;A1\n'
    'library;kütüphane;I study at the library.;Okul;A2\n';

/// CSV'yi yapıştırma ya da dosyadan seçme, önizleme ve içe aktarma.
class ImportDialog extends StatefulWidget {
  const ImportDialog({
    super.key,
    required this.session,
    required this.existing,
  });

  final AdminSession session;
  final List<Word> existing;

  @override
  State<ImportDialog> createState() => _ImportDialogState();
}

class _ImportDialogState extends State<ImportDialog> {
  final _text = TextEditingController();
  CsvImportResult? _parsed;
  String? _fileName;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _text.addListener(() {
      final t = _text.text;
      setState(() => _parsed = t.trim().isEmpty ? null : parseWordsCsv(t));
    });
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['csv', 'txt'],
    );
    if (files.isEmpty) return;
    final bytes = await files.single.readAsBytes();
    setState(() => _fileName = files.single.name);
    _text.text = decodeCsvBytes(bytes);
  }

  Future<void> _import() async {
    final parsed = _parsed;
    if (parsed == null || parsed.words.isEmpty) return;
    setState(() => _busy = true);
    try {
      final r = await widget.session.content.importWords(
        parsed.words,
        uid: widget.session.uid,
      );
      if (!mounted) return;
      Navigator.pop(context);
      showSnack(
        context,
        '${r.added} kelime eklendi'
        '${r.skipped > 0 ? ', ${r.skipped} kelime zaten vardı (atlandı)' : ''}.',
      );
    } catch (e) {
      if (mounted) showSnack(context, 'İçe aktarma başarısız: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final parsed = _parsed;
    final existing = widget.existing
        .map((w) => w.english.toLowerCase())
        .toSet();
    final duplicates =
        parsed?.words
            .where((w) => existing.contains(w.english.toLowerCase()))
            .length ??
        0;
    final fresh = (parsed?.words.length ?? 0) - duplicates;

    return AlertDialog(
      title: const Text('CSV ile kelime içe aktar'),
      content: SizedBox(
        width: 640,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Excel ya da Google E-Tablolar’da “CSV olarak kaydet / indir” ile oluşturduğun '
                'dosyayı seç ya da içeriği aşağıya yapıştır. İlk satır başlık olabilir '
                '(ingilizce, türkçe, örnek, kategori, seviye); ayırıcı virgül ya da noktalı virgül.',
                style: text.bodyMedium,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: _pickFile,
                    icon: const Icon(Icons.folder_open),
                    label: const Text('Dosya seç'),
                  ),
                  TextButton(
                    onPressed: () => _text.text = _csvTemplate,
                    child: const Text('Örnek şablonu yapıştır'),
                  ),
                  if (_fileName != null) Chip(label: Text(_fileName!)),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _text,
                maxLines: 8,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                decoration: const InputDecoration(
                  hintText: 'ingilizce;türkçe;örnek;kategori;seviye\ncat;kedi;The cat sleeps.;Hayvanlar;A1',
                ),
              ),
              if (parsed != null) ...[
                const SizedBox(height: 16),
                ResponsiveGrid(
                  minItemWidth: 150,
                  spacing: 8,
                  children: [
                    _Count('Eklenecek', fresh, scheme.primary),
                    _Count(
                      'Zaten var (atlanacak)',
                      duplicates,
                      scheme.onSurfaceVariant,
                    ),
                    _Count('Hatalı satır', parsed.errors.length, scheme.error),
                  ],
                ),
                if (parsed.errors.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Hatalı satırlar (içe aktarılmayacak):',
                    style: text.titleSmall,
                  ),
                  for (final e in parsed.errors.take(20))
                    Text(
                      '• $e',
                      style: text.bodySmall?.copyWith(color: scheme.error),
                    ),
                  if (parsed.errors.length > 20)
                    Text(
                      '… ve ${parsed.errors.length - 20} satır daha',
                      style: text.bodySmall,
                    ),
                ],
                if (parsed.words.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text('Önizleme', style: text.titleSmall),
                  for (final w in parsed.words.take(5))
                    Text(
                      '• ${w.english} – ${w.turkish}'
                      '${w.level.isEmpty ? '' : ' (${w.level})'}'
                      '${w.category.isEmpty ? '' : ' · ${w.category}'}',
                      style: text.bodySmall,
                    ),
                ],
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Vazgeç'),
        ),
        FilledButton.icon(
          onPressed: _busy || fresh == 0 ? null : _import,
          icon: _busy
              ? const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.upload),
          label: Text('$fresh kelimeyi içe aktar'),
        ),
      ],
    );
  }
}

class _Count extends StatelessWidget {
  const _Count(this.label, this.value, this.color);

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$value',
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(color: color),
          ),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}
