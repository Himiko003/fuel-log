import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/widgets/empty_state_view.dart';

/// Placeholder Insights & Analytics screen for Phase 1.
class InsightsScreen extends StatelessWidget {
  const InsightsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.navInsights)),
      body: const Padding(
        padding: EdgeInsets.all(AppSpacing.lg),
        child: Center(
          child: EmptyStateView(
            icon: LucideIcons.barChart2,
            title: AppStrings.insightsPlaceholderTitle,
            description: AppStrings.insightsPlaceholderDesc,
          ),
        ),
      ),
    );
  }
}
