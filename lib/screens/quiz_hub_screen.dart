import 'package:learn_core/learn_core.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/word_filter_bar.dart';
import 'quiz_screen.dart';

/// Quiz sekmesi: rastgele quiz ve öğretmenlerin yayınladığı hazır quizler.
class QuizHubScreen extends StatefulWidget {
  const QuizHubScreen({
    super.key,
    required this.words,
    this.quizzes = const [],
    this.onFinished,
  });

  final List<Word> words;
  final List<QuizDef> quizzes;

  /// Quiz bitince sonuç ve (hazır quiz ise) quiz bilgisiyle çağrılır.
  final void Function(QuizOutcome outcome, QuizDef? quiz)? onFinished;

  @override
  State<QuizHubScreen> createState() => _QuizHubScreenState();
}

class _QuizHubScreenState extends State<QuizHubScreen> {
  WordFilter _filter = const WordFilter();

  List<Word> _wordsOf(QuizDef quiz) {
    final byId = {for (final w in widget.words) w.id: w};
    return quiz.wordIds.map((id) => byId[id]).whereType<Word>().toList();
  }

  void _start({
    required List<Word> words,
    required String title,
    QuizDef? quiz,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => QuizScreen(
          words: words,
          optionPool: widget.words,
          title: title,
          questionCount: quiz == null ? 10 : words.length,
          onFinished: (o) => widget.onFinished?.call(o, quiz),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final randomWords = _filter.apply(widget.words);
    final playable = widget.quizzes
        .map((q) => (quiz: q, words: _wordsOf(q)))
        .where((e) => e.words.length >= 2)
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Quiz')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.casino_outlined),
                      const SizedBox(width: 8),
                      Text('Rastgele quiz', style: text.titleMedium),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '10 soru, istersen seviye ya da kategori seç.',
                    style: text.bodyMedium,
                  ),
                  const SizedBox(height: 12),
                  WordFilterBar(
                    words: widget.words,
                    filter: _filter,
                    onChanged: (f) => setState(() => _filter = f),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: randomWords.isEmpty
                        ? null
                        : () => _start(
                            words: randomWords,
                            title: _filter.isEmpty
                                ? 'Rastgele quiz'
                                : 'Rastgele quiz (${[_filter.level, _filter.category].where((s) => s.isNotEmpty).join(' · ')})',
                          ),
                    icon: const Icon(Icons.play_arrow),
                    label: Text(
                      randomWords.isEmpty
                          ? 'Bu filtreye uyan kelime yok'
                          : 'Başla (${randomWords.length} kelimeden)',
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text('Öğretmenimin quizleri', style: text.titleMedium),
          const SizedBox(height: 8),
          if (playable.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('Henüz yayınlanmış bir quiz yok.'),
            )
          else
            for (final e in playable)
              Card(
                child: ListTile(
                  leading: CircleAvatar(
                    child: Text(switch (e.quiz.levels) {
                      [] => '?',
                      [final only] => only,
                      [final first, ...] => '$first+',
                    }, style: const TextStyle(fontSize: 13)),
                  ),
                  title: Text(e.quiz.title),
                  subtitle: Text(
                    [
                      if (e.quiz.description.isNotEmpty) e.quiz.description,
                      if (e.quiz.levels.length > 1) e.quiz.levelLabel,
                      '${e.words.length} soru',
                    ].join(' • '),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () =>
                      _start(words: e.words, title: e.quiz.title, quiz: e.quiz),
                ),
              ),
        ],
      ),
    );
  }
}
