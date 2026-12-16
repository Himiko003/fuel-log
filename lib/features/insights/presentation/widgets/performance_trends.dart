import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/metric_tile.dart';
import '../../../activity/domain/vehicle_history.dart';
import '../../domain/analytics_aggregator.dart';

enum TrendMetric {
  efficiency(
    'Tren Efisiensi BBM',
    'Efisiensi rata-rata',
    'Efisiensi BBM belum tersedia.',
    'Perhitungan membutuhkan dua pengisian tangki penuh dengan jarak tempuh yang valid. BBM yang dibeli di antaranya ikut dihitung.',
  ),
  price(
    'Tren Harga BBM',
    'Harga BBM rata-rata',
    'Harga BBM belum tersedia.',
    'Harga per liter dihitung dari total biaya dan volume seluruh pengisian yang tercatat.',
  ),
  distance(
    'Jarak Tempuh',
    'Jarak tercatat',
    'Jarak tercatat belum tersedia.',
    'Jarak mengikuti perubahan odometer pada catatan BBM dan servis.',
  ),
  cost(
    'Biaya BBM per Kilometer',
    'Biaya BBM per kilometer',
    'Biaya per kilometer belum tersedia.',
    'Biaya BBM dan jarak diambil dari interval tangki penuh yang sama.',
  );

  const TrendMetric(this.title, this.label, this.empty, this.description);
  final String title, label, empty, description;
  double? read(PeriodMetrics m) => switch (this) {
    efficiency => m.kmPerLiter,
    price => m.averagePricePerLiter,
    distance => m.recordedDistanceKm?.toDouble(),
    cost => m.fuelCostPerKm,
  };
  String format(double? value) {
    if (value == null || !value.isFinite) return '-';
    return switch (this) {
      efficiency => AppFormatters.formatEfficiency(value),
      price => '${AppFormatters.formatCurrencyCompact(value)}/L',
      distance => AppFormatters.formatOdometer(value.round()),
      cost => AppFormatters.formatCostPerKm(value),
    };
  }
}

class PerformanceSummary extends StatelessWidget {
  const PerformanceSummary({super.key, required this.report});
  final AnalyticsReport report;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('Performa Kendaraan', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: AppSpacing.md),
      LayoutBuilder(
        builder: (context, box) {
          final double width = box.maxWidth;
          final two = width >= MediaQuery.textScalerOf(context).scale(400);
          return Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final metric in [
                TrendMetric.efficiency,
                TrendMetric.cost,
                TrendMetric.distance,
                TrendMetric.price,
              ])
                SizedBox(
                  width: two ? (width - AppSpacing.sm) / 2 : width,
                  child: MetricTile(
                    label: metric.label,
                    value: metric.format(metric.read(report.summary.metrics)),
                  ),
                ),
            ],
          );
        },
      ),
    ],
  );
}

class PerformanceTrend extends StatefulWidget {
  const PerformanceTrend({
    super.key,
    required this.metric,
    required this.report,
  });
  final TrendMetric metric;
  final AnalyticsReport report;
  @override
  State<PerformanceTrend> createState() => _PerformanceTrendState();
}

