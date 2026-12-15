import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/theme/app_spacing.dart';
import '../constants/app_strings.dart';
import 'app_card.dart';

/// Modal bottom sheet opened by the central Quick Add action.
class QuickAddSheet extends StatelessWidget {
  const QuickAddSheet({
    super.key,
    required this.onAddFuel,
    required this.onAddService,
  });

  final VoidCallback onAddFuel;
  final VoidCallback onAddService;

  static Future<void> show(
    BuildContext context, {
    required VoidCallback onAddFuel,
    required VoidCallback onAddService,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => QuickAddSheet(
        onAddFuel: () {
          Navigator.of(sheetContext).pop();
          onAddFuel();
        },
        onAddService: () {
          Navigator.of(sheetContext).pop();
          onAddService();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppStrings.quickAddTitle, style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.md),
            _QuickAddOption(
              icon: LucideIcons.fuel,
              title: AppStrings.quickAddFuelTitle,
              subtitle: AppStrings.quickAddFuelSubtitle,
              onTap: onAddFuel,
            ),
            const SizedBox(height: AppSpacing.md),
            _QuickAddOption(
              icon: LucideIcons.wrench,
              title: AppStrings.quickAddServiceTitle,
              subtitle: AppStrings.quickAddServiceSubtitle,
              onTap: onAddService,
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickAddOption extends StatelessWidget {
  const _QuickAddOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Icon(
              icon,
              size: 22,
              color: theme.colorScheme.onPrimaryContainer,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleMedium),
                const SizedBox(height: AppSpacing.xs),
                Text(subtitle, style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
          Icon(
            LucideIcons.chevronRight,
            size: 20,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}
