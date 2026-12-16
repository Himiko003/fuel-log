import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../activity/domain/vehicle_history.dart';
import '../../../activity/presentation/providers/activity_providers.dart';
import '../../../garage/presentation/providers/vehicle_providers.dart';
import '../../data/analytics_repository.dart';
import '../../domain/analytics_aggregator.dart';
import '../../domain/analytics_period.dart';

final analyticsRepositoryProvider = Provider<AnalyticsRepository>(
  (ref) => AnalyticsRepository(ref.watch(activityRepositoryProvider)),
);

class SelectedAnalyticsPeriodNotifier extends Notifier<AnalyticsPeriod> {
  @override
  AnalyticsPeriod build() =>
      const AnalyticsPeriod(AnalyticsPreset.currentMonth);
  void select(AnalyticsPeriod period) => state = period;
}

final selectedAnalyticsPeriodProvider =
    NotifierProvider<SelectedAnalyticsPeriodNotifier, AnalyticsPeriod>(
      SelectedAnalyticsPeriodNotifier.new,
    );

final analyticsReferenceDateProvider = Provider.autoDispose<DateTime>((ref) {
  final now = DateTime.now();
  final timer = Timer(
    DateTime(now.year, now.month, now.day + 1).difference(now),
    () => ref.invalidateSelf(),
  );
  ref.onDispose(timer.cancel);
  return now;
});

typedef _Scope = ({int id, int initial});
final analyticsHistoryProvider = StreamProvider.autoDispose
    .family<VehicleHistory, _Scope>(
      (ref, scope) => ref
          .watch(analyticsRepositoryProvider)
          .watchHistory(vehicleId: scope.id, initialOdometer: scope.initial),
    );

/// No selection is AsyncData(null). A selected vehicle with no transactions
/// has a non-null report and summary.isEmpty. Family keys prevent stale data.
final activeVehicleAnalyticsProvider =
    Provider.autoDispose<AsyncValue<AnalyticsReport?>>((ref) {
      final vehicles = ref.watch(vehiclesStreamProvider);
      if (vehicles.hasError) {
        return AsyncError(vehicles.error!, vehicles.stackTrace!);
      }
      if (vehicles.isLoading) return const AsyncLoading();
      final vehicle = ref.watch(activeVehicleProvider);
      if (vehicle == null) return const AsyncData(null);
      final history = ref.watch(
        analyticsHistoryProvider((
          id: vehicle.id,
          initial: vehicle.initialOdometer,
        )),
      );
      final period = ref.watch(selectedAnalyticsPeriodProvider);
      final reference = ref.watch(analyticsReferenceDateProvider);
      return history.whenData(
        (h) => AnalyticsAggregator.build(h, period, reference),
      );
    });

Provider<AsyncValue<T?>> _select<T>(T Function(AnalyticsReport) read) =>
    Provider.autoDispose(
      (ref) => ref
          .watch(activeVehicleAnalyticsProvider)
          .whenData((r) => r == null ? null : read(r)),
    );

final analyticsSummaryProvider = _select((r) => r.summary);
final serviceCategoryBreakdownProvider = _select((r) => r.summary.services);
final periodComparisonProvider = _select((r) => r.comparison);

Provider<AsyncValue<List<({String month, T value})>?>> _series<T>(
  T Function(PeriodMetrics) read,
) => _select(
  (r) => List<({String month, T value})>.unmodifiable([
    for (final m in r.months) (month: m.key, value: read(m.metrics)),
  ]),
);

final expenseSeriesProvider = _series((m) => m.expenses);
final efficiencySeriesProvider = _series(
  (m) => (
    kmPerLiter: m.kmPerLiter,
    costPerKm: m.fuelCostPerKm,
    distanceKm: m.intervalDistanceKm,
    liters: m.consumedLiters,
    count: m.intervalCount,
  ),
);
final fuelPriceVolumeSeriesProvider = _series(
  (m) => (
    price: m.averagePricePerLiter,
    volume: m.purchasedLiters,
    frequency: m.expenses.fuelCount,
  ),
);
final distanceSeriesProvider = _series((m) => m.recordedDistanceKm);
