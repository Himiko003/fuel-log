import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_card.dart';
import '../../domain/activity_item.dart';

/// Displays a single unified fuel or service transaction in the Activity feed.
class ActivityTransactionCard extends StatelessWidget {
  const ActivityTransactionCard({
    super.key,
    required this.item,
    this.showDate = false,
    this.onTap,
  });

  final ActivityItem item;
  final bool showDate;
  final ValueChanged<ActivityIdentity>? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isFuel = item is FuelActivityItem;

    final accentColor = isFuel ? AppColors.primary : AppColors.warning;
    final iconBgColor = isFuel
        ? (isDark
              ? AppColors.primary.withValues(alpha: 0.16)
              : AppColors.mint.withValues(alpha: 0.75))
        : AppColors.warning.withValues(alpha: isDark ? 0.16 : 0.14);

    final title = switch (item) {
      FuelActivityItem(:final fuelType) =>
        (fuelType != null && fuelType.trim().isNotEmpty)
            ? fuelType.trim()
            : 'Pengisian BBM',
      ServiceActivityItem(:final title) => title,
    };

    final timeText = showDate
        ? '${AppFormatters.formatDate(item.loggedAt)} · ${AppFormatters.formatTime(item.loggedAt)}'
        : AppFormatters.formatTime(item.loggedAt);

    final location = item.locationName?.trim();
    final hasLocation = location != null && location.isNotEmpty;

    final content = AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            label: isFuel ? 'Transaksi BBM' : 'Transaksi servis',
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: iconBgColor,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Icon(
                isFuel ? LucideIcons.fuel : LucideIcons.wrench,
                size: 18,
                color: accentColor,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: theme.textTheme.titleMedium,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      AppFormatters.formatCurrencyCompact(item.totalCost),
                      style: AppTypography.tabular(
                        theme.textTheme.titleMedium!,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (item case FuelActivityItem fuel) ...[
                      Text(
                        AppFormatters.formatVolumePrecise(fuel.volumeLiters),
                        style: theme.textTheme.bodySmall,
                      ),
                      _StatusPill(
                        label: fuel.isFullTank ? 'Tangki penuh' : 'Parsial',
                        color: fuel.isFullTank
                            ? AppColors.primary
                            : theme.textTheme.bodySmall?.color ??
                                  AppColors.lightTextMuted,
                        backgroundColor: fuel.isFullTank
                            ? AppColors.primary.withValues(alpha: 0.12)
                            : theme.colorScheme.surfaceContainerHighest,
                      ),
                    ] else if (item case ServiceActivityItem service) ...[
                      Text(
                        service.categoryLabel,
                        style: theme.textTheme.bodySmall,
                      ),
                      if (service.totalCost == 0)
                        _StatusPill(
                          label: 'Gratis',
                          color: AppColors.primary,
                          backgroundColor: AppColors.primary.withValues(
                            alpha: 0.12,
                          ),
                        ),
                    ],
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: 2,
                  children: [
                    Text(
                      AppFormatters.formatOdometer(item.odometer),
                      style: AppTypography.tabular(theme.textTheme.bodySmall!),
                    ),
                    Text('·', style: theme.textTheme.bodySmall),
                    Text(timeText, style: theme.textTheme.bodySmall),
                    if (hasLocation) ...[
                      Text('·', style: theme.textTheme.bodySmall),
                      Text(
                        location,
                        style: theme.textTheme.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return content;

    return InkWell(
      onTap: () => onTap!(item.identity),
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: content,
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.label,
    required this.color,
    required this.backgroundColor,
  });

  final String label;
  final Color color;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(AppRadius.full),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
