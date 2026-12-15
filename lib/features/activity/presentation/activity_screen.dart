import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/database/app_database.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../dashboard/presentation/widgets/vehicle_silhouette.dart';
import '../../dashboard/presentation/widgets/vehicle_switcher_sheet.dart';
import '../../garage/presentation/providers/vehicle_providers.dart';
import '../domain/activity_filter.dart';
import '../domain/activity_item.dart';
import '../domain/activity_query.dart';
import 'providers/activity_providers.dart';
import 'widgets/activity_filter_sheet.dart';
import 'widgets/activity_transaction_card.dart';

/// Unified Activity History screen displaying fuel and service logs with
/// period summary, real-time search, type filtering, date range, and sorting.
class ActivityScreen extends ConsumerStatefulWidget {
  const ActivityScreen({super.key});

  @override
  ConsumerState<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends ConsumerState<ActivityScreen> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: ref.read(activitySearchQueryProvider),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _periodLabel(ActivityDateRange range) {
    return switch (range.preset) {
      ActivityDatePreset.currentMonth => 'Bulan ini',
      ActivityDatePreset.previousMonth => 'Bulan lalu',
      ActivityDatePreset.allDates => 'Semua tanggal',
      ActivityDatePreset.custom =>
        range.customStart != null && range.customEnd != null
            ? '${AppFormatters.formatDate(range.customStart!)} – ${AppFormatters.formatDate(range.customEnd!)}'
            : 'Rentang custom',
    };
  }

  String _sortLabel(ActivitySortOrder sortOrder) {
    return switch (sortOrder) {
      ActivitySortOrder.newestFirst => 'Terbaru dahulu',
      ActivitySortOrder.oldestFirst => 'Terlama dahulu',
      ActivitySortOrder.highestCost => 'Biaya tertinggi',
      ActivitySortOrder.lowestCost => 'Biaya terendah',
    };
  }

  void _clearSearch() {
    _searchController.clear();
    ref.read(activitySearchQueryProvider.notifier).clear();
  }

  void _resetFiltersPreservingSearch() {
    ref
        .read(activityTypeFilterProvider.notifier)
        .setType(ActivityTypeFilter.all);
    ref
        .read(activityDateRangeProvider.notifier)
        .setRange(const ActivityDateRange.currentMonth());
    ref
        .read(activitySortOrderProvider.notifier)
        .setSortOrder(ActivitySortOrder.newestFirst);
  }

