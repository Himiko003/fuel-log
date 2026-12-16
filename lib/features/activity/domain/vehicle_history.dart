import 'dart:math' as math;

import '../../../core/utils/fuel_efficiency.dart';
import 'activity_item.dart';
import 'activity_query.dart';

/// One vehicle, all dates. Build intervals before slicing by their closing date.
class VehicleHistory {
  VehicleHistory(List<ActivityItem> items, int initialOdometer)
    : _items = List.of(items)
        ..sort((a, b) {
          final time = a.loggedAt.compareTo(b.loggedAt);
          if (time != 0) return time;
          final km = a.odometer.compareTo(b.odometer);
          return km != 0 ? km : a.id.compareTo(b.id);
        }),
      currentOdometer = items.fold<int>(
        initialOdometer,
        (m, i) => math.max(m, i.odometer),
      ),
      _intervals = FuelEfficiencyCalculator.calculateIntervals([
        for (final item in items.whereType<FuelActivityItem>())
          FuelLogSample(
            id: item.id,
            loggedAt: item.loggedAt,
            odometer: item.odometer,
            volumeLiters: item.volumeLiters,
            isFullTank: item.isFullTank,
            totalCost: item.totalCost,
          ),
      ]).toList()..sort((a, b) => a.endDate.compareTo(b.endDate));

  final List<ActivityItem> _items;
  final List<FuelEfficiencyInterval> _intervals;
  final int currentOdometer;
  DateTime? get firstDate => _items.firstOrNull?.loggedAt;
  DateTime? get lastDate => _items.lastOrNull?.loggedAt;

  // Locate each boundary without rescanning all preceding months.
  static int _lowerBound<T>(
    List<T> rows,
    DateTime day,
    DateTime Function(T) date,
  ) {
    var left = 0, right = rows.length;
    while (left < right) {
      final mid = (left + right) ~/ 2;
      if (date(rows[mid]).isBefore(day)) {
        left = mid + 1;
      } else {
        right = mid;
      }
    }
    return left;
  }

  PeriodMetrics between(DateTime start, DateTime end) {
    if (end.isBefore(start)) throw ArgumentError('Invalid period');
    int logAt(DateTime d) => _lowerBound(_items, d, (i) => i.loggedAt);
    int intervalAt(DateTime d) => _lowerBound(_intervals, d, (i) => i.endDate);
    final first = logAt(start);
    final rows = _items.sublist(first, logAt(end));
    int? distance;
    if (rows.isNotEmpty && (first > 0 || rows.length >= 2)) {
      final prior = first > 0
          ? _items[first - 1].odometer
          : rows.map((r) => r.odometer).reduce(math.min);
      distance = math.max(
        0,
        rows.map((r) => r.odometer).reduce(math.max) - prior,
      );
    }
    return PeriodMetrics._(
      rows,
      distance,
      _intervals.sublist(intervalAt(start), intervalAt(end)),
    );
  }
}

/// Shared calendar statistics for Dashboard and Insights.
class PeriodMetrics {
  PeriodMetrics._(
    List<ActivityItem> rows,
    this.recordedDistanceKm,
    List<FuelEfficiencyInterval> intervals,
  ) : items = List.unmodifiable(rows),
      expenses = ActivityQueryProcessor.summarize(rows),
      purchasedLiters = rows.whereType<FuelActivityItem>().fold<double>(
        0,
        (sum, f) => sum + f.volumeLiters,
      ),
      intervalCount = intervals.length,
      intervalDistanceKm = intervals.fold<int>(
        0,
        (sum, i) => sum + i.distanceKm,
      ),
      consumedLiters = intervals.fold<double>(
        0,
        (sum, i) => sum + i.totalFuelLiters,
      ),
      intervalCost = intervals.fold<double>(0, (sum, i) => sum + i.totalCost);

  final List<ActivityItem> items;
  final ActivitySummary expenses;
  final int? recordedDistanceKm;
  final double purchasedLiters;
  final int intervalCount;
  final int intervalDistanceKm;
  final double consumedLiters;
  final double intervalCost;
  double? get kmPerLiter =>
      consumedLiters > 0 ? intervalDistanceKm / consumedLiters : null;
  double? get fuelCostPerKm => intervalDistanceKm > 0 && intervalCost > 0
      ? intervalCost / intervalDistanceKm
      : null;
  // Use actual receipt totals, including any rounding differences.
  double? get averagePricePerLiter =>
      purchasedLiters > 0 ? expenses.totalFuelExpense / purchasedLiters : null;
}
