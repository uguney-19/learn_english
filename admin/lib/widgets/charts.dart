import 'package:fl_chart/fl_chart.dart';
import 'package:learn_core/learn_core.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Ortak eksen yazısı stili.
TextStyle _axisStyle(BuildContext context) =>
    TextStyle(fontSize: 11, color: ChartColors.of(context).axisText);

FlGridData _grid(ChartColors c) => FlGridData(
  drawVerticalLine: false,
  getDrawingHorizontalLine: (_) => FlLine(color: c.grid, strokeWidth: 1),
);

BarTouchTooltipData _barTooltip(
  BuildContext context,
  String Function(int index, double value) label,
) {
  final scheme = Theme.of(context).colorScheme;
  return BarTouchTooltipData(
    getTooltipColor: (_) => scheme.inverseSurface,
    tooltipBorderRadius: BorderRadius.circular(6),
    getTooltipItem: (group, _, rod, _) => BarTooltipItem(
      label(group.x, rod.toY),
      TextStyle(color: scheme.onInverseSurface, fontSize: 12),
    ),
  );
}

/// Son günlerde günlük çözülen quiz sayısı (dikey çubuk).
class DailyQuizChart extends StatelessWidget {
  const DailyQuizChart({super.key, required this.days});

  final List<DayStat> days;

  @override
  Widget build(BuildContext context) {
    final c = ChartColors.of(context);
    final maxY = days.fold<int>(0, (m, d) => d.quizCount > m ? d.quizCount : m);
    final top = maxY < 4 ? 4.0 : (maxY * 1.2).ceilToDouble();

    return SizedBox(
      height: 220,
      child: BarChart(
        BarChartData(
          maxY: top,
          minY: 0,
          gridData: _grid(c),
          borderData: FlBorderData(show: false),
          barTouchData: BarTouchData(
            touchTooltipData: _barTooltip(
              context,
              (i, v) => '${formatDay(days[i].day)}\n${v.toInt()} quiz',
            ),
          ),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 32,
                interval: top <= 8 ? 1 : (top / 4).ceilToDouble(),
                getTitlesWidget: (v, meta) => v == meta.max
                    ? const SizedBox.shrink()
                    : Text('${v.toInt()}', style: _axisStyle(context)),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 24,
                getTitlesWidget: (v, _) {
                  final i = v.toInt();
                  // Kalabalık olmasın: ilk, son ve iki günde bir.
                  if (i < 0 || i >= days.length) return const SizedBox.shrink();
                  if (i != days.length - 1 && (days.length - 1 - i).isOdd) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      formatDay(days[i].day),
                      style: _axisStyle(context),
                    ),
                  );
                },
              ),
            ),
          ),
          barGroups: [
            for (var i = 0; i < days.length; i++)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: days[i].quizCount.toDouble(),
                    color: c.series,
                    width: 14,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(4),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Günlük ortalama başarı yüzdesi (çizgi). Quiz olmayan günler boşluk bırakır.
class DailySuccessChart extends StatelessWidget {
  const DailySuccessChart({super.key, required this.days});

  final List<DayStat> days;

  @override
  Widget build(BuildContext context) {
    final c = ChartColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final spots = [
      for (var i = 0; i < days.length; i++)
        days[i].averageRatio == null
            ? FlSpot.nullSpot
            : FlSpot(i.toDouble(), days[i].averageRatio! * 100),
    ];

    return SizedBox(
      height: 220,
      child: LineChart(
        LineChartData(
          minY: 0,
          maxY: 100,
          minX: 0,
          maxX: (days.length - 1).toDouble(),
          gridData: _grid(c),
          borderData: FlBorderData(show: false),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => scheme.inverseSurface,
              tooltipBorderRadius: BorderRadius.circular(6),
              getTooltipItems: (touched) => [
                for (final s in touched)
                  LineTooltipItem(
                    '${formatDay(days[s.x.toInt()].day)}\n%${s.y.round()} başarı',
                    TextStyle(color: scheme.onInverseSurface, fontSize: 12),
                  ),
              ],
            ),
          ),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 40,
                interval: 25,
                getTitlesWidget: (v, _) =>
                    Text('%${v.toInt()}', style: _axisStyle(context)),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 24,
                interval: 1,
                getTitlesWidget: (v, _) {
                  final i = v.toInt();
                  if (v != i || i < 0 || i >= days.length) {
                    return const SizedBox.shrink();
                  }
                  if (i != days.length - 1 && (days.length - 1 - i).isOdd) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      formatDay(days[i].day),
                      style: _axisStyle(context),
                    ),
                  );
                },
              ),
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              color: c.series,
              barWidth: 2,
              isCurved: false,
              dotData: FlDotData(
                getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                  radius: 4,
                  color: c.series,
                  strokeWidth: 2,
                  strokeColor: scheme.surface,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Yatay çubuklarla etiketli sayılar (ör. en çok yanlış yapılan kelimeler,
/// seviyeye göre kelime sayısı). Etiket ve değer metin olarak yazılır.
class HorizontalBars extends StatelessWidget {
  const HorizontalBars({super.key, required this.items, this.valueSuffix = ''});

  final List<({String label, int value})> items;
  final String valueSuffix;

  @override
  Widget build(BuildContext context) {
    final c = ChartColors.of(context);
    final text = Theme.of(context).textTheme;
    final maxValue = items.fold<int>(1, (m, e) => e.value > m ? e.value : m);

    return Column(
      children: [
        for (final e in items)
          Tooltip(
            message: '${e.label}: ${e.value}$valueSuffix',
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  SizedBox(
                    width: 110,
                    child: Text(
                      e.label,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodyMedium,
                    ),
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, box) => Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          height: 14,
                          width: e.value == 0
                              ? 0
                              : (box.maxWidth * e.value / maxValue).clamp(
                                  4.0,
                                  box.maxWidth,
                                ),
                          decoration: BoxDecoration(
                            color: c.series,
                            borderRadius: const BorderRadius.horizontal(
                              right: Radius.circular(4),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 36,
                    child: Text(
                      '${e.value}',
                      textAlign: TextAlign.right,
                      style: text.bodyMedium?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
