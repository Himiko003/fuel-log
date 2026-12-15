import '../../../core/utils/formatters.dart';
import 'activity_filter.dart';
import 'activity_item.dart';

/// Expense and transaction-count summary scoped to the active vehicle
/// and selected [ActivityDateRange].
///
/// Summary policy:
/// Computed from period-filtered items before applying `searchQuery` or
/// `typeFilter`, so typing a search keyword does not distort period totals.
class ActivitySummary {
  const ActivitySummary({
    required this.totalCount,
    required this.fuelCount,
    required this.serviceCount,
    required this.totalFuelExpense,
    required this.totalServiceExpense,
    required this.combinedExpense,
    required this.fuelPercentage,
    required this.servicePercentage,
  });

  const ActivitySummary.empty()
    : totalCount = 0,
      fuelCount = 0,
      serviceCount = 0,
      totalFuelExpense = 0,
      totalServiceExpense = 0,
      combinedExpense = 0,
      fuelPercentage = 0,
      servicePercentage = 0;

  final int totalCount;
  final int fuelCount;
  final int serviceCount;
  final double totalFuelExpense;
  final double totalServiceExpense;
  final double combinedExpense;

  /// Percentage share `0..100`; `0` when [combinedExpense] is `0`.
  final double fuelPercentage;

  /// Percentage share `0..100`; `0` when [combinedExpense] is `0`.
  final double servicePercentage;
}

/// Chronological date group used when sorting newest-first or oldest-first.
class ActivityDateGroup {
  const ActivityDateGroup({
    required this.date,
    required this.label,
    required this.items,
  });

  final DateTime date;
  final String label;
  final List<ActivityItem> items;
}

/// Pure filtering, sorting, summarization, and date-grouping processor for [ActivityItem]s.
abstract final class ActivityQueryProcessor {
  /// Filters [items] by [dateRange] using half-open local day boundaries.
  static List<ActivityItem> filterByDateRange(
    List<ActivityItem> items,
    ActivityDateRange dateRange, {
    DateTime? now,
  }) {
    final (startInclusive, endExclusive) = dateRange.resolveBounds(now: now);
    if (startInclusive == null && endExclusive == null) {
      return List<ActivityItem>.unmodifiable(items);
    }

    return items
        .where((item) {
          final ts = item.loggedAt;
          if (startInclusive != null && ts.isBefore(startInclusive)) {
            return false;
          }
          if (endExclusive != null && !ts.isBefore(endExclusive)) {
            return false;
          }
          return true;
        })
        .toList(growable: false);
  }

  /// Applies [filter] (date range, type, case-insensitive search, and sort order).
  static List<ActivityItem> applyFilter(
    List<ActivityItem> items,
    ActivityFilter filter, {
    DateTime? now,
  }) {
    final periodItems = filterByDateRange(items, filter.dateRange, now: now);
    final normalizedQuery = filter.searchQuery.trim().toLowerCase();

    final filtered = periodItems
        .where((item) {
          final matchesType = switch (filter.typeFilter) {
            ActivityTypeFilter.all => true,
            ActivityTypeFilter.fuelOnly => item is FuelActivityItem,
            ActivityTypeFilter.serviceOnly => item is ServiceActivityItem,
          };
          if (!matchesType) return false;
          if (normalizedQuery.isEmpty) return true;
          return _matchesSearch(item, normalizedQuery);
        })
        .toList(growable: true);

    filtered.sort((a, b) => compareItems(a, b, filter.sortOrder));
    return List<ActivityItem>.unmodifiable(filtered);
  }

  static bool _matchesSearch(ActivityItem item, String normalizedQuery) {
    final candidates = <String?>[
      item.title,
      item.locationName,
      item.notes,
      switch (item) {
        FuelActivityItem(:final fuelType) => fuelType,
        ServiceActivityItem(:final categoryLabel) => categoryLabel,
      },
    ];

    return candidates.any(
      (value) => value != null && value.toLowerCase().contains(normalizedQuery),
    );
  }