  @override
  Widget build(BuildContext context) {
    final vehiclesAsync = ref.watch(vehiclesStreamProvider);
    final activeVehicle = ref.watch(activeVehicleProvider);
    final activitiesAsync = ref.watch(activeVehicleActivitiesProvider);
    final periodItemsAsync = ref.watch(activityPeriodItemsProvider);
    final summaryAsync = ref.watch(activitySummaryProvider);
    final filteredAsync = ref.watch(filteredActivitiesProvider);
    final groupedAsync = ref.watch(groupedActivitiesProvider);
    final resultCount = ref.watch(activityResultCountProvider);
    final typeFilter = ref.watch(activityTypeFilterProvider);
    final dateRange = ref.watch(activityDateRangeProvider);
    final sortOrder = ref.watch(activitySortOrderProvider);
    final searchQuery = ref.watch(activitySearchQueryProvider);

    if (_searchController.text != searchQuery) {
      _searchController.value = TextEditingValue(
        text: searchQuery,
        selection: TextSelection.collapsed(offset: searchQuery.length),
      );
    }

    final hasActiveAdvancedFilter =
        dateRange.preset != ActivityDatePreset.currentMonth ||
        sortOrder != ActivitySortOrder.newestFirst;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: vehiclesAsync.when(
              loading: () => const _ActivityLoadingSkeleton(),
              error: (_, _) => _ActivityErrorView(
                message: 'Gagal memuat daftar kendaraan.',
                onRetry: () => ref.invalidate(vehiclesStreamProvider),
              ),
              data: (vehicles) {
                if (vehicles.isEmpty || activeVehicle == null) {
                  return ListView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    children: [
                      _ActivityHeader(
                        hasAdvancedFilter: hasActiveAdvancedFilter,
                        onOpenFilter: null,
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      EmptyStateView(
                        icon: LucideIcons.car,
                        title: 'Belum ada kendaraan',
                        description: 'Tambahkan kendaraan terlebih dahulu untuk melihat riwayat transaksi.',
                        actionLabel: 'Tambah Kendaraan',
                        onAction: () => context.push(AppRoutes.vehicleSetup),
                      ),
                    ],
                  );
                }

                return CustomScrollView(
                  key: ValueKey('activity_scroll_${activeVehicle.id}'),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.md,
                        AppSpacing.lg,
                        0,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _ActivityHeader(
                              hasAdvancedFilter: hasActiveAdvancedFilter,
                              onOpenFilter: () =>
                                  showActivityFilterSheet(context),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            _ActiveVehicleBar(
                              vehicle: activeVehicle,
                              onTap: () => showVehicleSwitcherSheet(context),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            _PeriodSummaryCard(
                              periodLabel: _periodLabel(dateRange),
                              summary:
                                  summaryAsync.value ??
                                  const ActivitySummary.empty(),
                              isLoading: summaryAsync.isLoading,
                              onPeriodTap: () =>
                                  showActivityFilterSheet(context),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            _SearchInput(
                              controller: _searchController,
                              hasText: searchQuery.isNotEmpty,
                              onChanged: (value) => ref
                                  .read(activitySearchQueryProvider.notifier)
                                  .setQuery(value),
                              onClear: _clearSearch,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            _TypeFilterRow(
                              selected: typeFilter,
                              onSelected: (type) => ref
                                  .read(activityTypeFilterProvider.notifier)
                                  .setType(type),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            _ResultHeaderRow(
                              resultCount: resultCount,
                              sortLabel: _sortLabel(sortOrder),
                              onSortTap: () => showActivityFilterSheet(context),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                          ],
                        ),
                      ),
                    ),
                    ..._buildBodySlivers(
                      context: context,
                      vehicleId: activeVehicle.id,
                      activitiesAsync: activitiesAsync,
                      periodItemsAsync: periodItemsAsync,
                      filteredAsync: filteredAsync,
                      groupedAsync: groupedAsync,
                      sortOrder: sortOrder,
                      searchQuery: searchQuery,
                      hasTypeOrAdvancedFilter:
                          typeFilter != ActivityTypeFilter.all ||
                          hasActiveAdvancedFilter,
                    ),
                    const SliverPadding(
                      padding: EdgeInsets.only(bottom: AppSpacing.xxl),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildBodySlivers({
    required BuildContext context,
    required int vehicleId,
    required AsyncValue<List<ActivityItem>> activitiesAsync,
    required AsyncValue<List<ActivityItem>> periodItemsAsync,
    required AsyncValue<List<ActivityItem>> filteredAsync,
    required AsyncValue<List<ActivityDateGroup>> groupedAsync,
    required ActivitySortOrder sortOrder,
    required String searchQuery,
    required bool hasTypeOrAdvancedFilter,
  }) {
    if (activitiesAsync.isLoading && !activitiesAsync.hasValue) {
      return const [
        SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          sliver: SliverToBoxAdapter(child: _ListSkeletonItems()),
        ),
      ];
    }

    if (activitiesAsync.hasError) {
      return [
        SliverPadding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          sliver: SliverToBoxAdapter(
            child: _ActivityErrorView(
              message: 'Gagal memuat riwayat aktivitas.',
              onRetry: () => ref.invalidate(activeVehicleActivitiesProvider),
            ),
          ),
        ),
      ];
    }

    final allActivities = activitiesAsync.value ?? const [];
    if (allActivities.isEmpty) {
      return [
        SliverPadding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          sliver: SliverToBoxAdapter(
            child: _NoTransactionsEmptyCard(
              onAddFuel: () => context.push(AppRoutes.addFuel),
              onAddService: () => context.push(AppRoutes.addService),
            ),
          ),
        ),
      ];
    }

    final periodItems = periodItemsAsync.value ?? const [];
    if (periodItems.isEmpty) {
      return [
        SliverPadding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          sliver: SliverToBoxAdapter(
            child: EmptyStateView(
              icon: LucideIcons.calendarX,
              title: 'Belum ada transaksi pada periode ini',
              description: 'Pilih rentang tanggal lain untuk melihat riwayat transaksi kendaraan ini.',
              actionLabel: 'Ubah periode',
              onAction: () => showActivityFilterSheet(context),
            ),
          ),
        ),
      ];
    }

    final filteredItems = filteredAsync.value ?? const [];
    if (filteredItems.isEmpty) {
      return [
        SliverPadding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          sliver: SliverToBoxAdapter(
            child: _SearchEmptyCard(
              hasSearchQuery: searchQuery.trim().isNotEmpty,
              hasFilter: hasTypeOrAdvancedFilter,
              onClearSearch: _clearSearch,
              onResetFilter: _resetFiltersPreservingSearch,
            ),
          ),
        ),
      ];
    }

    final isCostSorted =
        sortOrder == ActivitySortOrder.highestCost ||
        sortOrder == ActivitySortOrder.lowestCost;

    if (isCostSorted) {
      return [
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          sliver: SliverList.separated(
            itemCount: filteredItems.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
            itemBuilder: (context, index) {
              final item = filteredItems[index];
              return ActivityTransactionCard(
                key: ValueKey(item.identity.key),
                item: item,
                showDate: true,
                onTap: (identity) => context.push(
                  AppRoutes.activityDetail(vehicleId, identity.key),
                ),
              );
            },
          ),
        ),
      ];
    }

    final groups = groupedAsync.value ?? const [];
    final rows = <_GroupedListEntry>[];
    for (final group in groups) {
      rows.add(_GroupedListEntry.header(group.label));
      for (final item in group.items) {
        rows.add(_GroupedListEntry.item(item));
      }
    }

    return [
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        sliver: SliverList.builder(
          itemCount: rows.length,
          itemBuilder: (context, index) {
            final entry = rows[index];
            if (entry.headerLabel != null) {
              return Padding(
                padding: EdgeInsets.only(
                  top: index == 0 ? AppSpacing.xs : AppSpacing.md,
                  bottom: AppSpacing.xs,
                ),
                child: Text(
                  entry.headerLabel!,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: Theme.of(context).textTheme.bodySmall?.color,
                  ),
                ),
              );
            }
            final item = entry.item!;
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: ActivityTransactionCard(
                key: ValueKey(item.identity.key),
                item: item,
                onTap: (identity) => context.push(
                  AppRoutes.activityDetail(vehicleId, identity.key),
                ),
              ),
            );
          },
        ),
      ),
    ];
  }
}

