import 'package:material_ui/material_ui.dart';

import 'package:learn_core/learn_core.dart';

import '../quiz/quiz.dart';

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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LinearProgressIndicator(value: _quiz.index / _quiz.length),
        const SizedBox(height: 8),
        Text(
          'Soru ${_quiz.index + 1} / ${_quiz.length}   •   Puan: ${_quiz.score}',
          textAlign: TextAlign.center,
          style: text.labelLarge,
        ),
        const SizedBox(height: 32),
        Text(
          'Bu kelimenin anlamı nedir?',
          textAlign: TextAlign.center,
          style: text.titleMedium,
        ),
        const SizedBox(height: 8),
        Text(
          question.word.english,
          textAlign: TextAlign.center,
          style: text.displaySmall?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 32),
        for (final option in question.options)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _OptionButton(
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
          Text(
            question.isCorrect(_selected!)
                ? 'Doğru! 🎉'
                : 'Yanlış. Doğru cevap: ${question.correctAnswer}',
            textAlign: TextAlign.center,
            style: text.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            question.word.example,
            textAlign: TextAlign.center,
            style: text.bodyMedium?.copyWith(fontStyle: FontStyle.italic),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _next,
            child: Text(isLast ? 'Sonucu gör' : 'Sonraki soru'),
          ),
        ],
      ],
    );
  }

  Widget _buildResult(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final ratio = _quiz.score / _quiz.length;
    final message = ratio == 1
        ? 'Mükemmel! Hepsini bildin.'
        : ratio >= 0.7
        ? 'Çok iyi, böyle devam!'
        : ratio >= 0.4
        ? 'Fena değil, biraz daha tekrar yapalım.'
        : 'Kelime kartlarıyla tekrar edip yeniden dene.';

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.emoji_events,
          size: 72,
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(height: 16),
        Text('Quiz bitti!', style: text.headlineMedium),
        const SizedBox(height: 8),
        Text(
          '${_quiz.score} / ${_quiz.length} doğru',
          style: text.displaySmall,
        ),
        const SizedBox(height: 8),
        Text(message, textAlign: TextAlign.center, style: text.titleMedium),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: _restart,
          icon: const Icon(Icons.refresh),
          label: const Text('Tekrar başla'),
        ),
      ],
    );
  }
}

enum _OptionState { idle, correct, wrong, disabled }

class _OptionButton extends StatelessWidget {
  const _OptionButton({
    required this.label,
    required this.state,
    required this.onPressed,
  });

  final String label;
  final _OptionState state;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (Color? bg, Color? fg, IconData? icon) = switch (state) {
      _OptionState.correct => (
        Colors.green.shade600,
        Colors.white,
        Icons.check_circle,
      ),
      _OptionState.wrong => (scheme.error, scheme.onError, Icons.cancel),
      _ => (null, null, null),
    };

    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
        backgroundColor: bg,
        foregroundColor: fg,
        disabledBackgroundColor: bg,
        disabledForegroundColor: fg,
        textStyle: Theme.of(context).textTheme.titleMedium,
      ),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          if (icon != null) Icon(icon, color: fg),
        ],
      ),
    );
  }
}
