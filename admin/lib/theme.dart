import 'package:material_ui/material_ui.dart';

/// Panelin açık ve koyu temaları.
ThemeData buildTheme(Brightness brightness) {
  final scheme = ColorScheme.fromSeed(
    seedColor: Colors.indigo,
    brightness: brightness,
  );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surfaceContainerLow,
    cardTheme: CardThemeData(
      elevation: 0,
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      margin: EdgeInsets.zero,
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
      isDense: true,
    ),
    dataTableTheme: DataTableThemeData(
      headingTextStyle: TextStyle(
        fontWeight: FontWeight.w600,
        color: scheme.onSurfaceVariant,
      ),
    ),
  );
}

/// Grafik renkleri. Tek serili grafiklerde kategorik palet 1. yuva (mavi);
/// koyu temada koyu yüzey için doğrulanmış adım kullanılır.
class ChartColors {
  const ChartColors._(this.series, this.grid, this.axisText);

  factory ChartColors.of(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return ChartColors._(
      dark ? const Color(0xFF338CED) : const Color(0xFF257DE0),
      theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
      theme.colorScheme.onSurfaceVariant,
    );
  }

  final Color series;
  final Color grid;
  final Color axisText;
}

/// Başarı oranı için durum rengi ve etiketi (renk tek başına anlam taşımaz;
/// yanında her zaman yüzde metni bulunur).
({Color color, String label}) ratioStatus(double ratio) {
  if (ratio >= 0.7) return (color: const Color(0xFF0AAC23), label: 'İyi');
  if (ratio >= 0.4) return (color: const Color(0xFFF18A59), label: 'Orta');
  return (color: const Color(0xFFDC3C3D), label: 'Zayıf');
}

String percent(double? ratio) =>
    ratio == null ? '—' : '%${(ratio * 100).round()}';

String formatDateTime(DateTime? d) {
  if (d == null) return '—';
  final l = d.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(l.day)}.${two(l.month)}.${l.year} ${two(l.hour)}:${two(l.minute)}';
}

const trMonths = [
  'Oca',
  'Şub',
  'Mar',
  'Nis',
  'May',
  'Haz',
  'Tem',
  'Ağu',
  'Eyl',
  'Eki',
  'Kas',
  'Ara',
];

String formatDay(DateTime d) => '${d.day} ${trMonths[d.month - 1]}';
