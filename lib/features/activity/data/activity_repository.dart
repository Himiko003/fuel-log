import 'dart:async';

import '../../../core/database/app_database.dart';
import '../../fuel_log/data/fuel_log_repository.dart';
import '../../service_log/data/service_log_repository.dart';
import '../domain/activity_filter.dart';
import '../domain/activity_item.dart';
import '../domain/activity_query.dart';

/// Unified, vehicle-isolated data access combining [FuelLogRepository] and
/// [ServiceLogRepository] without duplicating CRUD, validation, or odometer logic.
///
/// Performance note:
/// For v1.0 personal vehicle logbooks (typically hundreds to a few thousand rows
/// per vehicle), watching both tables per vehicle and merging in memory keeps
/// reactive updates simple and maintainable. For much larger datasets in future
/// versions, this can be swapped to a SQL `UNION ALL` + `LIMIT/OFFSET` query
/// behind the same repository interface.
class ActivityRepository {
  ActivityRepository({
    required this.fuelLogRepository,
    required this.serviceLogRepository,
  });

  final FuelLogRepository fuelLogRepository;
  final ServiceLogRepository serviceLogRepository;

  /// Watches all fuel and service logs for [vehicleId], merged newest-first.
  Stream<List<ActivityItem>> watchActivitiesByVehicle(int vehicleId) {
    late final StreamController<List<ActivityItem>> controller;
    StreamSubscription<List<FuelLog>>? fuelSub;
    StreamSubscription<List<ServiceLog>>? serviceSub;

    List<FuelLog>? latestFuel;
    List<ServiceLog>? latestService;

    void emitIfReady() {
      if (controller.isClosed) return;
      if (latestFuel == null || latestService == null) return;
      controller.add(_mergeAndSort(latestFuel!, latestService!));
    }

    controller = StreamController<List<ActivityItem>>(
      onListen: () {
        fuelSub = fuelLogRepository.watchFuelLogsByVehicle(vehicleId).listen((
          rows,
        ) {
          latestFuel = rows;
          emitIfReady();
        }, onError: controller.addError);

        serviceSub = serviceLogRepository
            .watchServiceLogsByVehicle(vehicleId)
            .listen((rows) {
              latestService = rows;
              emitIfReady();
            }, onError: controller.addError);
      },
      onCancel: () async {
        await Future.wait([
          if (fuelSub != null) fuelSub!.cancel(),
          if (serviceSub != null) serviceSub!.cancel(),
        ]);
      },
    );

    return controller.stream;
  }

  /// One-shot fetch of all activities for [vehicleId], merged newest-first.
  Future<List<ActivityItem>> getActivitiesByVehicle(int vehicleId) async {
    final results = await Future.wait([
      fuelLogRepository.watchFuelLogsByVehicle(vehicleId).first,
      serviceLogRepository.watchServiceLogsByVehicle(vehicleId).first,
    ]);
    return _mergeAndSort(
      results[0] as List<FuelLog>,
      results[1] as List<ServiceLog>,
    );
  }

  /// Watches a single transaction by composite [identity], strictly scoped to [vehicleId].
  Stream<ActivityItem?> watchActivityByIdentity({
    required int vehicleId,
    required ActivityIdentity identity,
  }) {
    switch (identity.type) {
      case ActivityType.fuel:
        return fuelLogRepository.watchFuelLogsByVehicle(vehicleId).map((rows) {
          for (final log in rows) {
            if (log.id == identity.id) return FuelActivityItem(log);
          }
          return null;
        });
      case ActivityType.service:
        return serviceLogRepository.watchServiceLogsByVehicle(vehicleId).map((
          rows,
        ) {
          for (final log in rows) {
            if (log.id == identity.id) return ServiceActivityItem(log);
          }
          return null;
        });
    }
  }

  /// Fetches a single transaction by composite [identity], strictly scoped to [vehicleId].
  Future<ActivityItem?> getActivityByIdentity({
    required int vehicleId,
    required ActivityIdentity identity,
  }) async {
    switch (identity.type) {
      case ActivityType.fuel:
        final log = await fuelLogRepository.getFuelLogById(
          id: identity.id,
          vehicleId: vehicleId,
        );
        return log == null ? null : FuelActivityItem(log);
      case ActivityType.service:
        final log = await serviceLogRepository.getServiceLogById(
          id: identity.id,
          vehicleId: vehicleId,
        );
        return log == null ? null : ServiceActivityItem(log);
    }
  }

  /// Deletes a transaction by composite [identity], delegating to the owning
  /// repository so vehicle isolation, atomic transaction, and odometer
  /// reconciliation are always preserved.
  Future<bool> deleteActivityByIdentity({
    required int vehicleId,
    required ActivityIdentity identity,
  }) async {
    final deletedCount = switch (identity.type) {
      ActivityType.fuel => await fuelLogRepository.deleteFuelLog(
        id: identity.id,
        vehicleId: vehicleId,
      ),
      ActivityType.service => await serviceLogRepository.deleteServiceLog(
        id: identity.id,
        vehicleId: vehicleId,
      ),
    };
    return deletedCount > 0;
  }

  List<ActivityItem> _mergeAndSort(
    List<FuelLog> fuelLogs,
    List<ServiceLog> serviceLogs,
  ) {
    final merged = <ActivityItem>[
      ...fuelLogs.map(FuelActivityItem.new),
      ...serviceLogs.map(ServiceActivityItem.new),
    ];
    merged.sort(
      (a, b) => ActivityQueryProcessor.compareItems(
        a,
        b,
        ActivitySortOrder.newestFirst,
      ),
    );
    return List<ActivityItem>.unmodifiable(merged);
  }
}
