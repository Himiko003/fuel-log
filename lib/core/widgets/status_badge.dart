import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';

enum StatusBadgeTone { primary, success, warning, error, neutral }

/// Compact pill badge for semantic status indicators.
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    this.tone = StatusBadgeTone.neutral,
    this.icon,
  });

  final String label;
  final StatusBadgeTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final (bg, fg) = _resolveColors(context, isDark);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: AppSpacing.xs),
          ],
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: fg, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  (Color, Color) _resolveColors(BuildContext context, bool isDark) {
    switch (tone) {
      case StatusBadgeTone.primary:
        return isDark
            ? (AppColors.deepForest, AppColors.mint)
            : (AppColors.mint, AppColors.deepForest);
      case StatusBadgeTone.success:
        return isDark
            ? (AppColors.success.withValues(alpha: 0.2), AppColors.success)
            : (
                AppColors.success.withValues(alpha: 0.14),
                const Color(0xFF15803D),
              );
      case StatusBadgeTone.warning:
        return isDark
            ? (AppColors.warning.withValues(alpha: 0.2), AppColors.warning)
            : (
                AppColors.warning.withValues(alpha: 0.16),
                const Color(0xFFB45309),
              );
      case StatusBadgeTone.error:
        return isDark
            ? (AppColors.error.withValues(alpha: 0.2), AppColors.error)
            : (
                AppColors.error.withValues(alpha: 0.14),
                const Color(0xFFB91C1C),
              );
      case StatusBadgeTone.neutral:
        final scheme = Theme.of(context).colorScheme;
        return (scheme.surfaceContainerHighest, scheme.onSurfaceVariant);
    }
  }
}
