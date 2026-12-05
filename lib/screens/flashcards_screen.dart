import 'package:material_ui/material_ui.dart';

import '../data/word.dart';
import '../widgets/flashcard.dart';

/// Kelime kartlarını tek tek gösterir; kart çevrilebilir, ileri/geri gidilebilir, karıştırılabilir.
class FlashcardsScreen extends StatefulWidget {
  const FlashcardsScreen({super.key, required this.words});

  final List<Word> words;

  @override
  State<FlashcardsScreen> createState() => _FlashcardsScreenState();
}

class _FlashcardsScreenState extends State<FlashcardsScreen> {
  late List<Word> _words = [...widget.words];
  int _index = 0;
  bool _showBack = false;

  void _go(int delta) {
    setState(() {
      _index = (_index + delta).clamp(0, _words.length - 1);
      _showBack = false;
    });
  }

  void _shuffle() {
    setState(() {
      _words = [..._words]..shuffle();
      _index = 0;
      _showBack = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final word = _words[_index];
    final isFirst = _index == 0;
    final isLast = _index == _words.length - 1;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kelime Kartları'),
        actions: [
          IconButton(
            tooltip: 'Karıştır',
            icon: const Icon(Icons.shuffle),
            onPressed: _shuffle,
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              LinearProgressIndicator(value: (_index + 1) / _words.length),
              const SizedBox(height: 8),
              Text(
                '${_index + 1} / ${_words.length}',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 16),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: 520,
                      maxHeight: 420,
                    ),
                    child: Flashcard(
                      key: ValueKey(word.english),
                      word: word,
                      showBack: _showBack,
                      onTap: () => setState(() => _showBack = !_showBack),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: isFirst ? null : () => _go(-1),
                      icon: const Icon(Icons.arrow_back),
                      label: const Text('Önceki'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: isLast ? null : () => _go(1),
                      icon: const Icon(Icons.arrow_forward),
                      label: const Text('Sonraki'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