  /// Deterministic comparator across timestamps, odometers, transaction types, and IDs.
  static int compareItems(
    ActivityItem a,
    ActivityItem b,
    ActivitySortOrder sortOrder,
  ) {
    switch (sortOrder) {
      case ActivitySortOrder.newestFirst:
        return _compareChronologicalDesc(a, b);
      case ActivitySortOrder.oldestFirst:
        return -_compareChronologicalDesc(a, b);
      case ActivitySortOrder.highestCost:
        final costCmp = b.totalCost.compareTo(a.totalCost);
        if (costCmp != 0) return costCmp;
        return _compareChronologicalDesc(a, b);
      case ActivitySortOrder.lowestCost:
        final costCmp = a.totalCost.compareTo(b.totalCost);
        if (costCmp != 0) return costCmp;
        return _compareChronologicalDesc(a, b);
    }
  }

  static int _compareChronologicalDesc(ActivityItem a, ActivityItem b) {
    final timeCmp = b.loggedAt.compareTo(a.loggedAt);
    if (timeCmp != 0) return timeCmp;

    final odoCmp = b.odometer.compareTo(a.odometer);
    if (odoCmp != 0) return odoCmp;

    if (a.type != b.type) {
      return a.type.index.compareTo(b.type.index);
    }

    return b.id.compareTo(a.id);
  }

  /// Summarizes counts and expenses for [periodItems].
  static ActivitySummary summarize(List<ActivityItem> periodItems) {
    if (periodItems.isEmpty) return const ActivitySummary.empty();

    var fuelCount = 0;
    var serviceCount = 0;
    var totalFuelExpense = 0.0;
    var totalServiceExpense = 0.0;

    for (final item in periodItems) {
      switch (item) {
        case FuelActivityItem():
          fuelCount++;
          totalFuelExpense += item.totalCost;
        case ServiceActivityItem():
          serviceCount++;
          totalServiceExpense += item.totalCost;
      }
    }

    final combinedExpense = totalFuelExpense + totalServiceExpense;
    final fuelPercentage = combinedExpense > 0
        ? (totalFuelExpense / combinedExpense) * 100
        : 0.0;
    final servicePercentage = combinedExpense > 0
        ? (totalServiceExpense / combinedExpense) * 100
        : 0.0;

    return ActivitySummary(
      totalCount: periodItems.length,
      fuelCount: fuelCount,
      serviceCount: serviceCount,
      totalFuelExpense: totalFuelExpense,
      totalServiceExpense: totalServiceExpense,
      combinedExpense: combinedExpense,
      fuelPercentage: fuelPercentage,
      servicePercentage: servicePercentage,
    );
  }

  /// Groups [sortedItems] by local calendar date when using chronological sorting.
  ///
  /// Returns an empty list for cost-based sort orders so global cost ranking
  /// is never distorted by date buckets.
  static List<ActivityDateGroup> groupByDate(
    List<ActivityItem> sortedItems, {
    required ActivitySortOrder sortOrder,
    DateTime? now,
  }) {
    if (sortedItems.isEmpty) return const [];
    if (sortOrder == ActivitySortOrder.highestCost ||
        sortOrder == ActivitySortOrder.lowestCost) {
      return const [];
    }

    final reference = now ?? DateTime.now();
    final today = DateTime(reference.year, reference.month, reference.day);
    final yesterday = DateTime(
      reference.year,
      reference.month,
      reference.day - 1,
    );

    final groups = <ActivityDateGroup>[];
    DateTime? currentDate;
    var currentBucket = <ActivityItem>[];

    void flushBucket() {
      if (currentDate == null || currentBucket.isEmpty) return;
      final label = currentDate == today
          ? 'Hari ini'
          : currentDate == yesterday
          ? 'Kemarin'
          : AppFormatters.formatDate(currentDate);
      groups.add(
        ActivityDateGroup(
          date: currentDate,
          label: label,
          items: List<ActivityItem>.unmodifiable(currentBucket),
        ),
      );
    }

    for (final item in sortedItems) {
      final day = DateTime(
        item.loggedAt.year,
        item.loggedAt.month,
        item.loggedAt.day,
      );
      if (currentDate != day) {
        flushBucket();
        currentDate = day;
        currentBucket = [item];
      } else {
        currentBucket.add(item);
      }
    }
    flushBucket();

    return List<ActivityDateGroup>.unmodifiable(groups);
  }
}
