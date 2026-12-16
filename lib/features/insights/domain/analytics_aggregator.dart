import '../../activity/domain/vehicle_history.dart';
import 'analytics_period.dart';
import 'analytics_summary.dart';

/// Calendar identity stays stable when only part of a month is selected.
class AnalyticsMonth {
  const AnalyticsMonth(this.window, this.metrics, this.isPartial);
  final CalendarWindow window;
  final PeriodMetrics metrics;
  final bool isPartial;
  String get key =>
      '${window.start.year.toString().padLeft(4, '0')}-${window.start.month.toString().padLeft(2, '0')}';
}

class AnalyticsReport {
  AnalyticsReport(
    this.window,
    this.summary,
    List<AnalyticsMonth> buckets,
    this.comparison, {
    required this.hasHistory,
  }) : months = List.unmodifiable(buckets);
  final bool hasHistory;
  final CalendarWindow? window;
  final AnalyticsSummary summary;
  final List<AnalyticsMonth> months;
  final PeriodComparison? comparison;
}

abstract final class AnalyticsAggregator {
  static AnalyticsReport build(
    VehicleHistory history,
    AnalyticsPeriod period,
    DateTime reference,
  ) {
    final now = reference.toLocal();
    final range = period.resolve(
      now,
      first: history.firstDate,
      last: history.lastDate,
    );
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final metrics = history.between(
      range?.start ?? tomorrow,
      range?.endExclusive ?? tomorrow,
    );
    final months = <AnalyticsMonth>[];
    if (range != null) {
      var start = range.start;
      while (start.isBefore(range.endExclusive)) {
        final next = DateTime(start.year, start.month + 1);
        final end = next.isAfter(range.endExclusive)
            ? range.endExclusive
            : next;
        final window = (start: start, endExclusive: end);
        months.add(
          AnalyticsMonth(
            window,
            window == range ? metrics : history.between(start, end),
            start.day != 1 || end != next || end.isAfter(tomorrow),
          ),
        );
        start = end;
      }
    }
    final windows = period.compare(now);
    PeriodMetrics lookup(CalendarWindow w) =>
        w == range ? metrics : history.between(w.start, w.endExclusive);
    return AnalyticsReport(
      range,
      AnalyticsSummary.from(metrics, history.currentOdometer),
      months,
      windows == null
          ? null
          : PeriodComparison(
              windows,
              lookup(windows.current),
              lookup(windows.previous),
            ),
      hasHistory: history.firstDate != null,
    );
  }
}
