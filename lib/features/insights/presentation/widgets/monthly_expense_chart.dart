import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_card.dart';
import '../../domain/analytics_aggregator.dart';

/// Paginated viewport keeps month labels legible and retains every bucket.
class MonthlyExpenseChart extends StatefulWidget {
  const MonthlyExpenseChart({super.key, required this.months});
  final List<AnalyticsMonth> months;

  @override
  State<MonthlyExpenseChart> createState() => _MonthlyExpenseChartState();
}

class _MonthlyExpenseChartState extends State<MonthlyExpenseChart> {
  int _offset = 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final months = widget.months;
    final maxExpense = months.fold<double>(
      0,
      (max, month) => math.max(max, month.metrics.expenses.combinedExpense),
    );
    // Axis sizing only; amounts and categories are provided by the report.
    final step = maxExpense == 0
        ? 1.0
        : math
              .pow(10, (math.log(maxExpense / 3) / math.ln10).floor())
              .toDouble();
    final interval = maxExpense == 0
        ? 1.0
        : (maxExpense / 3 / step).ceil() * step;
    final upper = interval * 3;
    final labelStyle = AppTypography.tabular(theme.textTheme.labelSmall!);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Pengeluaran bulanan', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.lg,
            children: [
              _legend(context, AppColors.primary, 'BBM'),
              _legend(context, AppColors.warning, 'Servis'),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (months.isEmpty)
            Text(
              'Belum ada bulan untuk ditampilkan.',
              style: theme.textTheme.bodyMedium,
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final scale = MediaQuery.textScalerOf(context).scale(11) / 11;
                final axisWidth = 68.0 * scale;
                final capacity = math.max(
                  1,
                  ((constraints.maxWidth - axisWidth) / (68 * scale)).floor(),
                );
                final start = math.min(
                  _offset,
                  math.max(0, months.length - capacity),
                );
                final end = math.min(months.length, start + capacity);
                final visible = months.sublist(start, end);
                String describe(AnalyticsMonth month) {
                  final e = month.metrics.expenses;
                  return '${AppFormatters.formatMonthYear(month.window.start)}: BBM ${AppFormatters.formatIdr(e.totalFuelExpense)}, Servis ${AppFormatters.formatIdr(e.totalServiceExpense)}, Total ${AppFormatters.formatIdr(e.combinedExpense)}';
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      label: visible.map(describe).join('. '),
                      child: SizedBox(
                        height: 220 + 28 * scale,
                        child: BarChart(
                          BarChartData(
                            minY: 0,
                            maxY: upper,
                            alignment: BarChartAlignment.spaceAround,
                            borderData: FlBorderData(show: false),
                            gridData: FlGridData(
                              show: true,
                              drawVerticalLine: false,
                              horizontalInterval: interval,
                              getDrawingHorizontalLine: (_) => FlLine(
                                color: theme.colorScheme.outline,
                                strokeWidth: 1,
                              ),
                            ),
                            titlesData: FlTitlesData(
                              topTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                              rightTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                              leftTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  reservedSize: axisWidth,
                                  interval: interval,
                                  getTitlesWidget: (value, meta) => Text(
                                    NumberFormat.compactCurrency(
                                      locale: 'id_ID',
                                      symbol: 'Rp',
                                      decimalDigits: 1,
                                    ).format(value),
                                    style: labelStyle,
                                    maxLines: 1,
                                  ),
                                ),
                              ),
                              bottomTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  reservedSize: 36 * scale,
                                  getTitlesWidget: (value, meta) {
                                    final i = value.toInt();
                                    if (i < 0 || i >= visible.length) {
                                      return const SizedBox.shrink();
                                    }
                                    final date = visible[i].window.start;
                                    return Padding(
                                      padding: const EdgeInsets.only(
                                        top: AppSpacing.xs,
                                      ),
                                      child: Text(
                                        '${DateFormat.MMM('id_ID').format(date)}\n${date.year}',
                                        textAlign: TextAlign.center,
                                        style: labelStyle,
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                            barGroups: [
                              for (final (i, month) in visible.indexed)
                                BarChartGroupData(
                                  x: i,
                                  barRods: [
                                    BarChartRodData(
                                      width: 24,
                                      toY: month
                                          .metrics
                                          .expenses
                                          .combinedExpense,
                                      borderRadius: BorderRadius.zero,
                                      rodStackItems: [
                                        BarChartRodStackItem(
                                          0,
                                          month
                                              .metrics
                                              .expenses
                                              .totalFuelExpense,
                                          AppColors.primary,
                                        ),
                                        BarChartRodStackItem(
                                          month
                                              .metrics
                                              .expenses
                                              .totalFuelExpense,
                                          month
                                              .metrics
                                              .expenses
                                              .combinedExpense,
                                          AppColors.warning,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                            ],
                            barTouchData: BarTouchData(
                              touchTooltipData: BarTouchTooltipData(
                                fitInsideHorizontally: true,
                                fitInsideVertically: true,
                                getTooltipColor: (_) =>
                                    theme.colorScheme.inverseSurface,
                                getTooltipItem: (group, groupIndex, rod, rodIndex) {
                                  final m = visible[groupIndex];
                                  final e = m.metrics.expenses;
                                  return BarTooltipItem(
                                    '${AppFormatters.formatMonthYear(m.window.start)}\nBBM ${AppFormatters.formatIdr(e.totalFuelExpense)}\nServis ${AppFormatters.formatIdr(e.totalServiceExpense)}\nTotal ${AppFormatters.formatIdr(e.combinedExpense)}',
                                    AppTypography.tabular(
                                      theme.textTheme.labelSmall!.copyWith(
                                        color:
                                            theme.colorScheme.onInverseSurface,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                          duration: Duration.zero,
                        ),
                      ),
                    ),
                    if (maxExpense == 0)
                      Text(
                        'Tidak ada pengeluaran pada periode ini.',
                        style: theme.textTheme.bodyMedium,
                      ),
                    if (months.length > capacity)
                      Row(
                        children: [
                          IconButton(
                            tooltip: 'Bulan sebelumnya',
                            onPressed: start == 0
                                ? null
                                : () => setState(
                                    () =>
                                        _offset = math.max(0, start - capacity),
                                  ),
                            icon: const Icon(LucideIcons.chevronLeft),
                          ),
                          Expanded(
                            child: Text(
                              '${start + 1}–$end dari ${months.length} bulan',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Bulan berikutnya',
                            onPressed: end == months.length
                                ? null
                                : () => setState(() => _offset = end),
                            icon: const Icon(LucideIcons.chevronRight),
                          ),
                        ],
                      ),
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: const Text('Rincian nominal grafik'),
                      children: [
                        for (final month in visible)
                          Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.sm,
                            ),
                            child: Text(describe(month), style: labelStyle),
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

  Widget _legend(BuildContext context, Color color, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(width: 10, height: 10, color: color),
      const SizedBox(width: AppSpacing.xs),
      Text(label, style: Theme.of(context).textTheme.bodyMedium),
    ],
  );
}
