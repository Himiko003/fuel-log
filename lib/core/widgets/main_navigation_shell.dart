import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/theme/app_spacing.dart';
import '../constants/app_strings.dart';
import 'quick_add_sheet.dart';

/// Persistent 4-tab bottom navigation shell with a central Quick Add action.
class MainNavigationShell extends StatelessWidget {
  const MainNavigationShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _onDestinationSelected(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  void _openQuickAdd(BuildContext context) {
    QuickAddSheet.show(
      context,
      onAddFuel: () {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Form Pengisian BBM akan hadir di Fase 2.'),
          ),
        );
      },
      onAddService: () {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Form Servis & Perawatan akan hadir di Fase 2.'),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currentIndex = navigationShell.currentIndex;

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          border: Border(
            top: BorderSide(color: theme.colorScheme.outline, width: 1),
          ),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 72,
            child: Row(
              children: [
                _NavItem(
                  icon: LucideIcons.home,
                  label: AppStrings.navHome,
                  selected: currentIndex == 0,
                  onTap: () => _onDestinationSelected(0),
                ),
                _NavItem(
                  icon: LucideIcons.listOrdered,
                  label: AppStrings.navActivity,
                  selected: currentIndex == 1,
                  onTap: () => _onDestinationSelected(1),
                ),
                _CenterQuickAddButton(onTap: () => _openQuickAdd(context)),
                _NavItem(
                  icon: LucideIcons.barChart2,
                  label: AppStrings.navInsights,
                  selected: currentIndex == 2,
                  onTap: () => _onDestinationSelected(2),
                ),
                _NavItem(
                  icon: LucideIcons.car,
                  label: AppStrings.navGarage,
                  selected: currentIndex == 3,
                  onTap: () => _onDestinationSelected(3),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = selected
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurfaceVariant;

    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 24, color: color),
              const SizedBox(height: AppSpacing.xs),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 11.5,
                    height: 14 / 11.5,
                    color: color,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                  maxLines: 1,
                  softWrap: false,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CenterQuickAddButton extends StatelessWidget {
  const _CenterQuickAddButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      child: Material(
        color: theme.colorScheme.primary,
        borderRadius: BorderRadius.circular(AppRadius.full),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.full),
          child: SizedBox(
            width: 48,
            height: 48,
            child: Icon(
              LucideIcons.plus,
              color: theme.colorScheme.onPrimary,
              size: 24,
            ),
          ),
        ),
      ),
    );
  }
}
