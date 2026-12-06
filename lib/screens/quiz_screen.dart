import 'package:material_ui/material_ui.dart';

import 'package:learn_core/learn_core.dart';

import '../quiz/quiz.dart';
import '../theme.dart';

/// Biten bir quiz'in özeti.
typedef QuizOutcome = ({int score, int total, List<String> wrongWords});

/// Çoktan seçmeli kelime quiz'i: İngilizce kelimenin Türkçe anlamını seç.
class QuizScreen extends StatefulWidget {
  const QuizScreen({
    super.key,
    required this.words,
    this.optionPool,
    this.title = 'Quiz',
    this.questionCount = 10,
    this.onFinished,
  });

  /// Sorulacak kelimeler.
  final List<Word> words;

  /// Yanlış şıkların seçileceği ek kelimeler (hazır quizlerde tüm kelime listesi).
  final List<Word>? optionPool;

  final String title;
  final int questionCount;

  /// Quiz bittiğinde çağrılır (ör. sonucu kaydetmek için).
  final ValueChanged<QuizOutcome>? onFinished;

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  late Quiz _quiz = _newQuiz();

  /// Mevcut soru için seçilen şık; null ise henüz cevaplanmadı.
  String? _selected;

  Quiz _newQuiz() => Quiz.fromWords(
    widget.words,
    questionCount: widget.questionCount,
    optionPool: widget.optionPool,
  );

  void _restart() => setState(() {
    _quiz = _newQuiz();
    _selected = null;
  });

  void _next() {
    setState(() {
      _quiz.answer(_selected!);
      _selected = null;
    });
    if (_quiz.isFinished) {
      widget.onFinished?.call((
        score: _quiz.score,
        total: _quiz.length,
        wrongWords: _quiz.wrongWords,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: SafeArea(
        child: Align(
          alignment: _quiz.isFinished ? Alignment.center : Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: _quiz.isFinished
                  ? _buildResult(context)
                  : SingleChildScrollView(child: _buildQuestion(context)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQuestion(BuildContext context) {
    final question = _quiz.current;
    final text = Theme.of(context).textTheme;
    final answered = _selected != null;
    final isLast = _quiz.index == _quiz.length - 1;
    final correct = answered && question.isCorrect(_selected!);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: LinearProgressIndicator(
                value: _quiz.index / _quiz.length,
                minHeight: 10,
                color: AppColors.pink,
              ),
            ),
            const SizedBox(width: 12),
            const Icon(Icons.star_rounded, color: AppColors.orange),
            Text(
              ' ${_quiz.score}',
              style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Soru ${_quiz.index + 1} / ${_quiz.length}   •   Puan: ${_quiz.score}',
          textAlign: TextAlign.center,
          style: text.labelLarge,
        ),
        const SizedBox(height: 20),
        GradientBox(
          gradient: AppColors.levelGradient(question.word.level),
          padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
          child: Column(
            children: [
              Text(
                'Bu kelimenin anlamı nedir?',
                textAlign: TextAlign.center,
                style: text.titleMedium?.copyWith(
                  color: Colors.white.withValues(alpha: 0.9),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                question.word.english,
                textAlign: TextAlign.center,
                style: text.displaySmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        for (final (i, option) in question.options.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _OptionButton(
              letter: String.fromCharCode(65 + i),
              color: _optionColors[i % _optionColors.length],
              label: option,
              state: !answered
                  ? _OptionState.idle
                  : question.isCorrect(option)
                  ? _OptionState.correct
                  : option == _selected
                  ? _OptionState.wrong
                  : _OptionState.disabled,
              onPressed: answered
                  ? null
                  : () => setState(() => _selected = option),
            ),
          ),
        if (answered) ...[
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: (correct ? AppColors.green : AppColors.orange).withValues(
                alpha: 0.12,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                Text(
                  correct
                      ? 'Doğru! 🎉'
                      : 'Yanlış. Doğru cevap: ${question.correctAnswer}',
                  textAlign: TextAlign.center,
                  style: text.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: correct ? AppColors.green : AppColors.orange,
                  ),
                ),
                if (question.word.example.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    question.word.example,
                    textAlign: TextAlign.center,
                    style: text.bodyMedium?.copyWith(
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.violet),
            onPressed: _next,
            child: Text(isLast ? 'Sonucu gör' : 'Sonraki soru'),
          ),
        ],
      ],
    );
  }

  static const _optionColors = [
    AppColors.violet,
    AppColors.sky,
    AppColors.orange,
    AppColors.pink,
  ];

  Widget _buildResult(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final ratio = _quiz.score / _quiz.length;
    final color = AppColors.score(ratio);
    final message = ratio == 1
        ? 'Mükemmel! Hepsini bildin.'
        : ratio >= 0.7
        ? 'Çok iyi, böyle devam!'
        : ratio >= 0.4
        ? 'Fena değil, biraz daha tekrar yapalım.'
        : 'Kelime kartlarıyla tekrar edip yeniden dene.';

    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 120,
            height: 120,
            decoration: const BoxDecoration(
              gradient: AppColors.sunrise,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.emoji_events_rounded,
              size: 72,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Quiz bitti!',
            style: text.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: 140,
            height: 140,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CircularProgressIndicator(
                  value: ratio,
                  strokeWidth: 12,
                  color: color,
                  backgroundColor: color.withValues(alpha: 0.15),
                  strokeCap: StrokeCap.round,
                ),
                Center(
                  child: Text(
                    '%${(ratio * 100).round()}',
                    style: text.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            '${_quiz.score} / ${_quiz.length} doğru',
            style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center, style: text.titleMedium),
          const SizedBox(height: 24),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: AppColors.violet),
            onPressed: _restart,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Tekrar başla'),
          ),
        ],
      ),
    );
  }
}

enum _OptionState { idle, correct, wrong, disabled }

/// Harfli, renkli seçenek kutusu; cevaplanınca yeşil/kırmızı olur.
class _OptionButton extends StatelessWidget {
  const _OptionButton({
    required this.letter,
    required this.color,
    required this.label,
    required this.state,
    required this.onPressed,
  });

  final String letter;
  final Color color;
  final String label;
  final _OptionState state;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    const red = Color(0xFFEF4444);
    final (Color bg, Color fg, Color badge, IconData? icon) = switch (state) {
      _OptionState.correct => (
        AppColors.green,
        Colors.white,
        Colors.white24,
        Icons.check_circle_rounded,
      ),
      _OptionState.wrong => (red, Colors.white, Colors.white24, Icons.cancel),
      _OptionState.disabled => (
        color.withValues(alpha: 0.05),
        Theme.of(context).colorScheme.onSurfaceVariant,
        color.withValues(alpha: 0.4),
        null,
      ),
      _OptionState.idle => (
        color.withValues(alpha: 0.12),
        Theme.of(context).colorScheme.onSurface,
        color,
        null,
      ),
    };

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: badge,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  letter,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(color: fg, fontWeight: FontWeight.w700),
                ),
              ),
              if (icon != null) Icon(icon, color: fg),
            ],
          ),
        ),
      ),
    );
  }
}
