import '../../../core/database/tables/service_logs_table.dart';
import '../../activity/domain/activity_item.dart';
import '../../activity/domain/vehicle_history.dart';
import 'analytics_period.dart';

typedef ServiceBreakdown = ({int count, double expense, double? percentage});

/// A null name identifies an unrecorded type, distinct from any custom label.
typedef FuelTypeKey = ({String? recordedName});

class AnalyticsSummary {
  AnalyticsSummary._(
    this.metrics,
    this.currentOdometer,
    this.fullCount,
    this.fuelByType,
    this.services,
  );
  factory AnalyticsSummary.from(PeriodMetrics metrics, int odometer) {
    final types = <FuelTypeKey, double>{};
    final counts = <ServiceCategory, int>{};
    final costs = <ServiceCategory, double>{};
    var full = 0;
    for (final row in metrics.items) {
      switch (row) {
        case FuelActivityItem():
          if (row.isFullTank) full++;
          final name = row.fuelType;
          final key = (
            recordedName: name == null || name.trim().isEmpty ? null : name,
          );
          types[key] = (types[key] ?? 0) + row.totalCost;
        case ServiceActivityItem():
          final category = row.log.category;
          counts[category] = (counts[category] ?? 0) + 1;
          costs[category] = (costs[category] ?? 0) + row.totalCost;
      }
    }
    final ordered = counts.keys.toList()
      ..sort((a, b) {
        final byCount = counts[b]!.compareTo(counts[a]!);
        return byCount != 0 ? byCount : a.name.compareTo(b.name);
      });
    final total = metrics.expenses.totalServiceExpense;
    return AnalyticsSummary._(
      metrics,
      odometer,
      full,
      Map.unmodifiable(types),
      Map.unmodifiable({
        for (final c in ordered)
          c: (
            count: counts[c]!,
            expense: costs[c]!,
            percentage: total > 0 ? costs[c]! / total * 100 : null,
          ),
      }),
    );
  }
  final PeriodMetrics metrics;
  final int currentOdometer;
  final int fullCount;
  final Map<FuelTypeKey, double> fuelByType;
  final Map<ServiceCategory, ServiceBreakdown> services;
  int get partialCount => metrics.expenses.fuelCount - fullCount;
  bool get isEmpty => metrics.expenses.totalCount == 0;
  double? get averageServiceExpense => metrics.expenses.serviceCount == 0
      ? null
      : metrics.expenses.totalServiceExpense / metrics.expenses.serviceCount;
  double? get fuelShare => metrics.expenses.combinedExpense > 0
      ? metrics.expenses.fuelPercentage
      : null;
  double? get serviceShare => metrics.expenses.combinedExpense > 0
      ? metrics.expenses.servicePercentage
      : null;
  List<ServiceCategory> get mostFrequentCategories => List.unmodifiable(
    services.keys.takeWhile(
      (c) => services[c]!.count == services.values.first.count,
    ),
  );
}

enum ChangeDirection { increase, decrease, unchanged }

class MetricChange {
  const MetricChange._(this.difference, this.percentage);
  final double difference;
  final double? percentage;
  ChangeDirection get direction => difference == 0
      ? ChangeDirection.unchanged
      : difference > 0
      ? ChangeDirection.increase
      : ChangeDirection.decrease;
  static MetricChange? between(num? current, num? previous) {
    if (current == null || previous == null) return null;
    final delta = current.toDouble() - previous.toDouble();
    if (!delta.isFinite) return null;
    final percent = previous == 0 ? null : delta / previous * 100;
    return MetricChange._(
      delta,
      percent != null && percent.isFinite ? percent : null,
    );
  }
}

class PeriodComparison {
  const PeriodComparison(this.windows, this.current, this.previous);
  final ComparisonWindows windows;
  final PeriodMetrics current;
  final PeriodMetrics previous;
  MetricChange? compare(num? Function(PeriodMetrics) metric) =>
      MetricChange.between(metric(current), metric(previous));
}