class _PerformanceTrendState extends State<PerformanceTrend> {
  int offset = 0;
  @override
  Widget build(BuildContext context) {
    final metric = widget.metric;
    final report = widget.report;
    final theme = Theme.of(context);
    final change = report.comparison?.compare(metric.read)?.percentage;
    final months = report.months;
    final ceiling = months.fold<double>(0, (highest, month) {
      final y = metric.read(month.metrics);
      return y != null && y.isFinite ? math.max(highest, y) : highest;
    });
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(metric.title, style: theme.textTheme.titleMedium),
          Text(metric.description, style: theme.textTheme.bodySmall),
          if (change != null)
            Text(
              '${change > 0 ? '+' : ''}${AppFormatters.formatDecimalInput(change)}% dibanding periode pembanding',
              style: AppTypography.tabular(theme.textTheme.bodySmall!),
            ),
          const SizedBox(height: AppSpacing.md),
          if (metric.read(report.summary.metrics) == null)
            Text(metric.empty)
          else
            LayoutBuilder(
              builder: (context, box) {
                final capacity =
                    (box.maxWidth / MediaQuery.textScalerOf(context).scale(84))
                        .floor()
                        .clamp(1, 8);
                final start = math.min<int>(
                  offset,
                  math.max(0, months.length - capacity),
                );
                final visible = months.skip(start).take(capacity).toList();
                final values = [
                  for (final m in visible) metric.read(m.metrics),
                ];
                final maxY = math.max(1.0, ceiling);
                final color = theme.colorScheme.primary;
                final style = AppTypography.tabular(
                  theme.textTheme.labelSmall!,
                );
                String detail(int i) =>
                    '${AppFormatters.formatMonthYear(visible[i].window.start)}\n${metric.format(values[i])}';
                const hidden = AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                );
                final titles = FlTitlesData(
                  leftTitles: hidden,
                  rightTitles: hidden,
                  topTitles: hidden,
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: 1,
                      reservedSize: MediaQuery.textScalerOf(context).scale(26),
                      getTitlesWidget: (x, meta) {
                        final i = x.toInt();
                        if (x != i || i < 0 || i >= visible.length) {
                          return const SizedBox.shrink();
                        }
                        return SideTitleWidget(
                          meta: meta,
                          fitInside: SideTitleFitInsideData.fromTitleMeta(meta),
                          child: Text(
                            DateFormat(
                              'MM/yy',
                              'id_ID',
                            ).format(visible[i].window.start),
                            style: style,
                          ),
                        );
                      },
                    ),
                  ),
                );
                final border = FlBorderData(show: false);
                final grid = FlGridData(
                  drawVerticalLine: false,
                  horizontalInterval: maxY / 2,
                );
                final key = ValueKey('plot-${metric.title}');
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (values.any((v) => v != null && v.isFinite))
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: AppSpacing.sm,
                        ),
                        child: SizedBox(
                          height: 152,
                          child: ExcludeSemantics(
                            child: metric == TrendMetric.distance
                                ? BarChart(
                                    BarChartData(
                                      minY: 0,
                                      maxY: maxY,
                                      titlesData: titles,
                                      borderData: border,
                                      gridData: grid,
                                      barGroups: [
                                        for (final (i, v) in values.indexed)
                                          BarChartGroupData(
                                            x: i,
                                            barRods: [
                                              if (v != null)
                                                BarChartRodData(
                                                  toY: v,
                                                  width: 16,
                                                  color: color,
                                                ),
                                            ],
                                          ),
                                      ],
                                      barTouchData: BarTouchData(
                                        touchTooltipData: BarTouchTooltipData(
                                          fitInsideHorizontally: true,
                                          fitInsideVertically: true,
                                          getTooltipItem:
                                              (group, _, rod, index) =>
                                                  BarTooltipItem(
                                                    detail(group.x),
                                                    style.copyWith(
                                                      color: Colors.white,
                                                    ),
                                                  ),
                                        ),
                                      ),
                                    ),
                                    key: key,
                                    duration: Duration.zero,
                                  )
                                : LineChart(
                                    LineChartData(
                                      minX: -0.5,
                                      maxX: values.length - 0.5,
                                      minY: 0,
                                      maxY: maxY,
                                      titlesData: titles,
                                      borderData: border,
                                      gridData: grid,
                                      lineBarsData: [
                                        LineChartBarData(
                                          color: color,
                                          barWidth: 2,
                                          dotData: FlDotData(
                                            getDotPainter:
                                                (spot, percent, bar, index) =>
                                                    FlDotCirclePainter(
                                                      radius: 3,
                                                      color: color,
                                                      strokeWidth: 0,
                                                    ),
                                          ),
                                          spots: [
                                            for (final (i, v) in values.indexed)
                                              if (v != null && v.isFinite)
                                                FlSpot(i.toDouble(), v)
                                              else
                                                FlSpot.nullSpot,
                                          ],
                                        ),
                                      ],
                                      lineTouchData: LineTouchData(
                                        touchTooltipData: LineTouchTooltipData(
                                          fitInsideHorizontally: true,
                                          fitInsideVertically: true,
                                          getTooltipItems: (spots) => [
                                            for (final s in spots)
                                              LineTooltipItem(
                                                detail(s.x.toInt()),
                                                style.copyWith(
                                                  color: Colors.white,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    key: key,
                                    duration: Duration.zero,
                                  ),
                          ),
                        ),
                      ),
                    for (final (i, m) in visible.indexed)
                      Text(
                        '${AppFormatters.formatMonthYear(m.window.start)} · ${values[i] == null ? 'Belum tersedia' : metric.format(values[i])}',
                        style: style,
                      ),
                    if (months.length > capacity)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          IconButton(
                            tooltip: 'Periode sebelumnya',
                            onPressed: start == 0
                                ? null
                                : () => setState(
                                    () =>
                                        offset = math.max(0, start - capacity),
                                  ),
                            icon: const Icon(LucideIcons.chevronLeft),
                          ),
                          Flexible(
                            child: Text(
                              '${start + 1}–${start + visible.length} / ${months.length}',
                              style: style,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Periode berikutnya',
                            onPressed: start + capacity >= months.length
                                ? null
                                : () =>
                                      setState(() => offset = start + capacity),
                            icon: const Icon(LucideIcons.chevronRight),
                          ),
                        ],
                      ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}
