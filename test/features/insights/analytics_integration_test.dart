import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_log/core/database/app_database.dart';
import 'package:fuel_log/core/database/tables/service_logs_table.dart';
import 'package:fuel_log/core/database/tables/vehicles_table.dart';
import 'package:fuel_log/core/providers/database_provider.dart';
import 'package:fuel_log/core/providers/preferences_provider.dart';
import 'package:fuel_log/features/activity/data/activity_repository.dart';
import 'package:fuel_log/features/activity/domain/activity_filter.dart';
import 'package:fuel_log/features/activity/domain/activity_query.dart';
import 'package:fuel_log/features/dashboard/data/dashboard_repository.dart';
import 'package:fuel_log/features/fuel_log/data/fuel_log_repository.dart';
import 'package:fuel_log/features/garage/data/vehicle_repository.dart';
import 'package:fuel_log/features/garage/presentation/providers/vehicle_providers.dart';
import 'package:fuel_log/features/insights/data/analytics_repository.dart';
import 'package:fuel_log/features/insights/domain/analytics_aggregator.dart';
import 'package:fuel_log/features/insights/domain/analytics_period.dart';
import 'package:fuel_log/features/insights/presentation/providers/analytics_providers.dart';
import 'package:fuel_log/features/service_log/data/service_log_repository.dart';

