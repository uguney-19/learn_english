import 'package:learn_core/learn_core.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import '../widgets/flashcard.dart';
import '../widgets/word_filter_bar.dart';

/// Kelime kartlarını tek tek gösterir; kart çevrilebilir, ileri/geri gidilebilir,
/// karıştırılabilir, seviye ve kategoriye göre süzülebilir.
class FlashcardsScreen extends StatefulWidget {
  const FlashcardsScreen({super.key, required this.words});

  final List<Word> words;

  @override
  State<FlashcardsScreen> createState() => _FlashcardsScreenState();
}

class _FlashcardsScreenState extends State<FlashcardsScreen> {
  WordFilter _filter = const WordFilter();
  late List<Word> _words = _filter.apply(widget.words);
  int _index = 0;
  bool _showBack = false;

  @override
  void didUpdateWidget(FlashcardsScreen old) {
    super.didUpdateWidget(old);
    if (old.words != widget.words) _setFilter(_filter);
  }

  void _setFilter(WordFilter filter) {
    setState(() {
      _filter = filter;
      _words = filter.apply(widget.words);
      _index = 0;
      _showBack = false;
    });
  }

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
    final isFirst = _index == 0;
    final isLast = _index >= _words.length - 1;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kelime Kartları'),
        toolbarHeight: 64,
        actions: [
          IconButton(
            tooltip: 'Karıştır',
            icon: const Icon(Icons.shuffle),
            onPressed: _words.length < 2 ? null : _shuffle,
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              WordFilterBar(
                words: widget.words,
                filter: _filter,
                onChanged: _setFilter,
              ),
              const SizedBox(height: 12),
              if (_words.isEmpty)
                const Expanded(
                  child: Center(child: Text('Bu filtreye uyan kelime yok.')),
                )
              else ...[
                Row(
                  children: [
                    Expanded(
                      child: LinearProgressIndicator(
                        value: (_index + 1) / _words.length,
                        minHeight: 10,
                        color: AppColors.level(_words[_index].level),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      '${_index + 1} / ${_words.length}',
                      style: Theme.of(context).textTheme.labelLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ],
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
                        key: ValueKey(_words[_index].english),
                        word: _words[_index],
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
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.violet,
                        ),
                        onPressed: isLast ? null : () => _go(1),
                        icon: const Icon(Icons.arrow_forward),
                        label: const Text('Sonraki'),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
