/// Transaction type filter options for the Activity feed.
enum ActivityTypeFilter { all, fuelOnly, serviceOnly }

/// Date range presets supported on the Activity feed.
enum ActivityDatePreset { allDates, currentMonth, previousMonth, custom }

/// Sorting options supported on the Activity feed.
enum ActivitySortOrder { newestFirst, oldestFirst, highestCost, lowestCost }

/// Local-calendar date range filter with inclusive start and inclusive end day.
class ActivityDateRange {
  const ActivityDateRange({
    required this.preset,
    this.customStart,
    this.customEnd,
  });

  const ActivityDateRange.allDates()
    : preset = ActivityDatePreset.allDates,
      customStart = null,
      customEnd = null;

  const ActivityDateRange.currentMonth()
    : preset = ActivityDatePreset.currentMonth,
      customStart = null,
      customEnd = null;

  const ActivityDateRange.previousMonth()
    : preset = ActivityDatePreset.previousMonth,
      customStart = null,
      customEnd = null;

  const ActivityDateRange.custom({
    required DateTime start,
    required DateTime end,
  }) : preset = ActivityDatePreset.custom,
       customStart = start,
       customEnd = end;

  final ActivityDatePreset preset;
  final DateTime? customStart;
  final DateTime? customEnd;

  /// Resolves half-open `[startInclusive, endExclusive)` bounds in local time
  /// so end-of-day timestamps (e.g. 23:59:59.999) are always included cleanly.
  (DateTime? startInclusive, DateTime? endExclusive) resolveBounds({
    DateTime? now,
  }) {
    final reference = now ?? DateTime.now();
    return switch (preset) {
      ActivityDatePreset.allDates => (null, null),
      ActivityDatePreset.currentMonth => (
        DateTime(reference.year, reference.month),
        DateTime(reference.year, reference.month + 1),
      ),
      ActivityDatePreset.previousMonth => (
        DateTime(reference.year, reference.month - 1),
        DateTime(reference.year, reference.month),
      ),
      ActivityDatePreset.custom => _resolveCustomBounds(),
    };
  }

  (DateTime?, DateTime?) _resolveCustomBounds() {
    if (customStart == null && customEnd == null) return (null, null);
    final rawStart = customStart ?? customEnd!;
    final rawEnd = customEnd ?? customStart!;

    final startDay = DateTime(rawStart.year, rawStart.month, rawStart.day);
    final endDay = DateTime(rawEnd.year, rawEnd.month, rawEnd.day);

    final orderedStart = startDay.isAfter(endDay) ? endDay : startDay;
    final orderedEnd = startDay.isAfter(endDay) ? startDay : endDay;

    return (
      orderedStart,
      DateTime(orderedEnd.year, orderedEnd.month, orderedEnd.day + 1),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ActivityDateRange &&
          preset == other.preset &&
          customStart == other.customStart &&
          customEnd == other.customEnd;

  @override
  int get hashCode => Object.hash(preset, customStart, customEnd);
}

/// Complete filter & sort state for the Activity feed.
class ActivityFilter {
  const ActivityFilter({
    this.typeFilter = ActivityTypeFilter.all,
    this.dateRange = const ActivityDateRange.allDates(),
    this.searchQuery = '',
    this.sortOrder = ActivitySortOrder.newestFirst,
  });

  final ActivityTypeFilter typeFilter;
  final ActivityDateRange dateRange;
  final String searchQuery;
  final ActivitySortOrder sortOrder;

  ActivityFilter copyWith({
    ActivityTypeFilter? typeFilter,
    ActivityDateRange? dateRange,
    String? searchQuery,
    ActivitySortOrder? sortOrder,
  }) {
    return ActivityFilter(
      typeFilter: typeFilter ?? this.typeFilter,
      dateRange: dateRange ?? this.dateRange,
      searchQuery: searchQuery ?? this.searchQuery,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ActivityFilter &&
          typeFilter == other.typeFilter &&
          dateRange == other.dateRange &&
          searchQuery == other.searchQuery &&
          sortOrder == other.sortOrder;

  @override
  int get hashCode =>
      Object.hash(typeFilter, dateRange, searchQuery, sortOrder);
}
