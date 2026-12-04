import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/widgets/empty_state_view.dart';

/// Placeholder Unified Activity History screen for Phase 1.
class ActivityScreen extends StatelessWidget {
  const ActivityScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.navActivity)),
      body: const Padding(
        padding: EdgeInsets.all(AppSpacing.lg),
        child: Center(
          child: EmptyStateView(
            icon: LucideIcons.listOrdered,
            title: AppStrings.activityPlaceholderTitle,
            description: AppStrings.activityPlaceholderDesc,
          ),
        ),
      ),
    );
  }
}
