import 'package:learn_core/learn_core.dart';
import 'package:material_ui/material_ui.dart';

import '../session.dart';
import '../widgets/common.dart';
import '../widgets/responsive_grid.dart';

/// Hazır quizler: oluştur, düzenle, yayınla / taslağa al, sil.
class QuizzesPage extends StatefulWidget {
  const QuizzesPage({super.key, required this.session});

  final AdminSession session;

  @override
  State<QuizzesPage> createState() => _QuizzesPageState();
}

class _QuizzesPageState extends State<QuizzesPage> {
  late final _quizzes = widget.session.content.watchQuizzes();
  late final _words = widget.session.content.watchWords();

  Future<void> _edit(List<Word> words, [QuizDef? quiz]) async {
    final result = await showDialog<QuizDef>(
      context: context,
      builder: (_) => QuizDialog(quiz: quiz, words: words),
    );
    if (result == null || !mounted) return;
    await runGuarded(
      context,
      () => widget.session.content.saveQuiz(result, uid: widget.session.uid),
      success: quiz == null
          ? '“${result.title}” oluşturuldu.'
          : 'Quiz kaydedildi.',
    );
  }

  Future<void> _togglePublished(QuizDef q, List<Word> words) {
    final ids = words.map((w) => w.id).toSet();
    return runGuarded(
      context,
      () => widget.session.content.saveQuiz(
        QuizDef(
          id: q.id,
          title: q.title,
          description: q.description,
          wordIds: q.wordIds.where(ids.contains).toList(),
          level: q.level,
          published: !q.published,
        ),
        uid: widget.session.uid,
      ),
      success: q.published
          ? '“${q.title}” taslağa alındı.'
          : '“${q.title}” yayınlandı.',
    );
  }

  Future<void> _delete(QuizDef q) async {
    final ok = await confirm(
      context,
      title: 'Quiz silinsin mi?',
      message:
          '“${q.title}” silinecek. Öğrencilerin geçmiş sonuçları silinmez.',
    );
    if (!ok || !mounted) return;
    await runGuarded(
      context,
      () => widget.session.content.deleteQuiz(q.id),
      success: 'Quiz silindi.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Word>>(
      stream: _words,
      builder: (context, wordSnap) => StreamBuilder<List<QuizDef>>(
        stream: _quizzes,
        builder: (context, snap) {
          final words = wordSnap.data ?? const <Word>[];
          final ready = snap.hasData && wordSnap.hasData;
          final header = PageHeader(
            title: 'Quizler',
            subtitle: 'Öğrenciler yalnızca yayındaki quizleri görür.',
            actions: [
              FilledButton.icon(
                onPressed: ready && words.length >= 2
                    ? () => _edit(words)
                    : null,
                icon: const Icon(Icons.add),
                label: const Text('Quiz oluştur'),
              ),
            ],
          );
          if (!ready) {
            return PageBody(
              children: [header, asyncState(snap.hasError ? snap : wordSnap)],
            );
          }
          final quizzes = snap.data!;
          final wordIds = words.map((w) => w.id).toSet();

          return PageBody(
            children: [
              header,
              if (quizzes.isEmpty)
                Card(
                  child: EmptyState(
                    icon: Icons.quiz_outlined,
                    message: words.length < 2
                        ? 'Quiz oluşturmak için önce en az 2 kelime ekle.'
                        : 'Henüz quiz yok. Kelimelerden seçerek ilk quizini oluştur.',
                  ),
                )
              else
                ResponsiveGrid(
                  minItemWidth: 320,
                  children: [
                    for (final q in quizzes)
                      _QuizCard(
                        quiz: q,
                        wordCount: q.wordIds.where(wordIds.contains).length,
                        editable: widget.session.canEdit(q.createdBy),
                        onEdit: () => _edit(words, q),
                        onToggle: () => _togglePublished(q, words),
                        onDelete: () => _delete(q),
                      ),
                  ],
                ),
            ],
          );
        },
      ),
    );
  }
}

class _QuizCard extends StatelessWidget {
  const _QuizCard({
    required this.quiz,
    required this.wordCount,
    required this.editable,
    required this.onEdit,
    required this.onToggle,
    required this.onDelete,
  });

  final QuizDef quiz;
  final int wordCount;
  final bool editable;
  final VoidCallback onEdit;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    quiz.title,
                    style: text.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Chip(
                  avatar: Icon(
                    quiz.published ? Icons.visibility : Icons.edit_note,
                    size: 16,
                  ),
                  label: Text(quiz.published ? 'Yayında' : 'Taslak'),
                  visualDensity: VisualDensity.compact,
                  backgroundColor: quiz.published
                      ? scheme.primaryContainer
                      : null,
                ),
              ],
            ),
            if (quiz.description.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(quiz.description, style: text.bodyMedium),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 16,
              children: [
                _Meta(Icons.list_alt, '$wordCount kelime'),
                if (quiz.level.isNotEmpty)
                  _Meta(Icons.signal_cellular_alt, quiz.level),
              ],
            ),
            if (wordCount < quiz.wordIds.length)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  '${quiz.wordIds.length - wordCount} kelime silinmiş; düzenleyip kaydedince listeden çıkar.',
                  style: text.bodySmall?.copyWith(color: scheme.error),
                ),
              ),
            const SizedBox(height: 12),
            if (editable)
              Row(
                children: [
                  Flexible(
                    child: TextButton.icon(
                      onPressed: onToggle,
                      icon: Icon(
                        quiz.published
                            ? Icons.unpublished_outlined
                            : Icons.publish,
                      ),
                      label: Text(quiz.published ? 'Taslağa al' : 'Yayınla'),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Düzenle',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: onEdit,
                  ),
                  IconButton(
                    tooltip: 'Sil',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: onDelete,
                  ),
                ],
              )
            else
              Text(
                'Başka bir öğretmenin quizi',
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
          ],
        ),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta(this.icon, this.label);

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(color: color)),
      ],
    );
  }
}

