import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/app_database.dart';
import '../../../fuel_log/presentation/providers/fuel_log_providers.dart';
import '../../../garage/presentation/providers/vehicle_providers.dart';
import '../../../service_log/presentation/providers/service_log_providers.dart';
import '../../data/activity_repository.dart';
import '../../domain/activity_filter.dart';
import '../../domain/activity_item.dart';
import '../../domain/activity_query.dart';

final activityRepositoryProvider = Provider<ActivityRepository>((ref) {
  return ActivityRepository(
    fuelLogRepository: ref.watch(fuelLogRepositoryProvider),
    serviceLogRepository: ref.watch(serviceLogRepositoryProvider),
  );
});

class ActivityTypeFilterNotifier extends Notifier<ActivityTypeFilter> {
  @override
  ActivityTypeFilter build() => ActivityTypeFilter.all;

  void setType(ActivityTypeFilter type) => state = type;
}

final activityTypeFilterProvider =
    NotifierProvider<ActivityTypeFilterNotifier, ActivityTypeFilter>(
      ActivityTypeFilterNotifier.new,
    );

class ActivityDateRangeNotifier extends Notifier<ActivityDateRange> {
  @override
  ActivityDateRange build() => const ActivityDateRange.currentMonth();

  void setRange(ActivityDateRange range) => state = range;
}

final activityDateRangeProvider =
    NotifierProvider<ActivityDateRangeNotifier, ActivityDateRange>(
      ActivityDateRangeNotifier.new,
    );

class ActivitySearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void setQuery(String query) => state = query;

  void clear() => state = '';
}

final activitySearchQueryProvider =
    NotifierProvider<ActivitySearchQueryNotifier, String>(
      ActivitySearchQueryNotifier.new,
    );

class ActivitySortOrderNotifier extends Notifier<ActivitySortOrder> {
  @override
  ActivitySortOrder build() => ActivitySortOrder.newestFirst;

  void setSortOrder(ActivitySortOrder sortOrder) => state = sortOrder;
}

final activitySortOrderProvider =
    NotifierProvider<ActivitySortOrderNotifier, ActivitySortOrder>(
      ActivitySortOrderNotifier.new,
    );

/// Combined [ActivityFilter] built from the individual filter providers.
final activityFilterProvider = Provider<ActivityFilter>((ref) {
  return ActivityFilter(
    typeFilter: ref.watch(activityTypeFilterProvider),
    dateRange: ref.watch(activityDateRangeProvider),
    searchQuery: ref.watch(activitySearchQueryProvider),
    sortOrder: ref.watch(activitySortOrderProvider),
  );
});

/// Reactive unified stream of all activities for the currently active vehicle.
final activeVehicleActivitiesProvider = StreamProvider<List<ActivityItem>>((
  ref,
) {
  final activeVehicle = ref.watch(activeVehicleProvider);
  if (activeVehicle == null) {
    return Stream<List<ActivityItem>>.value(const []);
  }
  return ref
      .watch(activityRepositoryProvider)
      .watchActivitiesByVehicle(activeVehicle.id);
});

/// Period-scoped activities (before `typeFilter` and `searchQuery`).
final activityPeriodItemsProvider = Provider<AsyncValue<List<ActivityItem>>>((
  ref,
) {
  final activitiesAsync = ref.watch(activeVehicleActivitiesProvider);
  final dateRange = ref.watch(activityDateRangeProvider);
  return activitiesAsync.whenData(
    (items) => ActivityQueryProcessor.filterByDateRange(items, dateRange),
  );
});

/// Period expense and transaction-count summary independent of search/type filters.
final activitySummaryProvider = Provider<AsyncValue<ActivitySummary>>((ref) {
  final periodItemsAsync = ref.watch(activityPeriodItemsProvider);
  return periodItemsAsync.whenData(ActivityQueryProcessor.summarize);
});

/// Filtered and sorted activities matching [activityFilterProvider].
final filteredActivitiesProvider = Provider<AsyncValue<List<ActivityItem>>>((
  ref,
) {
  final activitiesAsync = ref.watch(activeVehicleActivitiesProvider);
  final filter = ref.watch(activityFilterProvider);
  return activitiesAsync.whenData(
    (items) => ActivityQueryProcessor.applyFilter(items, filter),
  );
});

/// Chronologically grouped activities (empty when sorted by cost).
final groupedActivitiesProvider = Provider<AsyncValue<List<ActivityDateGroup>>>(
  (ref) {
    final filteredAsync = ref.watch(filteredActivitiesProvider);
    final sortOrder = ref.watch(activitySortOrderProvider);
    return filteredAsync.whenData(
      (items) =>
          ActivityQueryProcessor.groupByDate(items, sortOrder: sortOrder),
    );
  },
);

/// Count of items matching the active search & filter criteria.
final activityResultCountProvider = Provider<int>((ref) {
  return ref.watch(filteredActivitiesProvider).value?.length ?? 0;
});

/// Composite route key for reactive transaction detail lookup.
typedef ActivityDetailKey = ({int vehicleId, ActivityIdentity identity});

/// Reactive detail stream scoped strictly to `vehicleId` and composite [ActivityIdentity].
final activityDetailProvider =
    StreamProvider.family<ActivityItem?, ActivityDetailKey>((ref, key) {
      return ref
          .watch(activityRepositoryProvider)
          .watchActivityByIdentity(
            vehicleId: key.vehicleId,
            identity: key.identity,
          );
    });

/// Resolves a specific non-archived vehicle by ID without falling back to activeVehicle.
final vehicleByIdProvider = Provider.family<AsyncValue<Vehicle?>, int>((
  ref,
  vehicleId,
) {
  final vehiclesAsync = ref.watch(vehiclesStreamProvider);
  return vehiclesAsync.whenData((vehicles) {
    for (final v in vehicles) {
      if (v.id == vehicleId) return v;
    }
    return null;
  });
});
