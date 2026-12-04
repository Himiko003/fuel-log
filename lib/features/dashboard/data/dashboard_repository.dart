import 'dart:async';

import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../domain/dashboard_summary.dart';

/// Reactive Drift data access for the Home Dashboard.
class DashboardRepository {
  DashboardRepository(this._db);

  final AppDatabase _db;

  /// Watches all tables relevant to [vehicle] and emits a recalculated
  /// [DashboardSummary] whenever any underlying record changes.
  Stream<DashboardSummary> watchDashboardSummary({
    required Vehicle vehicle,
    required DateTime selectedMonth,
    DateTime Function()? nowProvider,
  }) {
    late final StreamController<DashboardSummary> controller;
    StreamSubscription<List<FuelLog>>? fuelSub;
    StreamSubscription<List<ServiceLog>>? serviceSub;
    StreamSubscription<List<Reminder>>? reminderSub;

    List<FuelLog>? latestFuel;
    List<ServiceLog>? latestService;
    List<Reminder>? latestReminders;

    void emitIfReady() {
      if (controller.isClosed) return;
      if (latestFuel == null ||
          latestService == null ||
          latestReminders == null) {
        return;
      }

      controller.add(
        DashboardAggregator.build(
          vehicle: vehicle,
          fuelLogs: latestFuel!,
          serviceLogs: latestService!,
          reminders: latestReminders!,
          selectedMonth: selectedMonth,
          now: nowProvider?.call(),
        ),
      );
    }

    controller = StreamController<DashboardSummary>(
      onListen: () {
        final fuelQuery =
            (_db.select(_db.fuelLogs)
                  ..where((t) => t.vehicleId.equals(vehicle.id))
                  ..orderBy([(t) => OrderingTerm.desc(t.loggedAt)]))
                .watch();

        final serviceQuery =
            (_db.select(_db.serviceLogs)
                  ..where((t) => t.vehicleId.equals(vehicle.id))
                  ..orderBy([(t) => OrderingTerm.desc(t.loggedAt)]))
                .watch();

        final reminderQuery = (_db.select(
          _db.reminders,
        )..where((t) => t.vehicleId.equals(vehicle.id))).watch();

        fuelSub = fuelQuery.listen((rows) {
          latestFuel = rows;
          emitIfReady();
        }, onError: controller.addError);
        serviceSub = serviceQuery.listen((rows) {
          latestService = rows;
          emitIfReady();
        }, onError: controller.addError);
        reminderSub = reminderQuery.listen((rows) {
          latestReminders = rows;
          emitIfReady();
        }, onError: controller.addError);
      },
      onCancel: () async {
        await Future.wait([
          if (fuelSub != null) fuelSub!.cancel(),
          if (serviceSub != null) serviceSub!.cancel(),
          if (reminderSub != null) reminderSub!.cancel(),
        ]);
      },
    );

    return controller.stream;
  }
}
