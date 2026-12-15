import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/database/tables/service_logs_table.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/section_header.dart';
import '../../domain/dashboard_summary.dart';

/// Displays up to 3 latest fuel or service records for the active vehicle.
class RecentActivitySection extends StatelessWidget {
  const RecentActivitySection({super.key, required this.items, this.vehicleId});

  final List<RecentActivityItem> items;
  final int? vehicleId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Aktivitas Terbaru',
          actionLabel: 'Lihat semua',
          onActionTap: () => context.go(AppRoutes.activity),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (items.isEmpty)
          AppCard(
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
                    LucideIcons.receiptText,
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
                        'Belum ada transaksi',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Catatan pengisian BBM dan servis terbaru akan tampil di sini.',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
        else
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  _RecentActivityTile(
                    item: items[i],
                    onTap: vehicleId == null
                        ? null
                        : () => context.push(
                            AppRoutes.activityDetail(
                              vehicleId!,
                              '${items[i].isFuel ? 'fuel' : 'service'}:${items[i].id}',
                            ),
                          ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _RecentActivityTile extends StatelessWidget {
  const _RecentActivityTile({required this.item, this.onTap});

  final RecentActivityItem item;
  final VoidCallback? onTap;

  IconData _resolveIcon() {
    if (item.isFuel) return LucideIcons.fuel;
    return switch (item.serviceCategory) {
      ServiceCategory.oil => LucideIcons.droplet,
      ServiceCategory.tire => LucideIcons.circleDot,
      ServiceCategory.brake => LucideIcons.disc,
      ServiceCategory.engine => LucideIcons.cog,
      ServiceCategory.electrical => LucideIcons.zap,
      ServiceCategory.body => LucideIcons.car,
      ServiceCategory.tax => LucideIcons.fileText,
      ServiceCategory.other || null => LucideIcons.wrench,
    };
  }

  String _serviceCategoryLabel(ServiceCategory? category) {
    return switch (category) {
      ServiceCategory.oil => 'Ganti Oli',
      ServiceCategory.tire => 'Ban',
      ServiceCategory.brake => 'Rem',
      ServiceCategory.engine => 'Mesin',
      ServiceCategory.electrical => 'Kelistrikan',
      ServiceCategory.body => 'Bodi',
      ServiceCategory.tax => 'Pajak / STNK',
      ServiceCategory.other || null => 'Servis',
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final detailText = item.isFuel
        ? '${AppFormatters.formatVolume(item.volumeLiters ?? 0)} · ${AppFormatters.formatDate(item.loggedAt)}'
        : '${_serviceCategoryLabel(item.serviceCategory)} · ${AppFormatters.formatDate(item.loggedAt)}';

    final content = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: item.isFuel
                  ? theme.colorScheme.primaryContainer
                  : theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Icon(
              _resolveIcon(),
              size: 18,
              color: item.isFuel
                  ? theme.colorScheme.onPrimaryContainer
                  : theme.colorScheme.onSurfaceVariant,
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
                const SizedBox(height: 2),
                Text(
                  detailText,
                  style: theme.textTheme.bodyMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(
            AppFormatters.formatCurrencyCompact(item.amount),
            style: AppTypography.tabular(
              theme.textTheme.titleMedium!.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return content;

    return InkWell(onTap: onTap, child: content);
  }
}