/// Quiz oluşturma / düzenleme: başlık, açıklama, seviye, yayın durumu ve kelime seçimi.
class QuizDialog extends StatefulWidget {
  const QuizDialog({super.key, this.quiz, required this.words});

  final QuizDef? quiz;
  final List<Word> words;

  @override
  State<QuizDialog> createState() => _QuizDialogState();
}

class _QuizDialogState extends State<QuizDialog> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.quiz?.title);
  late final _description = TextEditingController(
    text: widget.quiz?.description,
  );
  late String _level = widget.quiz?.level ?? '';
  late bool _published = widget.quiz?.published ?? false;
  late final Set<String> _selected = {
    ...?widget.quiz?.wordIds.where((id) => widget.words.any((w) => w.id == id)),
  };
  String _query = '';
  String _filterLevel = '';
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  List<Word> get _visible {
    final q = _query.trim().toLowerCase();
    return widget.words.where((w) {
      if (_filterLevel.isNotEmpty && w.level != _filterLevel) return false;
      return q.isEmpty ||
          w.english.toLowerCase().contains(q) ||
          w.turkish.toLowerCase().contains(q);
    }).toList();
  }

  void _save() {
    final valid = _form.currentState!.validate();
    if (_selected.length < 2 || _selected.length > 100) {
      setState(() => _error = 'En az 2, en fazla 100 kelime seç.');
      return;
    }
    if (!valid) return;
    // Kelime listesindeki sırayı koru.
    final ordered = widget.words
        .map((w) => w.id)
        .where(_selected.contains)
        .toList();
    Navigator.pop(
      context,
      QuizDef(
        id: widget.quiz?.id ?? '',
        title: _title.text.trim(),
        description: _description.text.trim(),
        wordIds: ordered,
        level: _level,
        published: _published,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visible;
    final allVisibleSelected =
        visible.isNotEmpty && visible.every((w) => _selected.contains(w.id));
    final text = Theme.of(context).textTheme;

    return AlertDialog(
      title: Text(widget.quiz == null ? 'Quiz oluştur' : 'Quizi düzenle'),
      content: SizedBox(
        width: 640,
        height: 560,
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _title,
                autofocus: widget.quiz == null,
                maxLength: 100,
                decoration: const InputDecoration(
                  labelText: 'Başlık *',
                  hintText: 'ör. 5. Ünite Tekrar',
                ),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Zorunlu alan.' : null,
              ),
              TextFormField(
                controller: _description,
                maxLength: 500,
                decoration: const InputDecoration(labelText: 'Açıklama'),
              ),
              Row(
                children: [
                  DropdownMenu<String>(
                    width: 150,
                    initialSelection: _level,
                    label: const Text('Seviye'),
                    onSelected: (v) => setState(() => _level = v ?? ''),
                    dropdownMenuEntries: [
                      const DropdownMenuEntry(value: '', label: '—'),
                      for (final l in kLevels)
                        DropdownMenuEntry(value: l, label: l),
                    ],
                  ),
                  const Spacer(),
                  const Text('Yayında'),
                  Switch(
                    value: _published,
                    onChanged: (v) => setState(() => _published = v),
                  ),
                ],
              ),
              const Divider(height: 24),
              Row(
                children: [
                  Text('Kelimeler', style: text.titleSmall),
                  const SizedBox(width: 8),
                  Chip(
                    label: Text('${_selected.length} seçili'),
                    visualDensity: VisualDensity.compact,
                  ),
                  const Spacer(),
                  Flexible(
                    child: TextButton(
                      onPressed: visible.isEmpty
                          ? null
                          : () => setState(() {
                              if (allVisibleSelected) {
                                _selected.removeAll(visible.map((w) => w.id));
                              } else {
                                _selected.addAll(visible.map((w) => w.id));
                              }
                            }),
                      child: Text(
                        allVisibleSelected
                            ? 'Görünenleri bırak'
                            : 'Görünenlerin hepsini seç',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      decoration: const InputDecoration(
                        labelText: 'Kelime ara',
                        prefixIcon: Icon(Icons.search),
                      ),
                      onChanged: (v) => setState(() => _query = v),
                    ),
                  ),
                  const SizedBox(width: 12),
                  DropdownMenu<String>(
                    width: 130,
                    initialSelection: _filterLevel,
                    label: const Text('Seviye'),
                    onSelected: (v) => setState(() => _filterLevel = v ?? ''),
                    dropdownMenuEntries: [
                      const DropdownMenuEntry(value: '', label: 'Tümü'),
                      for (final l in kLevels)
                        DropdownMenuEntry(value: l, label: l),
                    ],
                  ),
                ],
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView.builder(
                  itemCount: visible.length,
                  itemBuilder: (context, i) {
                    final w = visible[i];
                    return CheckboxListTile(
                      dense: true,
                      value: _selected.contains(w.id),
                      onChanged: (on) => setState(() {
                        on! ? _selected.add(w.id) : _selected.remove(w.id);
                        _error = null;
                      }),
                      title: Text('${w.english} – ${w.turkish}'),
                      subtitle: w.level.isEmpty && w.category.isEmpty
                          ? null
                          : Text(
                              [
                                w.level,
                                w.category,
                              ].where((s) => s.isNotEmpty).join(' · '),
                            ),
                    );
                  },
                ),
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
