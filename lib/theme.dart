import 'package:material_ui/material_ui.dart';

/// Öğrenci uygulamasının renkleri: canlı, çocuk dostu; her seviyenin kendi rengi.
abstract final class AppColors {
  static const violet = Color(0xFF6D4AFF);
  static const pink = Color(0xFFFF4D8D);
  static const orange = Color(0xFFFF9F1C);
  static const teal = Color(0xFF14B8A6);
  static const sky = Color(0xFF0EA5E9);
  static const green = Color(0xFF22C55E);

  /// Ana geçiş (başlıklar, giriş ekranı).
  static const brand = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [violet, pink],
  );

  static const sunrise = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [orange, pink],
  );

  static const ocean = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [sky, violet],
  );

  /// A1 yeşil → C2 pembe.
  static const levelColors = {
    'A1': green,
    'A2': teal,
    'B1': sky,
    'B2': Color(0xFF6366F1),
    'C1': Color(0xFFA855F7),
    'C2': Color(0xFFEC4899),
  };

  static Color level(String level) => levelColors[level] ?? violet;

  /// Seviyenin renginden koyusuna geçiş (kelime kartı, quiz kartları).
  static LinearGradient levelGradient(String level) {
    final c = AppColors.level(level);
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [c, Color.lerp(c, const Color(0xFF1E1B4B), 0.35)!],
    );
  }

  /// Başarı oranına göre renk.
  static Color score(double ratio) => ratio >= 0.7
      ? green
      : ratio >= 0.4
      ? orange
      : const Color(0xFFEF4444);
}

ThemeData buildStudentTheme(Brightness brightness) {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.violet,
    brightness: brightness,
    primary: brightness == Brightness.light ? AppColors.violet : null,
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(20));
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: brightness == Brightness.light
        ? const Color(0xFFF7F5FF)
        : scheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w800,
        color: scheme.onSurface,
      ),
    ),
    cardTheme: CardThemeData(elevation: 0, shape: shape),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: const StadiumBorder(),
      side: BorderSide.none,
      backgroundColor: scheme.surfaceContainerHighest,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      indicatorColor: AppColors.violet.withValues(alpha: 0.18),
      labelTextStyle: const WidgetStatePropertyAll(
        TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      linearTrackColor: scheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(8),
    ),
  );
}

/// Renkli geçişli, yuvarlak köşeli kutu.
class GradientBox extends StatelessWidget {
  const GradientBox({
    super.key,
    required this.gradient,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.radius = 24,
  });

  final Gradient gradient;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: gradient,
      borderRadius: BorderRadius.circular(radius),
      boxShadow: [
        BoxShadow(
          color: gradient.colors.first.withValues(alpha: 0.30),
          blurRadius: 18,
          offset: const Offset(0, 8),
        ),
      ],
    ),
    child: Padding(padding: padding, child: child),
  );
}

/// Seviyenin renginde küçük rozet ("A1").
class LevelBadge extends StatelessWidget {
  const LevelBadge(this.level, {super.key, this.onDark = false});

  final String level;

  /// Renkli zemin üstündeyse beyaz.
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.level(level);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: onDark ? Colors.white.withValues(alpha: 0.22) : c,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        level,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w800,
          fontSize: 12,
        ),
      ),
    );
  }
}
