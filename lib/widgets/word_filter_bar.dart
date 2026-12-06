import 'package:learn_core/learn_core.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Seviye ve kategoriye göre kelime süzgeci. Boş alan = filtre yok.
class WordFilter {
  const WordFilter({this.level = '', this.category = ''});

  final String level;
  final String category;

  bool get isEmpty => level.isEmpty && category.isEmpty;

  List<Word> apply(List<Word> words) => words
      .where(
        (w) =>
            (level.isEmpty || w.level == level) &&
            (category.isEmpty || w.category == category),
      )
      .toList();
}

/// Kelimelerde bulunan seviye ve kategorileri seçilebilir çipler olarak gösterir.
/// Kelimelerde hiç seviye/kategori yoksa hiçbir şey göstermez.
class WordFilterBar extends StatelessWidget {
  const WordFilterBar({
    super.key,
    required this.words,
    required this.filter,
    required this.onChanged,
  });

  final List<Word> words;
  final WordFilter filter;
  final ValueChanged<WordFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    final levels = kLevels
        .where((l) => words.any((w) => w.level == l))
        .toList();
    final categories =
        words.map((w) => w.category).where((c) => c.isNotEmpty).toSet().toList()
          ..sort();
    if (levels.isEmpty && categories.isEmpty) return const SizedBox.shrink();

    return Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final l in levels)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      label: Text(l),
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: filter.level == l
                            ? Colors.white
                            : AppColors.level(l),
                      ),
                      showCheckmark: false,
                      selectedColor: AppColors.level(l),
                      backgroundColor: AppColors.level(l)
                          .withValues(alpha: 0.12),
                      selected: filter.level == l,
                      onSelected: (on) => onChanged(
                        WordFilter(
                          level: on ? l : '',
                          category: filter.category,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (categories.isNotEmpty)
          PopupMenuButton<String>(
            tooltip: 'Kategori',
            initialValue: filter.category,
            onSelected: (c) =>
                onChanged(WordFilter(level: filter.level, category: c)),
            itemBuilder: (_) => [
              const PopupMenuItem(value: '', child: Text('Tüm kategoriler')),
              for (final c in categories)
                PopupMenuItem(value: c, child: Text(c)),
            ],
            child: Chip(
              avatar: const Icon(Icons.category_outlined, size: 18),
              label: Text(
                filter.category.isEmpty ? 'Kategori' : filter.category,
              ),
            ),
          ),
      ],
    );
  }
}
