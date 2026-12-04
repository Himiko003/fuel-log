import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_card.dart';

/// Displays monthly fuel + service expenses with a month selector and segmented bar.
class MonthlyExpenseCard extends StatelessWidget {
  const MonthlyExpenseCard({
    super.key,
    required this.selectedMonth,
    required this.fuelExpense,
    required this.serviceExpense,
    required this.totalExpense,
    required this.onPreviousMonth,
    required this.onNextMonth,
    this.canGoNext = true,
  });

  final DateTime selectedMonth;
  final double fuelExpense;
  final double serviceExpense;
  final double totalExpense;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final bool canGoNext;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasExpenses = totalExpense > 0;
    final fuelFlex = hasExpenses
        ? ((fuelExpense / totalExpense) * 1000).round()
        : 0;
    final serviceFlex = hasExpenses
        ? ((serviceExpense / totalExpense) * 1000).round()
        : 0;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pengeluaran Bulanan',
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      AppFormatters.formatMonthYear(selectedMonth),
                      style: theme.textTheme.titleMedium,
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onPreviousMonth,
                icon: const Icon(LucideIcons.chevronLeft, size: 18),
                tooltip: 'Bulan sebelumnya',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              ),
              IconButton(
                onPressed: canGoNext ? onNextMonth : null,
                icon: const Icon(LucideIcons.chevronRight, size: 18),
                tooltip: 'Bulan berikutnya',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            AppFormatters.formatCurrencyCompact(totalExpense),
            style: AppTypography.tabular(theme.textTheme.displayLarge!),
          ),
          const SizedBox(height: AppSpacing.md),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.full),
            child: SizedBox(
              height: 8,
              child: hasExpenses
                  ? Row(
                      children: [
                        if (fuelFlex > 0)
                          Expanded(
                            flex: fuelFlex,
                            child: Container(color: AppColors.primary),
                          ),
                        if (fuelFlex > 0 && serviceFlex > 0)
                          const SizedBox(width: 2),
                        if (serviceFlex > 0)
                          Expanded(
                            flex: serviceFlex,
                            child: Container(color: AppColors.warning),
                          ),
                      ],
                    )
                  : Container(color: theme.colorScheme.surfaceContainerHighest),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: _ExpenseLegendItem(
                  color: AppColors.primary,
                  label: 'BBM',
                  amount: AppFormatters.formatCurrencyCompact(fuelExpense),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: _ExpenseLegendItem(
                  color: AppColors.warning,
                  label: 'Servis',
                  amount: AppFormatters.formatCurrencyCompact(serviceExpense),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ExpenseLegendItem extends StatelessWidget {
  const _ExpenseLegendItem({
    required this.color,
    required this.label,
    required this.amount,
  });

  final Color color;
  final String label;
  final String amount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(AppRadius.full),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: theme.textTheme.labelSmall),
              Text(
                amount,
                style: AppTypography.tabular(theme.textTheme.titleMedium!),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
