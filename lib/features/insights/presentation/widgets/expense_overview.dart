import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_card.dart';
import '../../domain/analytics_summary.dart';
import 'analytics_period_sheet.dart';

String _percent(double? value) => value == null
    ? '—'
    : '${AppFormatters.formatDecimalInput(double.parse(value.toStringAsFixed(2)))}%';

class ExpenseHeroCard extends StatelessWidget {
  const ExpenseHeroCard({super.key, required this.summary});
  final AnalyticsSummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final e = summary.metrics.expenses;
    final fuelFlex = ((summary.fuelShare ?? 0) * 100).round();
    final serviceFlex = ((summary.serviceShare ?? 0) * 100).round();
    return AppCard(
      backgroundColor: AppColors.deepForest,
      borderColor: AppColors.deepForest,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Total pengeluaran',
            style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.mint),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            AppFormatters.formatIdr(e.combinedExpense),
            key: const ValueKey('analytics_total'),
            style: AppTypography.tabular(
              theme.textTheme.displayLarge!.copyWith(color: Colors.white),
            ),
          ),
          Text(
            '${AppFormatters.formatInteger(e.totalCount)} transaksi',
            style: AppTypography.tabular(
              theme.textTheme.bodyMedium!.copyWith(color: AppColors.mint),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.full),
            child: SizedBox(
              height: 8,
              child: Row(
                children: [
                  if (fuelFlex > 0)
                    Expanded(
                      flex: fuelFlex,
                      child: Container(color: AppColors.primary),
                    ),
                  if (serviceFlex > 0)
                    Expanded(
                      flex: serviceFlex,
                      child: Container(color: AppColors.warning),
                    ),
                  if (fuelFlex == 0 && serviceFlex == 0)
                    Expanded(child: Container(color: Colors.white24)),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _ExpenseLine(
            label: 'BBM',
            amount: e.totalFuelExpense,
            share: summary.fuelShare,
            color: AppColors.primary,
          ),
          const SizedBox(height: AppSpacing.sm),
          _ExpenseLine(
            label: 'Servis',
            amount: e.totalServiceExpense,
            share: summary.serviceShare,
            color: AppColors.warning,
          ),
          if (e.combinedExpense == 0) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Distribusi belum dapat dihitung (total Rp0).',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.mint,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ExpenseLine extends StatelessWidget {
  const _ExpenseLine({
    required this.label,
    required this.amount,
    required this.share,
    required this.color,
  });
  final String label;
  final double amount;
  final double? share;
  final Color color;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(
          label,
          style: theme.textTheme.bodyMedium?.copyWith(color: Colors.white),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            AppFormatters.formatIdr(amount),
            textAlign: TextAlign.end,
            style: AppTypography.tabular(
              theme.textTheme.titleMedium!.copyWith(color: Colors.white),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(
          _percent(share),
          style: AppTypography.tabular(
            theme.textTheme.bodyMedium!.copyWith(color: AppColors.mint),
          ),
        ),
      ],
    );
  }
}

class ExpenseComparisonCard extends StatelessWidget {
  const ExpenseComparisonCard({super.key, required this.comparison});
  final PeriodComparison? comparison;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = comparison;
    final change = c?.compare((m) => m.expenses.combinedExpense);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Perbandingan periode', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          if (c == null || change == null)
            const Text('Tidak ada periode pembanding yang sesuai.')
          else ...[
            Text(
              'Periode saat ini: ${analyticsWindowLabel(c.windows.current)}',
              style: theme.textTheme.bodyMedium,
            ),
            Text(
              AppFormatters.formatIdr(c.current.expenses.combinedExpense),
              style: AppTypography.tabular(theme.textTheme.titleMedium!),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Pembanding: ${analyticsWindowLabel(c.windows.previous)}',
              style: theme.textTheme.bodyMedium,
            ),
            Text(
              AppFormatters.formatIdr(c.previous.expenses.combinedExpense),
              style: AppTypography.tabular(theme.textTheme.titleMedium!),
            ),
            const Divider(height: AppSpacing.xl),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(switch (change.direction) {
                  ChangeDirection.increase => LucideIcons.arrowUpRight,
                  ChangeDirection.decrease => LucideIcons.arrowDownRight,
                  ChangeDirection.unchanged => LucideIcons.minus,
                }, size: 20),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    '${switch (change.direction) {
                      ChangeDirection.increase => 'Naik',
                      ChangeDirection.decrease => 'Turun',
                      ChangeDirection.unchanged => 'Tetap',
                    }} ${AppFormatters.formatIdr(change.difference.abs())}${change.percentage == null ? '' : ' (${_percent(change.percentage!.abs())})'}',
                    style: AppTypography.tabular(theme.textTheme.titleMedium!),
                  ),
                ),
              ],
            ),
            if (change.percentage == null)
              Text(
                'Persentase tidak tersedia karena pengeluaran pembanding Rp0.',
                style: theme.textTheme.bodyMedium,
              ),
          ],
        ],
      ),
    );
  }
}

class ExpenseStatistics extends StatelessWidget {
  const ExpenseStatistics({super.key, required this.summary});
  final AnalyticsSummary summary;
  @override
  Widget build(BuildContext context) {
    final m = summary.metrics;
    final e = m.expenses;
    final rows = [
      (
        'Pengisian BBM',
        AppFormatters.formatInteger(e.fuelCount),
        LucideIcons.fuel,
      ),
      (
        'Servis',
        AppFormatters.formatInteger(e.serviceCount),
        LucideIcons.wrench,
      ),
      (
        'Volume BBM',
        AppFormatters.formatVolumePrecise(m.purchasedLiters),
        LucideIcons.droplet,
      ),
      (
        'Rata-rata biaya servis',
        summary.averageServiceExpense == null
            ? '—'
            : AppFormatters.formatIdr(summary.averageServiceExpense!),
        LucideIcons.wallet,
      ),
    ];
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Statistik transaksi', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.md),
          for (final (index, row) in rows.indexed) ...[
            if (index > 0) const Divider(height: AppSpacing.lg),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  row.$3,
                  size: 18,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(row.$1, style: theme.textTheme.bodyMedium),
                ),
                const SizedBox(width: AppSpacing.sm),
                Flexible(
                  child: Text(
                    row.$2,
                    textAlign: TextAlign.end,
                    style: AppTypography.tabular(theme.textTheme.titleMedium!),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
