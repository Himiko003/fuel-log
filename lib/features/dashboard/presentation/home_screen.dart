import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/database/app_database.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/section_header.dart';
import '../../garage/presentation/providers/vehicle_providers.dart';
import '../../reminders/domain/reminder_schedule.dart';
import '../../reminders/presentation/providers/reminder_providers.dart';
import '../domain/dashboard_summary.dart';
import 'providers/dashboard_providers.dart';
import 'widgets/monthly_expense_card.dart';
import 'widgets/recent_activity_section.dart';
import 'widgets/upcoming_maintenance_card.dart';
import 'widgets/vehicle_hero_card.dart';
import 'widgets/vehicle_metrics_grid.dart';
import 'widgets/vehicle_switcher_sheet.dart';

/// Home Dashboard screen displaying the active vehicle overview, expenses,
/// efficiency metrics, quick actions, maintenance status, and recent activity.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vehiclesAsync = ref.watch(vehiclesStreamProvider);
    final activeVehicle = ref.watch(activeVehicleProvider);
    final selectedMonth = ref.watch(selectedDashboardMonthProvider);
    final summaryAsync = ref.watch(dashboardSummaryProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: vehiclesAsync.when(
              loading: () => const _DashboardLoadingView(),
              error: (_, _) => _DashboardErrorView(
                message: 'Gagal memuat daftar kendaraan.',
                onRetry: () => ref.invalidate(vehiclesStreamProvider),
              ),
              data: (vehicles) {
                if (vehicles.isEmpty || activeVehicle == null) {
                  return ListView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    children: [
                      const _BrandHeader(
                        hasMaintenanceAlert: false,
                        onBellTap: null,
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      EmptyStateView(
                        icon: LucideIcons.car,
                        title: 'Belum ada kendaraan',
                        description: 'Tambahkan kendaraan pertama Anda untuk memantau pengeluaran BBM dan perawatan.',
                        actionLabel: AppStrings.vehicleSetupTitle,
                        onAction: () => context.push(AppRoutes.vehicleSetup),
                      ),
                    ],
                  );
                }

                return summaryAsync.when(
                  loading: () => _buildContentLoading(
                    context,
                    ref,
                    activeVehicle: activeVehicle,
                  ),
                  error: (_, _) => _DashboardErrorView(
                    message: 'Gagal memuat ringkasan dashboard.',
                    onRetry: () => ref.invalidate(dashboardSummaryProvider),
                  ),
                  data: (summary) {
                    if (summary == null) {
                      return _buildContentLoading(
                        context,
                        ref,
                        activeVehicle: activeVehicle,
                      );
                    }
                    return _buildDashboardBody(
                      context,
                      ref,
                      summary: summary,
                      selectedMonth: selectedMonth,
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContentLoading(
    BuildContext context,
    WidgetRef ref, {
    required Vehicle activeVehicle,
  }) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        const _BrandHeader(hasMaintenanceAlert: false, onBellTap: null),
        const SizedBox(height: AppSpacing.md),
        VehicleHeroCard(
          vehicle: activeVehicle,
          currentOdometer: activeVehicle.initialOdometer,
          onSwitchVehicle: () => showVehicleSwitcherSheet(context),
        ),
        const SizedBox(height: AppSpacing.xxl),
        const Center(child: CircularProgressIndicator()),
      ],
    );
  }

  Widget _buildDashboardBody(
    BuildContext context,
    WidgetRef ref, {
    required DashboardSummary summary,
    required DateTime selectedMonth,
  }) {
    final now = DateTime.now();
    final currentMonth = DateTime(now.year, now.month);
    final canGoNext = selectedMonth.isBefore(currentMonth);
    final reminderAlerts = ref
        .watch(remindersByVehicleProvider(summary.vehicle.id))
        .value;
    final hasReminderAlert =
        reminderAlerts?.any((entry) => entry.status.needsAttention) ?? false;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.xxl,
      ),
      children: [
        // A. Brand Header
        _BrandHeader(
          hasMaintenanceAlert: hasReminderAlert,
          onBellTap: () =>
              context.push(AppRoutes.reminders(summary.vehicle.id)),
        ),
        const SizedBox(height: AppSpacing.md),

        // B. Active Vehicle Hero Card
        VehicleHeroCard(
          vehicle: summary.vehicle,
          currentOdometer: summary.currentOdometer,
          onSwitchVehicle: () => showVehicleSwitcherSheet(context),
        ),
        const SizedBox(height: AppSpacing.lg),

        // C. Monthly Expense Overview
        MonthlyExpenseCard(
          selectedMonth: summary.selectedMonth,
          fuelExpense: summary.monthlyFuelExpense,
          serviceExpense: summary.monthlyServiceExpense,
          totalExpense: summary.monthlyTotalExpense,
          onPreviousMonth: () =>
              ref.read(selectedDashboardMonthProvider.notifier).previousMonth(),
          onNextMonth: () =>
              ref.read(selectedDashboardMonthProvider.notifier).nextMonth(),
          canGoNext: canGoNext,
        ),
        const SizedBox(height: AppSpacing.lg),

        // D. Vehicle Metrics (2x2 Grid)
        const SectionHeader(title: 'Performa & Konsumsi'),
        const SizedBox(height: AppSpacing.sm),
        VehicleMetricsGrid(
          fuelEfficiencyKmPerLiter: summary.fuelEfficiencyKmPerLiter,
          recordedDistanceKm: summary.recordedDistanceKm,
          monthlyFuelVolumeLiters: summary.monthlyFuelVolumeLiters,
          fuelCostPerKm: summary.fuelCostPerKm,
        ),
        const SizedBox(height: AppSpacing.lg),

        // E. Quick Actions
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () => context.push(AppRoutes.addFuel),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 50),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                ),
                icon: const Icon(LucideIcons.fuel, size: 18),
                label: const Text(
                  'Catat BBM',
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => context.push(AppRoutes.addService),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 50),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                ),
                icon: const Icon(LucideIcons.wrench, size: 18),
                label: const Text(
                  'Catat Servis',
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),

        // F. Upcoming Maintenance
        const SectionHeader(title: 'Perawatan Mendatang'),
        const SizedBox(height: AppSpacing.sm),
        UpcomingMaintenanceCard(vehicleId: summary.vehicle.id),
        const SizedBox(height: AppSpacing.xl),

        // G. Recent Activity
        RecentActivitySection(
          items: summary.recentActivities,
          vehicleId: summary.vehicle.id,
        ),
      ],
    );
  }
}

