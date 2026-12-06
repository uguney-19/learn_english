import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'package:learn_core/learn_core.dart';

import '../theme.dart';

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
    final text = Theme.of(context).textTheme;
    const white = Colors.white;

    return DecoratedBox(
      decoration: BoxDecoration(
        // Ön yüz seviyenin renginde, arka yüz sıcak turuncu-pembe.
        gradient: isBack
            ? AppColors.sunrise
            : AppColors.levelGradient(word.level),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: (isBack ? AppColors.pink : AppColors.level(word.level))
                .withValues(alpha: 0.35),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: SizedBox.expand(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Row(
                children: [
                  if (word.level.isNotEmpty)
                    LevelBadge(word.level, onDark: true),
                  const Spacer(),
                  if (word.category.isNotEmpty)
                    Text(
                      word.category,
                      style: text.labelLarge?.copyWith(
                        color: white.withValues(alpha: 0.9),
                      ),
                    ),
                ],
              ),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      isBack ? word.turkish : word.english,
                      textAlign: TextAlign.center,
                      style: text.displaySmall?.copyWith(
                        color: white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (isBack && word.example.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Text(
                        '“${word.example}”',
                        textAlign: TextAlign.center,
                        style: text.titleMedium?.copyWith(
                          color: white,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.touch_app_rounded,
                    size: 18,
                    color: white.withValues(alpha: 0.8),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    isBack
                        ? 'İngilizcesi için dokun'
                        : 'Anlamını görmek için dokun',
                    style: text.bodyMedium?.copyWith(
                      color: white.withValues(alpha: 0.85),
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