class _GroupedListEntry {
  const _GroupedListEntry.header(this.headerLabel) : item = null;
  const _GroupedListEntry.item(this.item) : headerLabel = null;

  final String? headerLabel;
  final ActivityItem? item;
}

class _ActivityHeader extends StatelessWidget {
  const _ActivityHeader({
    required this.hasAdvancedFilter,
    required this.onOpenFilter,
  });

  final bool hasAdvancedFilter;
  final VoidCallback? onOpenFilter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Aktivitas', style: theme.textTheme.headlineMedium),
              const SizedBox(height: 2),
              Text(
                'Riwayat pengeluaran kendaraanmu',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
        if (onOpenFilter != null)
          Semantics(
            label: 'Buka filter aktivitas',
            button: true,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                IconButton(
                  key: const ValueKey('activity_filter_button'),
                  onPressed: onOpenFilter,
                  tooltip: 'Filter & Urutkan',
                  icon: const Icon(LucideIcons.slidersHorizontal, size: 20),
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                ),
                if (hasAdvancedFilter)
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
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

class _ActiveVehicleBar extends StatelessWidget {
  const _ActiveVehicleBar({required this.vehicle, required this.onTap});

  final Vehicle vehicle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brandModel = [
      vehicle.brand,
      vehicle.model,
    ].where((s) => s != null && s.trim().isNotEmpty).join(' ');

    return Semantics(
      button: true,
      label: 'Ganti kendaraan aktif ${vehicle.name}',
      child: InkWell(
        key: const ValueKey('activity_vehicle_switcher'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: AppCard(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  alignment: Alignment.center,
                  child: VehicleSilhouette(
                    type: vehicle.type,
                    size: 24,
                    strokeColor: AppColors.primary,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        vehicle.name,
                        style: theme.textTheme.titleSmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (brandModel.isNotEmpty)
                        Text(
                          brandModel,
                          style: theme.textTheme.bodySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Icon(
                  LucideIcons.chevronsUpDown,
                  size: 16,
                  color: theme.textTheme.bodySmall?.color,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PeriodSummaryCard extends StatelessWidget {
  const _PeriodSummaryCard({
    required this.periodLabel,
    required this.summary,
    required this.isLoading,
    required this.onPeriodTap,
  });

  final String periodLabel;
  final ActivitySummary summary;
  final bool isLoading;
  final VoidCallback onPeriodTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasExpenses = summary.combinedExpense > 0;
    final fuelFlex = hasExpenses
        ? ((summary.totalFuelExpense / summary.combinedExpense) * 1000).round()
        : 0;
    final serviceFlex = hasExpenses
        ? ((summary.totalServiceExpense / summary.combinedExpense) * 1000)
              .round()
        : 0;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Ringkasan Periode',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              InkWell(
                key: const ValueKey('activity_period_chip'),
                onTap: onPeriodTap,
                borderRadius: BorderRadius.circular(AppRadius.full),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 36),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          LucideIcons.calendar,
                          size: 14,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          periodLabel,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(
                  AppFormatters.formatCurrencyCompact(summary.combinedExpense),
                  style: AppTypography.tabular(theme.textTheme.headlineLarge!),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                '${summary.totalCount} transaksi',
                style: AppTypography.tabular(theme.textTheme.bodySmall!),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.full),
            child: SizedBox(
              height: 8,
              child: hasExpenses
                  ? Row(
                      children: [
                        if (fuelFlex > 0)
                          Expanded(
                            flex: fuelFlex,
                            child: Container(color: AppColors.primary),
                          ),
                        if (serviceFlex > 0)
                          Expanded(
                            flex: serviceFlex,
                            child: Container(color: AppColors.warning),
                          ),
                      ],
                    )
                  : Container(color: theme.colorScheme.surfaceContainerHighest),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: _BreakdownItem(
                  color: AppColors.primary,
                  label: 'BBM (${summary.fuelCount})',
                  amount: AppFormatters.formatCurrencyCompact(
                    summary.totalFuelExpense,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: _BreakdownItem(
                  color: AppColors.warning,
                  label: 'Servis (${summary.serviceCount})',
                  amount: AppFormatters.formatCurrencyCompact(
                    summary.totalServiceExpense,
                  ),
                ),
              ),
            ],
          ),
          if (isLoading)
            const Padding(
              padding: EdgeInsets.only(top: AppSpacing.sm),
              child: LinearProgressIndicator(minHeight: 2),
            ),
        ],
      ),
    );
  }
}

class _BreakdownItem extends StatelessWidget {
  const _BreakdownItem({
    required this.color,
    required this.label,
    required this.amount,
  });

  final Color color;
  final String label;
  final String amount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.bodySmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                amount,
                style: AppTypography.tabular(theme.textTheme.titleSmall!),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SearchInput extends StatelessWidget {
  const _SearchInput({
    required this.controller,
    required this.hasText,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final bool hasText;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return TextField(
      key: const ValueKey('activity_search_field'),
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Cari transaksi...',
        prefixIcon: const Icon(LucideIcons.search, size: 18),
        suffixIcon: hasText
            ? IconButton(
                key: const ValueKey('activity_search_clear'),
                onPressed: onClear,
                tooltip: 'Hapus pencarian',
                icon: const Icon(LucideIcons.x, size: 18),
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              )
            : null,
      ),
    );
  }
}

class _TypeFilterRow extends StatelessWidget {
  const _TypeFilterRow({required this.selected, required this.onSelected});

  final ActivityTypeFilter selected;
  final ValueChanged<ActivityTypeFilter> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.xs,
      children: [
        ChoiceChip(
          label: const Text('Semua'),
          selected: selected == ActivityTypeFilter.all,
          onSelected: (_) => onSelected(ActivityTypeFilter.all),
          materialTapTargetSize: MaterialTapTargetSize.padded,
        ),
        ChoiceChip(
          label: const Text('BBM'),
          selected: selected == ActivityTypeFilter.fuelOnly,
          onSelected: (_) => onSelected(ActivityTypeFilter.fuelOnly),
          materialTapTargetSize: MaterialTapTargetSize.padded,
        ),
        ChoiceChip(
          label: const Text('Servis'),
          selected: selected == ActivityTypeFilter.serviceOnly,
          onSelected: (_) => onSelected(ActivityTypeFilter.serviceOnly),
          materialTapTargetSize: MaterialTapTargetSize.padded,
        ),
      ],
    );
  }
}

class _ResultHeaderRow extends StatelessWidget {
  const _ResultHeaderRow({
    required this.resultCount,
    required this.sortLabel,
    required this.onSortTap,
  });

  final int resultCount;
  final String sortLabel;
  final VoidCallback onSortTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            '$resultCount hasil ditemukan',
            style: AppTypography.tabular(theme.textTheme.bodySmall!),
          ),
        ),
        InkWell(
          onTap: onSortTap,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  LucideIcons.arrowUpDown,
                  size: 13,
                  color: theme.textTheme.bodySmall?.color,
                ),
                const SizedBox(width: 4),
                Text(sortLabel, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _NoTransactionsEmptyCard extends StatelessWidget {
  const _NoTransactionsEmptyCard({
    required this.onAddFuel,
    required this.onAddService,
  });

  final VoidCallback onAddFuel;
  final VoidCallback onAddService;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              LucideIcons.receiptText,
              size: 26,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Belum ada transaksi',
            style: theme.textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Mulai catat pengisian BBM atau servis kendaraanmu.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.textTheme.bodySmall?.color,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.lg),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            alignment: WrapAlignment.center,
            children: [
              FilledButton.icon(
                onPressed: onAddFuel,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(LucideIcons.fuel, size: 16),
                label: const Text('Catat BBM'),
              ),
              OutlinedButton.icon(
                onPressed: onAddService,
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                icon: const Icon(LucideIcons.wrench, size: 16),
                label: const Text('Catat Servis'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SearchEmptyCard extends StatelessWidget {
  const _SearchEmptyCard({
    required this.hasSearchQuery,
    required this.hasFilter,
    required this.onClearSearch,
    required this.onResetFilter,
  });

  final bool hasSearchQuery;
  final bool hasFilter;
  final VoidCallback onClearSearch;
  final VoidCallback onResetFilter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        children: [
          Icon(
            LucideIcons.searchX,
            size: 32,
            color: theme.textTheme.bodySmall?.color,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Transaksi tidak ditemukan',
            style: theme.textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Coba kata kunci atau filter lainnya.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.textTheme.bodySmall?.color,
            ),
            textAlign: TextAlign.center,
          ),
          if (hasSearchQuery || hasFilter) ...[
            const SizedBox(height: AppSpacing.lg),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              alignment: WrapAlignment.center,
              children: [
                if (hasSearchQuery)
                  OutlinedButton(
                    onPressed: onClearSearch,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                    child: const Text('Hapus pencarian'),
                  ),
                if (hasFilter)
                  FilledButton(
                    onPressed: onResetFilter,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Reset filter'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ActivityLoadingSkeleton extends StatelessWidget {
  const _ActivityLoadingSkeleton();

  @override
  Widget build(BuildContext context) {
    final surfaceVariant = Theme.of(context)
        .colorScheme
        .surfaceContainerHighest;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        Container(
          height: 52,
          decoration: BoxDecoration(
            color: surfaceVariant,
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Container(
          height: 150,
          decoration: BoxDecoration(
            color: surfaceVariant,
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        const _ListSkeletonItems(),
      ],
    );
  }
}

class _ListSkeletonItems extends StatelessWidget {
  const _ListSkeletonItems();

  @override
  Widget build(BuildContext context) {
    final surfaceVariant = Theme.of(context)
        .colorScheme
        .surfaceContainerHighest;
    return Column(
      children: List.generate(
        3,
        (index) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: Container(
            height: 84,
            decoration: BoxDecoration(
              color: surfaceVariant,
              borderRadius: BorderRadius.circular(AppRadius.lg),
            ),
          ),
        ),
      ),
    );
  }
}

class _ActivityErrorView extends StatelessWidget {
  const _ActivityErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return EmptyStateView(
      icon: LucideIcons.circleAlert,
      title: 'Terjadi Kesalahan',
      description: message,
      actionLabel: 'Coba Lagi',
      onAction: onRetry,
    );
  }
}
