import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/database/app_database.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../dashboard/presentation/widgets/vehicle_silhouette.dart';
import '../../dashboard/presentation/widgets/vehicle_switcher_sheet.dart';
import '../../garage/presentation/providers/vehicle_providers.dart';
import 'providers/analytics_providers.dart';
import 'widgets/analytics_period_sheet.dart';
import 'widgets/expense_overview.dart';
import 'widgets/monthly_expense_chart.dart';
import 'widgets/performance_trends.dart';

class InsightsScreen extends ConsumerWidget {
  const InsightsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final vehicles = ref.watch(vehiclesStreamProvider);
    final vehicle = ref.watch(activeVehicleProvider);
    final period = ref.watch(selectedAnalyticsPeriodProvider);
    final state = ref.watch(activeVehicleAnalyticsProvider);
    final report = state.isLoading || state.hasError ? null : state.value;
    Future<void> choosePeriod() async {
      final selected = await showAnalyticsPeriodSheet(
        context,
        period,
        ref.read(analyticsReferenceDateProvider),
      );
      if (selected != null && context.mounted) {
        ref.read(selectedAnalyticsPeriodProvider.notifier).select(selected);
      }
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.xxl,
              ),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Analitik',
                        style: theme.textTheme.headlineMedium,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Pilih periode',
                      key: const ValueKey('analytics_period_button'),
                      onPressed: vehicle == null ? null : choosePeriod,
                      icon: const Icon(LucideIcons.calendar),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                if (vehicle != null &&
                    !vehicles.isLoading &&
                    !vehicles.hasError) ...[
                  _ActiveVehicleCard(vehicle: vehicle),
                  const SizedBox(height: AppSpacing.md),
                  AppCard(
                    onTap: choosePeriod,
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                analyticsPresetLabel(period.preset),
                                style: theme.textTheme.titleMedium,
                              ),
                              if (report != null)
                                Text(
                                  analyticsWindowLabel(report.window),
                                  style: theme.textTheme.bodyMedium,
                                ),
                            ],
                          ),
                        ),
                        const Icon(LucideIcons.chevronDown, size: 20),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (state.hasError)
                  EmptyStateView(
                    icon: LucideIcons.circleAlert,
                    title: 'Gagal memuat analitik',
                    description: 'Coba muat kembali data kendaraan.',
                    actionLabel: 'Coba Lagi',
                    onAction: () {
                      if (vehicles.hasError) {
                        ref.invalidate(vehiclesStreamProvider);
                      } else if (vehicle != null) {
                        ref.invalidate(
                          analyticsHistoryProvider((
                            id: vehicle.id,
                            initial: vehicle.initialOdometer,
                          )),
                        );
                      }
                    },
                  )
                else if (state.isLoading)
                  const Padding(
                    padding: EdgeInsets.all(AppSpacing.xl),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (vehicle == null || report == null)
                  EmptyStateView(
                    icon: LucideIcons.car,
                    title: 'Belum ada kendaraan',
                    description: 'Tambahkan kendaraan untuk melihat statistik pengeluaran.',
                    actionLabel: 'Tambah Kendaraan',
                    onAction: () => context.push(AppRoutes.vehicleSetup),
                  )
                else if (!report.hasHistory)
                  EmptyStateView(
                    icon: LucideIcons.chartColumn,
                    title: 'Belum ada transaksi',
                    description: 'Catat BBM atau servis untuk melihat statistik kendaraan.',
                    actionLabel: 'Catat BBM',
                    onAction: () => context.push(AppRoutes.addFuel),
                  )
                else ...[
                  if (report.summary.isEmpty) ...[
                    EmptyStateView(
                      icon: LucideIcons.calendar,
                      title: 'Tidak ada transaksi pada periode ini',
                      description: 'Pilih periode lain untuk melihat riwayat pengeluaran.',
                      actionLabel: 'Ubah Periode',
                      onAction: choosePeriod,
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  ExpenseHeroCard(summary: report.summary),
                  const SizedBox(height: AppSpacing.md),
                  ExpenseComparisonCard(comparison: report.comparison),
                  const SizedBox(height: AppSpacing.md),
                  MonthlyExpenseChart(
                    key: ValueKey((vehicle.id, report.window)),
                    months: report.months,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  ExpenseStatistics(summary: report.summary),
                  const SizedBox(height: AppSpacing.xl),
                  PerformanceSummary(report: report),
                  for (final metric in TrendMetric.values)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.md),
                      child: PerformanceTrend(
                        key: ValueKey((vehicle.id, report.window, metric)),
                        report: report,
                        metric: metric,
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ActiveVehicleCard extends StatelessWidget {
  const _ActiveVehicleCard({required this.vehicle});
  final Vehicle vehicle;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final subtitle = [
      vehicle.brand,
      vehicle.model,
    ].whereType<String>().where((s) => s.trim().isNotEmpty).join(' ');
    return AppCard(
      onTap: () => showVehicleSwitcherSheet(context),
      child: Row(
        children: [
          VehicleSilhouette(
            type: vehicle.type,
            size: 60,
            strokeColor: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(vehicle.name, style: theme.textTheme.titleMedium),
                if (subtitle.isNotEmpty)
                  Text(subtitle, style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
          const Icon(LucideIcons.chevronDown, size: 20),
        ],
      ),
    );
  }
}
