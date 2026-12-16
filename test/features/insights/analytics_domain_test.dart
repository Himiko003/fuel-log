import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_log/core/database/app_database.dart';
import 'package:fuel_log/core/database/tables/service_logs_table.dart';
import 'package:fuel_log/features/activity/domain/activity_item.dart';
import 'package:fuel_log/features/activity/domain/vehicle_history.dart';
import 'package:fuel_log/features/insights/domain/analytics_aggregator.dart';
import 'package:fuel_log/features/insights/domain/analytics_period.dart';
import 'package:fuel_log/features/insights/domain/analytics_summary.dart';

FuelActivityItem fuel(
  int id,
  DateTime date,
  int km, {
  double liters = 1,
  double cost = 10000,
  bool full = true,
  String? type,
}) => FuelActivityItem(
  FuelLog(
    id: id,
    vehicleId: 1,
    loggedAt: date,
    odometer: km,
    pricePerLiter: 10000,
    totalCost: cost,
    volumeLiters: liters,
    isFullTank: full,
    createdAt: date,
    updatedAt: date,
    fuelType: type,
  ),
);
ServiceActivityItem service(
  int id,
  DateTime date,
  int km,
  ServiceCategory category, [
  double cost = 0,
]) => ServiceActivityItem(
  ServiceLog(
    id: id,
    vehicleId: 1,
    loggedAt: date,
    odometer: km,
    category: category,
    title: 'QA',
    totalCost: cost,
    createdAt: date,
    updatedAt: date,
  ),
);