void main() {
  late AppDatabase db;
  late FuelLogRepository fuel;
  late ServiceLogRepository service;
  late ActivityRepository activity;
  late AnalyticsRepository analytics;
  late Vehicle vehicle;
  final month = DateTime(2024, 5);
  const period = AnalyticsPeriod(AnalyticsPreset.currentMonth);
  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    fuel = FuelLogRepository(db);
    service = ServiceLogRepository(db);
    activity = ActivityRepository(
      fuelLogRepository: fuel,
      serviceLogRepository: service,
    );
    analytics = AnalyticsRepository(activity);
    await VehicleRepository(db).createVehicle(
      name: 'Vario',
      type: VehicleType.motorcycle,
      initialOdometer: 52000,
    );
    vehicle = await db.select(db.vehicles).getSingle();
  });
  tearDown(() => db.close());
  Future<int> fill(
    int day,
    int km,
    double liters, {
    bool full = true,
    int? vehicleId,
  }) => fuel.createFuelLog(
    vehicleId: vehicleId ?? vehicle.id,
    loggedAt: DateTime(2024, 5, day),
    odometer: km,
    volumeLiters: liters,
    pricePerLiter: 12500,
    totalCost: liters * 12500,
    isFullTank: full,
  );
  Future<int> maintain(int day, int km, double cost) =>
      service.createServiceLog(
        vehicleId: vehicle.id,
        loggedAt: DateTime(2024, 5, day),
        odometer: km,
        category: ServiceCategory.oil,
        title: 'Oli',
        totalCost: cost,
      );
  Stream<AnalyticsReport> watch() => analytics.watchAnalytics(
    vehicleId: vehicle.id,
    initialOdometer: vehicle.initialOdometer,
    period: period,
    reference: month,
  );
  test(
    'reference dataset reconciles with Dashboard and date-filtered Activity',
    () async {
      await fill(1, 52000, 5);
      await fill(5, 52100, 2, full: false);
      await fill(10, 52250, 4);
      await maintain(12, 52300, 150000);
      await maintain(13, 52300, 0);
      final report = await watch().first;
      final s = report.summary;
      final m = s.metrics;
      final e = m.expenses;
      expect(e.totalFuelExpense, 137500);
      expect(e.totalServiceExpense, 150000);
      expect(e.combinedExpense, 287500);
      expect(s.fuelShare, closeTo(47.83, 0.005));
      expect(s.serviceShare, closeTo(52.17, 0.005));
      expect(m.purchasedLiters, 11);
      expect(m.averagePricePerLiter, 12500);
      expect(m.recordedDistanceKm, 300);
      expect(s.currentOdometer, 52300);
      expect(m.intervalDistanceKm, 250);
      expect(m.consumedLiters, 6);
      expect(m.kmPerLiter, closeTo(41.6667, 0.001));
      expect(m.fuelCostPerKm, 300);
      expect((e.fuelCount, e.serviceCount, e.totalCount), (3, 2, 5));
      expect((s.fullCount, s.partialCount, m.intervalCount), (2, 1, 1));
      expect(s.averageServiceExpense, 75000);
      final home = await DashboardRepository(db)
          .watchDashboardSummary(vehicle: vehicle, selectedMonth: month)
          .first;
      final feed = ActivityQueryProcessor.summarize(
        ActivityQueryProcessor.filterByDateRange(
          await activity.getActivitiesByVehicle(vehicle.id),
          const ActivityDateRange.currentMonth(),
          now: month,
        ),
      );
      expect(
        [
          home.monthlyFuelExpense,
          home.monthlyServiceExpense,
          home.monthlyTotalExpense,
        ],
        [e.totalFuelExpense, e.totalServiceExpense, e.combinedExpense],
      );
      expect(
        [
          feed.totalFuelExpense,
          feed.totalServiceExpense,
          feed.combinedExpense,
          feed.totalCount,
        ],
        [
          e.totalFuelExpense,
          e.totalServiceExpense,
          e.combinedExpense,
          e.totalCount,
        ],
      );
      expect(home.recordedDistanceKm, m.recordedDistanceKm);
      expect(home.fuelEfficiencyKmPerLiter, m.kmPerLiter);
      expect(home.fuelCostPerKm, m.fuelCostPerKm);
      expect(home.currentOdometer, s.currentOdometer);
      expect(home.monthlyFuelVolumeLiters, m.purchasedLiters);
    },
  );
  test(
    'prior month anchor is necessary, later service only affects snapshot',
    () async {
      await fill(0, 52000, 5);
      await fill(2, 52100, 2);
      await maintain(35, 52500, 150000);
      final home = await DashboardRepository(db)
          .watchDashboardSummary(vehicle: vehicle, selectedMonth: month)
          .first;
      final s = (await watch().first).summary;
      expect(home.monthlyTotalExpense, 25000);
      expect(home.fuelEfficiencyKmPerLiter, 50);
      expect(home.recordedDistanceKm, 100);
      expect(home.currentOdometer, 52500);
      expect(s.metrics.kmPerLiter, home.fuelEfficiencyKmPerLiter);
      expect(s.metrics.recordedDistanceKm, home.recordedDistanceKm);
      expect(s.currentOdometer, home.currentOdometer);
      expect(s.metrics.expenses.serviceCount, 0);
    },
  );
  test('same subscription reflects every create, edit and delete with reconciliation', () async {
    final stream = StreamIterator(
      watch()
          .map(
            (r) => (
              r.summary.metrics.expenses.combinedExpense,
              r.summary.currentOdometer,
            ),
          )
          .distinct(),
    );
    addTearDown(stream.cancel);
    Future<void> next(double amount, int km) async {
      expect(
        await stream.moveNext().timeout(const Duration(seconds: 5)),
        isTrue,
      );
      expect(stream.current, (amount, km));
    }

    await next(0, 52000);
    final f = await fill(1, 52100, 2);
    await next(25000, 52100);
    await fuel.updateFuelLog(
      id: f,
      vehicleId: vehicle.id,
      loggedAt: month,
      odometer: 52150,
      totalCost: 30001,
      pricePerLiter: 12500,
      volumeLiters: 2.4,
      isFullTank: true,
    );
    await next(30001, 52150);
    final id = await maintain(2, 52200, 10000);
    await next(40001, 52200);
    await service.updateServiceLog(
      id: id,
      vehicleId: vehicle.id,
      loggedAt: DateTime(2024, 5, 2),
      odometer: 52250,
      totalCost: 0,
      category: ServiceCategory.oil,
      title: 'Garansi',
    );
    await next(30001, 52250);
    await service.deleteServiceLog(id: id, vehicleId: vehicle.id);
    await next(30001, 52150);
    await fuel.deleteFuelLog(id: f, vehicleId: vehicle.id);
    await next(0, 52000);
  });
  test(
    'providers isolate vehicles immediately, share series and change periods',
    () async {
      final second = await VehicleRepository(
        db,
      ).createVehicle(name: 'Car', type: VehicleType.car, initialOdometer: 5);
      await fill(1, 52000, 5);
      await fill(2, 10, 1, vehicleId: second);
      final c = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          analyticsReferenceDateProvider.overrideWithValue(month),
        ],
      );
      addTearDown(c.dispose);
      final events = StreamController<AsyncValue<AnalyticsReport?>>.broadcast(
        sync: false,
      );
      addTearDown(events.close);
      c.listen(
        activeVehicleAnalyticsProvider,
        (_, value) => events.add(value),
        fireImmediately: true,
      );
      Future<AnalyticsReport> ready() async {
        final current = c.read(activeVehicleAnalyticsProvider);
        final result = current.isLoading
            ? await events.stream
                  .firstWhere((v) => !v.isLoading)
                  .timeout(const Duration(seconds: 5))
            : current;
        return result.requireValue!;
      }

      expect(c.read(activeVehicleAnalyticsProvider).isLoading, isTrue);
      expect((await ready()).summary.metrics.expenses.combinedExpense, 62500);
      final seen = <double>[];
      final sub = events.stream.listen((v) {
        final s = v.value?.summary;
        if (s != null) seen.add(s.metrics.expenses.combinedExpense);
      });
      await c.read(activeVehicleIdProvider.notifier).setActiveVehicleId(second);
      expect((await ready()).summary.currentOdometer, 10);
      expect(seen, isNot(contains(62500)));
      await sub.cancel();
      expect(
        c
            .read(analyticsSummaryProvider)
            .requireValue!
            .metrics
            .expenses
            .combinedExpense,
        12500,
      );
      expect(
        c.read(expenseSeriesProvider).requireValue!.single.value.fuelCount,
        1,
      );
      expect(c.read(distanceSeriesProvider).requireValue!.single.value, isNull);
      expect(
        c.read(efficiencySeriesProvider).requireValue!.single.value.kmPerLiter,
        isNull,
      );
      expect(
        c.read(fuelPriceVolumeSeriesProvider).requireValue!.single.value.volume,
        1,
      );
      expect(c.read(serviceCategoryBreakdownProvider).requireValue, isEmpty);
      expect(c.read(periodComparisonProvider).requireValue, isNotNull);
      c
          .read(selectedAnalyticsPeriodProvider.notifier)
          .select(const AnalyticsPeriod(AnalyticsPreset.previousMonth));
      expect((await ready()).summary.isEmpty, isTrue);
      expect(
        c.read(expenseSeriesProvider).requireValue!.single.month,
        '2024-04',
      );
    },
  );
  test(
    'vehicle errors propagate and no vehicle yields a distinct empty state',
    () async {
      for (final fail in [false, true]) {
        final c = ProviderContainer(
          overrides: [
            vehiclesStreamProvider.overrideWith(
              (ref) => fail
                  ? Stream.error(StateError('QA'))
                  : Stream.value(<Vehicle>[]),
            ),
          ],
          retry: (_, _) => null,
        );
        final sub = c.listen(activeVehicleAnalyticsProvider, (_, _) {});
        try {
          if (fail) {
            await expectLater(
              c.read(vehiclesStreamProvider.future),
              throwsStateError,
            );
          } else {
            await c.read(vehiclesStreamProvider.future);
          }
          final state = c.read(activeVehicleAnalyticsProvider);
          if (fail) {
            expect(state.hasError, isTrue);
          } else {
            expect(state.requireValue, isNull);
          }
        } finally {
          sub.close();
          c.dispose();
        }
      }
    },
  );
}