class _BrandHeader extends StatelessWidget {
  const _BrandHeader({
    required this.hasMaintenanceAlert,
    required this.onBellTap,
  });

  final bool hasMaintenanceAlert;
  final VoidCallback? onBellTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Row(
            children: [
              Image.asset(
                'assets/branding/fuellog_logo.png',
                width: 28,
                height: 28,
                fit: BoxFit.contain,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Fuel',
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Log',
                          style: theme.textTheme.headlineMedium?.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      'Manajemen Kendaraan',
                      style: theme.textTheme.labelSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: onBellTap,
          tooltip: 'Pengingat perawatan',
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          icon: Stack(
            clipBehavior: Clip.none,
            children: [
              Icon(
                LucideIcons.bell,
                size: 22,
                color: theme.colorScheme.onSurface,
              ),
              if (hasMaintenanceAlert)
                Positioned(
                  right: -1,
                  top: -1,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: AppColors.warning,
                      borderRadius: BorderRadius.circular(AppRadius.full),
                      border: Border.all(
                        color: theme.scaffoldBackgroundColor,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DashboardLoadingView extends StatelessWidget {
  const _DashboardLoadingView();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(color: theme.colorScheme.primary),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Memuat dashboard kendaraan...',
            style: theme.textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

class _DashboardErrorView extends StatelessWidget {
  const _DashboardErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: EmptyStateView(
        icon: LucideIcons.circleAlert,
        title: 'Terjadi kesalahan',
        description: message,
        actionLabel: 'Coba Lagi',
        onAction: onRetry,
      ),
    );
  }
}
