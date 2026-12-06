import 'package:learn_core/learn_core.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';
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

    final white = Colors.white;
    return Scaffold(
      appBar: AppBar(title: const Text('Quiz'), toolbarHeight: 64),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          GradientBox(
            gradient: AppColors.brand,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(Icons.casino_rounded, color: white, size: 28),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Rastgele quiz',
                            style: text.titleLarge?.copyWith(
                              color: white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            '10 soru, istersen seviye ya da kategori seç.',
                            style: text.bodyMedium?.copyWith(
                              color: white.withValues(alpha: 0.9),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: WordFilterBar(
                    words: widget.words,
                    filter: _filter,
                    onChanged: (f) => setState(() => _filter = f),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: white,
                    foregroundColor: AppColors.violet,
                  ),
                  onPressed: randomWords.isEmpty
                      ? null
                      : () => _start(
                          words: randomWords,
                          title: _filter.isEmpty
                              ? 'Rastgele quiz'
                              : 'Rastgele quiz (${[_filter.level, _filter.category].where((s) => s.isNotEmpty).join(' · ')})',
                        ),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(
                    randomWords.isEmpty
                        ? 'Bu filtreye uyan kelime yok'
                        : 'Başla (${randomWords.length} kelimeden)',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          Row(
            children: [
              const Icon(Icons.star_rounded, color: AppColors.orange),
              const SizedBox(width: 6),
              Text(
                'Öğretmenimin quizleri',
                style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (playable.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    const Icon(
                      Icons.hourglass_empty_rounded,
                      color: AppColors.sky,
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text('Henüz yayınlanmış bir quiz yok.'),
                    ),
                  ],
                ),
              ),
            )
          else
            for (final (i, e) in playable.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _QuizCard(
                  quiz: e.quiz,
                  questions: e.words.length,
                  color: e.quiz.levels.isEmpty
                      ? _palette[i % _palette.length]
                      : AppColors.level(e.quiz.levels.first),
                  onTap: () =>
                      _start(words: e.words, title: e.quiz.title, quiz: e.quiz),
                ),
              ),
        ],
      ),
    );
  }

  static const _palette = [
    AppColors.pink,
    AppColors.sky,
    AppColors.orange,
    AppColors.teal,
  ];
}

/// Öğretmenin hazırladığı quiz: solda seviye rengi, sağda başlat düğmesi.
class _QuizCard extends StatelessWidget {
  const _QuizCard({
    required this.quiz,
    required this.questions,
    required this.color,
    required this.onTap,
  });

  final QuizDef quiz;
  final int questions;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      color: color.withValues(alpha: 0.10),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  switch (quiz.levels) {
                    [] => '?',
                    [final only] => only,
                    [final first, ...] => '$first+',
                  },
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      quiz.title,
                      style: text.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        if (quiz.description.isNotEmpty) quiz.description,
                        if (quiz.levels.length > 1) quiz.levelLabel,
                        '$questions soru',
                      ].join(' • '),
                    ),
                  ],
                ),
              ),
              Icon(Icons.play_circle_fill_rounded, color: color, size: 36),
            ],
          ),
        ),
      ),
    );
  }
}
