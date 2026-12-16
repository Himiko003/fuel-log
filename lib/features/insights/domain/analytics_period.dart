import '../../activity/domain/activity_filter.dart';

enum AnalyticsPreset {
  currentMonth,
  previousMonth,
  last3Months,
  last6Months,
  last12Months,
  allDates,
  custom,
}

typedef CalendarWindow = ({DateTime start, DateTime endExclusive});
typedef ComparisonWindows = ({CalendarWindow current, CalendarWindow previous});

class AnalyticsPeriod {
  const AnalyticsPeriod(this.preset)
    : assert(preset != AnalyticsPreset.custom),
      _custom = null;
  AnalyticsPeriod.custom(DateTime start, DateTime end)
    : preset = AnalyticsPreset.custom,
      _custom = ActivityDateRange.custom(
        start: start.toLocal(),
        end: end.toLocal(),
      ) {
    if (_day(start.toLocal()).isAfter(_day(end.toLocal()))) {
      throw ArgumentError('End day precedes start day');
    }
  }
  final AnalyticsPreset preset;
  final ActivityDateRange? _custom;
  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
  int get _months => switch (preset) {
    AnalyticsPreset.last3Months => 3,
    AnalyticsPreset.last6Months => 6,
    AnalyticsPreset.last12Months => 12,
    _ => 1,
  };

  CalendarWindow? resolve(
    DateTime reference, {
    DateTime? first,
    DateTime? last,
  }) {
    final now = reference.toLocal();
    if (preset == AnalyticsPreset.allDates) {
      if (first == null || last == null) return null;
      return (
        start: DateTime(first.year, first.month),
        endExclusive: DateTime(last.year, last.month + 1),
      );
    }
    final range = switch (preset) {
      AnalyticsPreset.custom =>
        _custom ?? (throw ArgumentError('Missing custom bounds')),
      AnalyticsPreset.previousMonth => const ActivityDateRange.previousMonth(),
      _ => const ActivityDateRange.currentMonth(),
    };
    final (a, b) = range.resolveBounds(now: now);
    return (
      start: _months == 1 ? a! : DateTime(now.year, now.month + 1 - _months),
      endExclusive: b!,
    );
  }

  /// Complete presets compare adjacent blocks. Incomplete blocks end on the
  /// same local day in their final months, clipped to the shorter month.
  ComparisonWindows? compare(DateTime reference) {
    if (preset == AnalyticsPreset.allDates) return null;
    final now = reference.toLocal();
    final window = resolve(now)!;
    final next = DateTime(now.year, now.month, now.day + 1);
    final start = window.start;
    if (!start.isBefore(next)) return null;
    if (preset == AnalyticsPreset.custom) {
      final end = window.endExclusive.isAfter(next)
          ? next
          : window.endExclusive;
      DateTime utcDay(DateTime d) => DateTime.utc(d.year, d.month, d.day);
      final days = utcDay(end).difference(utcDay(start)).inDays;
      return (
        current: (start: start, endExclusive: end),
        previous: (
          start: DateTime(start.year, start.month, start.day - days),
          endExclusive: start,
        ),
      );
    }
    final priorStart = DateTime(start.year, start.month - _months);
    if (!window.endExclusive.isAfter(next)) {
      return (
        current: window,
        previous: (start: priorStart, endExclusive: start),
      );
    }
    final lastDay = DateTime(start.year, start.month, 0).day;
    final day = now.day > lastDay ? lastDay : now.day;
    return (
      current: (
        start: start,
        endExclusive: DateTime(now.year, now.month, day + 1),
      ),
      previous: (
        start: priorStart,
        endExclusive: DateTime(start.year, start.month - 1, day + 1),
      ),
    );
  }
}