void main() {
  final now = DateTime(2024, 3, 15, 16);
  const current = AnalyticsPeriod(AnalyticsPreset.currentMonth);
  const all = AnalyticsPeriod(AnalyticsPreset.allDates);
  AnalyticsReport report(
    List<ActivityItem> items, [
    AnalyticsPeriod period = current,
  ]) => AnalyticsAggregator.build(VehicleHistory(items, 0), period, now);
  test('all presets use calendar months including January rollover', () {
    final day = DateTime(2024, 1, 12);
    for (final entry in {
      AnalyticsPreset.currentMonth: 1,
      AnalyticsPreset.last3Months: 3,
      AnalyticsPreset.last6Months: 6,
      AnalyticsPreset.last12Months: 12,
    }.entries) {
      final window = AnalyticsPeriod(entry.key).resolve(day)!;
      expect(window.start, DateTime(2024, 2 - entry.value));
      expect(window.endExclusive, DateTime(2024, 2));
    }
    const previous = AnalyticsPeriod(AnalyticsPreset.previousMonth);
    expect(previous.resolve(day)!.start, DateTime(2023, 12));
    expect(previous.compare(day)!.previous, (
      start: DateTime(2023, 11),
      endExclusive: DateTime(2023, 12),
    ));
  });
  test('custom leap day includes both endpoints, excludes next midnight', () {
    final range = AnalyticsPeriod.custom(
      DateTime(2024, 2, 29, 10),
      DateTime(2024, 3, 1),
    );
    final r = report([
      fuel(1, DateTime(2024, 2, 28, 23, 59), 1),
      fuel(2, DateTime(2024, 2, 29), 2),
      fuel(3, DateTime(2024, 3, 1, 23, 59, 59, 999), 3),
      fuel(4, DateTime(2024, 3, 2), 4),
    ], range);
    expect(r.months.map((m) => m.key), ['2024-02', '2024-03']);
    expect(r.months.every((m) => m.isPartial), isTrue);
    expect(r.summary.metrics.expenses.fuelCount, 2);
    expect(r.summary.metrics.recordedDistanceKm, 2);
    expect(r.summary.currentOdometer, 4);
    expect(r.comparison!.windows.previous.start, DateTime(2024, 2, 27));
    expect(
      () => AnalyticsPeriod.custom(now, DateTime(2024, 2)),
      throwsArgumentError,
    );
    expect(
      AnalyticsPeriod.custom(DateTime(2025), DateTime(2025)).compare(now),
      isNull,
    );
  });
  test(
    'all dates fills gaps, uses immutable results and reconciles buckets',
    () {
      final r = report([
        service(1, DateTime(2024, 3), 250, ServiceCategory.oil, 60),
        fuel(1, DateTime(2023, 12), 100),
        fuel(2, DateTime(2024, 3), 200),
      ], all);
      expect(r.months.map((m) => m.key), [
        '2023-12',
        '2024-01',
        '2024-02',
        '2024-03',
      ]);
      expect(r.months.map((m) => m.metrics.recordedDistanceKm), [
        null,
        null,
        null,
        150,
      ]);
      expect(r.months.map((m) => m.metrics.kmPerLiter), [
        null,
        null,
        null,
        100,
      ]);
      expect(r.months.map((m) => m.metrics.expenses.combinedExpense), [
        10000,
        0,
        0,
        10060,
      ]);
      expect(
        r.months.fold<double>(
          0,
          (s, m) => s + m.metrics.expenses.combinedExpense,
        ),
        r.summary.metrics.expenses.combinedExpense,
      );
      expect(
        r.months.fold<double>(0, (s, m) => s + m.metrics.purchasedLiters),
        r.summary.metrics.purchasedLiters,
      );
      expect(r.comparison, isNull);
      expect(r.months.clear, throwsUnsupportedError);
    },
  );
  test('empty, single observation, equal odometers and partial-only have distinct states', () {
    expect(report([], all).months, isEmpty);
    final empty = report(
      [],
      const AnalyticsPeriod(AnalyticsPreset.last6Months),
    );
    expect(empty.months, hasLength(6));
    expect(empty.months.last.isPartial, isTrue);
    expect(empty.summary.isEmpty, isTrue);
    expect(empty.summary.fuelShare, isNull);
    expect(empty.summary.mostFrequentCategories, isEmpty);
    expect(empty.summary.averageServiceExpense, isNull);
    expect(empty.summary.metrics.averagePricePerLiter, isNull);
    final rows = [fuel(1, now, 100, full: false)];
    expect(report(rows).summary.metrics.recordedDistanceKm, isNull);
    rows.add(fuel(2, now, 100, full: false));
    final m = report(rows).summary.metrics;
    expect(m.recordedDistanceKm, 0);
    expect(m.kmPerLiter, isNull);
    expect(m.fuelCostPerKm, isNull);
  });
  test('full intervals cross years, exclude opening purchase and weight by distance and volume', () {
    final r = report([
      fuel(1, DateTime(2023, 12), 0, liters: 5),
      fuel(2, DateTime(2024, 2), 40, liters: 2, cost: 20000, full: false),
      fuel(3, DateTime(2024, 3, 1), 100, liters: 3, cost: 30000),
      fuel(4, DateTime(2024, 3, 2), 300, liters: 4, cost: 40000),
      service(1, now, 350, ServiceCategory.oil, 80000),
    ]);
    final m = r.summary.metrics;
    expect(m.intervalCount, 2);
    expect(m.intervalDistanceKm, 300);
    expect(m.purchasedLiters, 7);
    expect(m.consumedLiters, 9);
    expect(m.kmPerLiter, closeTo(300 / 9, 1e-9));
    expect(m.fuelCostPerKm, 300);
    expect(m.recordedDistanceKm, 310);
    expect(m.expenses.totalFuelExpense, 70000);
  });
  test(
    'weighted receipt price and nullable type preserve custom identities',
    () {
      final r = report([
        fuel(1, now, 10, liters: 1.25, cost: 12501),
        fuel(2, now, 20, liters: 3.75, cost: 45000, type: 'Racing X'),
        fuel(3, now, 30, type: 'racing x'),
      ]).summary;
      expect(r.metrics.averagePricePerLiter, 67501 / 6);
      expect(r.fuelByType[(recordedName: null)], 12501);
      expect(r.fuelByType[(recordedName: 'Racing X')], 45000);
      expect(r.fuelByType, hasLength(3));
      expect(r.fuelByType.clear, throwsUnsupportedError);
    },
  );
  test('free service counts in averages, frequency ranks and shares', () {
    final list = [
      service(1, now, 10, ServiceCategory.tire),
      service(2, now, 10, ServiceCategory.oil),
    ];
    final zero = report(list).summary;
    expect(zero.services.values.first.percentage, isNull);
    expect(zero.averageServiceExpense, 0);
    expect(zero.mostFrequentCategories, [
      ServiceCategory.oil,
      ServiceCategory.tire,
    ]);
    list.add(service(3, now, 10, ServiceCategory.tire, 60000));
    final result = report(list).summary;
    expect(result.mostFrequentCategories, [ServiceCategory.tire]);
    expect(result.services[ServiceCategory.tire]!.percentage, 100);
    expect(result.averageServiceExpense, 20000);
  });
  test('partial month compares matched days and clips shorter February', () {
    final bounds = current.compare(DateTime(2024, 3, 30))!;
    expect(bounds.current.endExclusive, DateTime(2024, 3, 30));
    expect(bounds.previous.endExclusive, DateTime(2024, 3));
    final rolling = const AnalyticsPeriod(AnalyticsPreset.last3Months)
        .compare(now)!;
    expect(rolling.previous, (
      start: DateTime(2023, 10),
      endExclusive: DateTime(2023, 12, 16),
    ));
    final r = report([
      fuel(1, DateTime(2024, 2, 15), 1),
      fuel(2, DateTime(2024, 2, 16), 2),
      fuel(3, now, 3, cost: 15000),
    ]);
    final change = r.comparison!.compare((m) => m.expenses.combinedExpense)!;
    expect(change.direction, ChangeDirection.increase);
    expect(change.difference, 5000);
    expect(change.percentage, 50);
    expect(MetricChange.between(0, 10)!.direction, ChangeDirection.decrease);
    expect(MetricChange.between(0, 0)!.direction, ChangeDirection.unchanged);
    expect(MetricChange.between(1, 0)!.percentage, isNull);
    expect(MetricChange.between(null, 1), isNull);
    expect(MetricChange.between(double.infinity, 2), isNull);
  });
  test('10,000 synthetic observations, 120+ months reconcile without double counting', () {
    final rows = List<ActivityItem>.generate(10000, (i) {
      final date = DateTime(2010, 1, 1 + i ~/ 2);
      return i % 4 == 3
          ? service(i, date, i, ServiceCategory.oil, 50)
          : fuel(i, date, i);
    });
    final timer = Stopwatch()..start();
    final r = report(rows.reversed.toList(), all);
    timer.stop();
    // ignore: avoid_print
    print(
      '10k aggregate: ${timer.elapsedMilliseconds} ms, ${r.months.length} buckets',
    );
    expect(r.months.length, greaterThan(120));
    expect(r.summary.metrics.expenses.totalCount, 10000);
    expect(r.summary.metrics.expenses.combinedExpense, 75125000);
    expect(
      r.months.fold<int>(0, (s, m) => s + (m.metrics.recordedDistanceKm ?? 0)),
      9999,
    );
    expect(r.months.fold<int>(0, (s, m) => s + m.metrics.intervalCount), 7499);
  });
}
