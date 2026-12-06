import 'dart:math';

import 'package:flutter/services.dart';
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

  /// Quizin atanabileceği sınıflar: öğretmen kendi sınıflarını, admin hepsini görür.
  late final _classes = widget.session.admin.watchClasses(
    teacherId: widget.session.isAdmin ? null : widget.session.uid,
  );

  Future<void> _edit(
    List<Word> words,
    List<ClassRoom> classes, [
    QuizDef? quiz,
  ]) async {
    final result = await showDialog<QuizDef>(
      context: context,
      builder: (_) => QuizDialog(
        quiz: quiz,
        words: words,
        classes: classes,
        maxClasses: widget.session.isAdmin ? 10 : 5,
      ),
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
        q.copyWith(
          wordIds: q.wordIds.where(ids.contains).toList(),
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
    return StreamBuilder<List<ClassRoom>>(
      stream: _classes,
      builder: (context, classSnap) => StreamBuilder<List<Word>>(
        stream: _words,
        builder: (context, wordSnap) => StreamBuilder<List<QuizDef>>(
          stream: _quizzes,
          builder: (context, snap) {
            final words = wordSnap.data ?? const <Word>[];
            final classes = classSnap.data ?? const <ClassRoom>[];
            final classNames = {
              for (final c in classes) c.id: classLabel(c, classes),
            };
            final ready = snap.hasData && wordSnap.hasData && classSnap.hasData;
            final header = PageHeader(
              title: 'Quizler',
              subtitle:
                  'Öğrenciler yalnızca yayındaki quizleri görür; sınıf seçtiysen '
                  'yalnızca o sınıflar.',
              actions: [
                FilledButton.icon(
                  onPressed: ready && words.length >= 2
                      ? () => _edit(words, classes)
                      : null,
                  icon: const Icon(Icons.add),
                  label: const Text('Quiz oluştur'),
                ),
              ],
            );
            if (!ready) {
              return PageBody(
                children: [
                  header,
                  asyncState(
                    snap.hasError
                        ? snap
                        : wordSnap.hasError
                        ? wordSnap
                        : classSnap,
                  ),
                ],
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
                          audience: q.classIds.isEmpty
                              ? 'Tüm öğrenciler'
                              : q.classIds
                                    .map((id) => classNames[id] ?? id)
                                    .join(', '),
                          editable: widget.session.canEdit(q.createdBy),
                          onEdit: () => _edit(words, classes, q),
                          onToggle: () => _togglePublished(q, words),
                          onDelete: () => _delete(q),
                        ),
                    ],
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _QuizCard extends StatelessWidget {
  const _QuizCard({
    required this.quiz,
    required this.wordCount,
    required this.audience,
    required this.editable,
    required this.onEdit,
    required this.onToggle,
    required this.onDelete,
  });

  final QuizDef quiz;
  final int wordCount;

  /// Quizi kimlerin gördüğü: "Tüm öğrenciler" ya da sınıf adları.
  final String audience;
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
                if (quiz.levels.isNotEmpty)
                  _Meta(Icons.signal_cellular_alt, quiz.levelLabel),
                _Meta(
                  quiz.classIds.isEmpty ? Icons.public : Icons.groups_outlined,
                  audience,
                ),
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
  const QuizDialog({
    super.key,
    this.quiz,
    required this.words,
    this.classes = const [],
    this.maxClasses = 10,
    this.random,
  });

  final QuizDef? quiz;
  final List<Word> words;

  /// Rastgele seçim için (testlerde sabit tohumla verilir).
  final Random? random;

  /// Seçilebilecek sınıflar.
  final List<ClassRoom> classes;
  final int maxClasses;

  @override
  State<QuizDialog> createState() => _QuizDialogState();
}

class _QuizDialogState extends State<QuizDialog> {
  /// Bir quizde en fazla kaç kelime olabilir (güvenlik kurallarıyla aynı).
  static const _maxWords = 100;

  final _form = GlobalKey<FormState>();
  final _randomCount = TextEditingController(text: '10');
  late final Random _random = widget.random ?? Random();

  /// Rastgele seçimden sonra gösterilen bilgi.
  String? _note;
  late final _title = TextEditingController(text: widget.quiz?.title);
  late final _description = TextEditingController(
    text: widget.quiz?.description,
  );

  /// Quizin seviyeleri (birden çok seçilebilir).
  late final Set<String> _levels = {...?widget.quiz?.levels};
  late bool _published = widget.quiz?.published ?? false;

  /// Boşsa quiz tüm öğrencilere açıktır.
  late final Set<String> _classIds = {...?widget.quiz?.classIds};
  late final Set<String> _selected = {
    ...?widget.quiz?.wordIds.where((id) => widget.words.any((w) => w.id == id)),
  };
  String _query = '';

  /// Kelime listesindeki seviye süzgeci; boşsa tüm seviyeler.
  final Set<String> _filterLevels = {};
  String _filterCategory = '';

  /// Kelimelerde geçen kategoriler (alfabetik).
  late final List<String> _categories = {
    for (final w in widget.words)
      if (w.category.isNotEmpty) w.category,
  }.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _randomCount.dispose();
    super.dispose();
  }

  List<Word> get _visible {
    final q = _query.trim().toLowerCase();
    return widget.words.where((w) {
      if (_filterLevels.isNotEmpty && !_filterLevels.contains(w.level)) {
        return false;
      }
      if (_filterCategory.isNotEmpty && w.category != _filterCategory) {
        return false;
      }
      return q.isEmpty ||
          w.english.toLowerCase().contains(q) ||
          w.turkish.toLowerCase().contains(q);
    }).toList();
  }

  void _save() {
    // Telefonda başlık alanı yukarıda kaydırılıp kapanmış olabilir; doğrulama
    // ona ulaşamazsa yine de boş başlığı yakala.
    final valid =
        (_form.currentState?.validate() ?? true) &&
        _title.text.trim().isNotEmpty;
    if (_selected.length < 2 || _selected.length > 100) {
      setState(() => _error = 'En az 2, en fazla 100 kelime seç.');
      return;
    }
    if (_classIds.length > widget.maxClasses) {
      setState(
        () => _error = 'En fazla ${widget.maxClasses} sınıf seçebilirsin.',
      );
      return;
    }
    if (!valid) {
      if (_title.text.trim().isEmpty) {
        setState(() => _error = 'Başlık zorunlu.');
      }
      return;
    }
    // Sınıfları listedeki sırayla yaz; burada görünmeyen (ör. admin'in eklediği)
    // sınıfları koru.
    final known = widget.classes.map((c) => c.id).toList();
    final classIds = [
      ...known.where(_classIds.contains),
      ..._classIds.where((id) => !known.contains(id)),
    ];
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
        levels: QuizDef.sortLevels(_levels),
        published: _published,
        classIds: classIds,
      ),
    );
  }

  /// Görünen (süzülmüş) kelimelerden, henüz seçilmemiş olanlar arasından
  /// istenen sayıda rastgele kelime ekler.
  void _pickRandom(List<Word> visible) {
    final wanted = int.tryParse(_randomCount.text.trim());
    if (wanted == null || wanted < 1) {
      setState(() {
        _note = null;
        _error = 'Rastgele seçim için 1 ya da daha büyük bir sayı yaz.';
      });
      return;
    }
    final room = _maxWords - _selected.length;
    if (room <= 0) {
      setState(() {
        _note = null;
        _error = 'Bir quizde en fazla $_maxWords kelime olabilir.';
      });
      return;
    }
    final pool = [
      for (final w in visible)
        if (!_selected.contains(w.id)) w,
    ]..shuffle(_random);
    final take = min(wanted, min(pool.length, room));
    setState(() {
      _error = null;
      _selected.addAll(pool.take(take).map((w) => w.id));
      _note = take == wanted
          ? '$take kelime rastgele seçildi.'
          : pool.length < wanted && pool.length <= room
          ? 'Listede seçilmemiş $take kelime vardı; hepsi seçildi.'
          : '$take kelime seçildi (bir quizde en fazla $_maxWords kelime olabilir).';
    });
  }

  /// Kelime listesi için çoklu seviye süzgeci.
  Widget _levelFilter() {
    final quizLevels = QuizDef.sortLevels(_levels);
    final label = _filterLevels.isEmpty
        ? 'Seviye: Tümü'
        : 'Seviye: ${QuizDef.sortLevels(_filterLevels).join(', ')}';
    return MenuAnchor(
      menuChildren: [
        MenuItemButton(
          leadingIcon: const Icon(Icons.select_all, size: 18),
          onPressed: () => setState(_filterLevels.clear),
          child: const Text('Tüm seviyeler'),
        ),
        if (quizLevels.isNotEmpty)
          MenuItemButton(
            leadingIcon: const Icon(Icons.auto_awesome, size: 18),
            onPressed: () => setState(
              () => _filterLevels
                ..clear()
                ..addAll(quizLevels),
            ),
            child: Text('Quizin seviyeleri (${quizLevels.join(', ')})'),
          ),
        const Divider(height: 1),
        for (final l in kLevels)
          CheckboxMenuButton(
            value: _filterLevels.contains(l),
            closeOnActivate: false,
            onChanged: (on) => setState(
              () => on! ? _filterLevels.add(l) : _filterLevels.remove(l),
            ),
            child: Text(
              '$l (${widget.words.where((w) => w.level == l).length})',
            ),
          ),
      ],
      builder: (context, controller, _) => SizedBox(
        height: 48,
        child: OutlinedButton.icon(
          onPressed: () =>
              controller.isOpen ? controller.close() : controller.open(),
          icon: const Icon(Icons.filter_list, size: 18),
          label: Text(label, overflow: TextOverflow.ellipsis),
        ),
      ),
    );
  }

  Widget _audience(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final hidden = _classIds
        .where((id) => !widget.classes.any((c) => c.id == id))
        .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Kimler görsün?', style: text.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              avatar: const Icon(Icons.public, size: 18),
              label: const Text('Tüm öğrenciler'),
              selected: _classIds.isEmpty,
              onSelected: (_) => setState(() {
                _classIds.clear();
                _error = null;
              }),
            ),
            for (final c in widget.classes)
              FilterChip(
                label: Text(classLabel(c, widget.classes)),
                selected: _classIds.contains(c.id),
                onSelected: (on) => setState(() {
                  on ? _classIds.add(c.id) : _classIds.remove(c.id);
                  _error = null;
                }),
              ),
          ],
        ),
        if (widget.classes.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Sınıflar sayfasından sınıf açınca quizi belirli sınıflara atayabilirsin.',
              style: text.bodySmall,
            ),
          )
        else if (hidden > 0)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              '+ $hidden başka sınıf (admin ekledi; korunur)',
              style: text.bodySmall,
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // Telefonda pencere tam ekran açılır; denetimler alt satırlara sarılır.
    final narrow = MediaQuery.sizeOf(context).width < 720;
    final visible = _visible;
    final header = _header(context, visible, narrow: narrow);
    final title = Text(widget.quiz == null ? 'Quiz oluştur' : 'Quizi düzenle');

    if (narrow) {
      return Dialog.fullscreen(
        child: Scaffold(
          appBar: AppBar(
            leading: IconButton(
              icon: const Icon(Icons.close),
              tooltip: 'Vazgeç',
              onPressed: () => Navigator.pop(context),
            ),
            title: title,
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilledButton(
                  onPressed: _save,
                  child: const Text('Kaydet'),
                ),
              ),
            ],
          ),
          body: Form(
            key: _form,
            // Üst kısım ve kelime listesi birlikte kayar.
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  sliver: SliverToBoxAdapter(child: header),
                ),
                SliverList.builder(
                  itemCount: visible.length,
                  itemBuilder: (context, i) => _wordTile(visible[i]),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ],
            ),
          ),
        ),
      );
    }

    return AlertDialog(
      title: title,
      content: SizedBox(
        width: 760,
        height: 640,
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              header,
              const SizedBox(height: 8),
              Expanded(
                child: ListView.builder(
                  itemCount: visible.length,
                  itemBuilder: (context, i) => _wordTile(visible[i]),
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

  /// Kelime listesinin üstündeki her şey: bilgiler, seviyeler, sınıflar,
  /// seçim düğmeleri ve süzgeçler.
  Widget _header(
    BuildContext context,
    List<Word> visible, {
    required bool narrow,
  }) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final allVisibleSelected =
        visible.isNotEmpty && visible.every((w) => _selected.contains(w.id));

    final levelChips = Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 4),
          child: Text('Seviyeler', style: text.titleSmall),
        ),
        for (final l in kLevels)
          FilterChip(
            label: Text(l),
            visualDensity: VisualDensity.compact,
            // İşaret çıkınca çip genişler ve yanındakiler kayar.
            showCheckmark: false,
            selected: _levels.contains(l),
            onSelected: (on) =>
                setState(() => on ? _levels.add(l) : _levels.remove(l)),
          ),
      ],
    );
    final published = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('Yayında'),
        Switch(
          value: _published,
          onChanged: (v) => setState(() => _published = v),
        ),
      ],
    );

    final selectedChip = Chip(
      label: Text('${_selected.length} seçili'),
      visualDensity: VisualDensity.compact,
      onDeleted: _selected.isEmpty
          ? null
          : () => setState(() {
              _selected.clear();
              _note = null;
            }),
      deleteButtonTooltipMessage: 'Seçimi temizle',
    );
    final countField = SizedBox(
      width: 64,
      child: TextField(
        key: const ValueKey('random-count'),
        controller: _randomCount,
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(3),
        ],
        textAlign: TextAlign.center,
        decoration: const InputDecoration(labelText: 'Adet'),
        onSubmitted: (_) => _pickRandom(visible),
      ),
    );
    final randomButton = Tooltip(
      message:
          'Aşağıdaki listeden, seçili olmayanlar arasından '
          'rastgele kelime ekler',
      child: TextButton.icon(
        onPressed: visible.isEmpty ? null : () => _pickRandom(visible),
        icon: const Icon(Icons.shuffle, size: 18),
        label: const Text('Rastgele seç'),
      ),
    );
    final allButton = TextButton(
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
            : 'Görünen ${visible.length} kelimeyi seç',
        overflow: TextOverflow.ellipsis,
      ),
    );
    final search = TextField(
      decoration: const InputDecoration(
        labelText: 'Kelime ara',
        prefixIcon: Icon(Icons.search),
      ),
      onChanged: (v) => setState(() => _query = v),
    );
    final category = DropdownMenu<String>(
      width: 220,
      enabled: _categories.isNotEmpty,
      initialSelection: _filterCategory,
      label: const Text('Kategori'),
      onSelected: (v) => setState(() => _filterCategory = v ?? ''),
      dropdownMenuEntries: [
        const DropdownMenuEntry(value: '', label: 'Tümü'),
        for (final c in _categories)
          DropdownMenuEntry(
            value: c,
            label: '$c (${widget.words.where((w) => w.category == c).length})',
          ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        TextFormField(
          controller: _title,
          autofocus: widget.quiz == null && !narrow,
          maxLength: 100,
          decoration: const InputDecoration(
            labelText: 'Başlık *',
            hintText: 'ör. 5. Ünite Tekrar',
          ),
          validator: (v) => (v ?? '').trim().isEmpty ? 'Zorunlu alan.' : null,
        ),
        TextFormField(
          controller: _description,
          maxLength: 500,
          decoration: const InputDecoration(labelText: 'Açıklama'),
        ),
        if (narrow) ...[
          levelChips,
          Align(alignment: Alignment.centerLeft, child: published),
        ] else
          Row(
            children: [
              Expanded(child: levelChips),
              const SizedBox(width: 12),
              published,
            ],
          ),
        const SizedBox(height: 12),
        _audience(context),
        const Divider(height: 24),
        if (narrow)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('Kelimeler', style: text.titleSmall),
              selectedChip,
              countField,
              randomButton,
              allButton,
            ],
          )
        else
          Row(
            children: [
              Text('Kelimeler', style: text.titleSmall),
              const SizedBox(width: 8),
              selectedChip,
              const Spacer(),
              countField,
              const SizedBox(width: 4),
              randomButton,
              Flexible(child: allButton),
            ],
          ),
        const SizedBox(height: 8),
        if (narrow) ...[
          search,
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [_levelFilter(), category],
          ),
        ] else
          Row(
            children: [
              Expanded(child: search),
              const SizedBox(width: 12),
              _levelFilter(),
              const SizedBox(width: 12),
              category,
            ],
          ),
        if (_note != null && _error == null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              _note!,
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_error!, style: TextStyle(color: scheme.error)),
          ),
      ],
    );
  }

  Widget _wordTile(Word w) => CheckboxListTile(
    dense: true,
    value: _selected.contains(w.id),
    onChanged: (on) => setState(() {
      on! ? _selected.add(w.id) : _selected.remove(w.id);
      _error = null;
    }),
    title: Text('${w.english} – ${w.turkish}'),
    subtitle: w.level.isEmpty && w.category.isEmpty
        ? null
        : Text([w.level, w.category].where((s) => s.isNotEmpty).join(' · ')),
  );
}
