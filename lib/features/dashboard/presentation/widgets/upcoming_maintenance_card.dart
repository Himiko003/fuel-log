import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../domain/dashboard_summary.dart';

/// Displays the nearest active maintenance reminder or a compact empty state.
class UpcomingMaintenanceCard extends StatelessWidget {
  const UpcomingMaintenanceCard({super.key, required this.reminder});

  final UpcomingMaintenanceInfo? reminder;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (reminder == null) {
      return AppCard(
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Icon(
                LucideIcons.wrench,
                size: 18,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Belum ada pengingat perawatan',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Jadwal servis atau pajak yang Anda buat akan tampil di sini.',
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final item = reminder!;
    final (badgeLabel, badgeTone, progressColor) = switch (item.urgency) {
      MaintenanceUrgency.overdue => (
        'Terlambat',
        StatusBadgeTone.error,
        AppColors.error,
      ),
      MaintenanceUrgency.soon => (
        'Segera',
        StatusBadgeTone.warning,
        AppColors.warning,
      ),
      MaintenanceUrgency.scheduled => (
        'Terjadwal',
        StatusBadgeTone.success,
        AppColors.primary,
      ),
    };

    final remainingParts = <String>[
      if (item.remainingKm != null)
        item.remainingKm! <= 0
            ? 'Lewat ${AppFormatters.formatOdometer(item.remainingKm!.abs())}'
            : 'Sisa ${AppFormatters.formatOdometer(item.remainingKm!)}',
      if (item.remainingDays != null)
        item.remainingDays! < 0
            ? 'Lewat ${item.remainingDays!.abs()} hari'
            : item.remainingDays == 0
            ? 'Hari ini'
            : '${item.remainingDays} hari lagi',
    ];

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Icon(
                  LucideIcons.wrench,
                  size: 18,
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: theme.textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (remainingParts.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        remainingParts.join(' · '),
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              StatusBadge(label: badgeLabel, tone: badgeTone),
            ],
          ),
          if (item.progress != null) ...[
            const SizedBox(height: AppSpacing.md),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.full),
              child: LinearProgressIndicator(
                value: item.progress,
                minHeight: 6,
                color: progressColor,
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
