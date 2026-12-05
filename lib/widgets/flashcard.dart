import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'package:learn_core/learn_core.dart';

/// Dokununca dönen kelime kartı: ön yüzde İngilizce, arka yüzde Türkçe anlam ve örnek cümle.
class Flashcard extends StatelessWidget {
  const Flashcard({
    super.key,
    required this.word,
    required this.showBack,
    required this.onTap,
  });

  final Word word;
  final bool showBack;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: showBack ? pi : 0),
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
        builder: (context, angle, _) {
          final isBack = angle > pi / 2;
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.001)
              ..rotateY(angle),
            child: isBack
                ? Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.rotationY(pi),
                    child: _CardFace.back(word: word),
                  )
                : _CardFace.front(word: word),
          );
        },
      ),
    );
  }
}

class _CardFace extends StatelessWidget {
  const _CardFace.front({required this.word}) : isBack = false;
  const _CardFace.back({required this.word}) : isBack = true;

  final Word word;
  final bool isBack;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final background = isBack
        ? scheme.secondaryContainer
        : scheme.primaryContainer;
    final foreground = isBack
        ? scheme.onSecondaryContainer
        : scheme.onPrimaryContainer;

    return Card(
      color: background,
      elevation: 2,
      child: SizedBox.expand(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                isBack ? word.turkish : word.english,
                textAlign: TextAlign.center,
                style: text.displaySmall?.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 16),
              if (isBack)
                Text(
                  word.example,
                  textAlign: TextAlign.center,
                  style: text.titleMedium?.copyWith(
                    color: foreground,
                    fontStyle: FontStyle.italic,
                  ),
                )
              else ...[
                if (word.level.isNotEmpty || word.category.isNotEmpty) ...[
                  Text(
                    [
                      word.level,
                      word.category,
                    ].where((s) => s.isNotEmpty).join(' · '),
                    style: text.labelLarge?.copyWith(color: foreground),
                  ),
                  const SizedBox(height: 8),
                ],
                Text(
                  'Anlamını görmek için dokun',
                  style: text.bodyMedium?.copyWith(
                    color: foreground.withValues(alpha: 0.7),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
