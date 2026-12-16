import 'dart:math' as math;

import 'package:drift/drift.dart';

import 'app_database.dart';

/// Thrown when an odometer reading violates chronological consistency.
class OdometerConsistencyException implements Exception {
  OdometerConsistencyException(this.message);

  final String message;

  @override
  String toString() => 'OdometerConsistencyException: $message';
}

/// Shared odometer validation & reconciliation across `fuel_logs` and `service_logs`.
///
/// Rules:
/// - Odometer must be `>= 0`.
/// - Chronological bounds: across all fuel and service logs of the same vehicle,
///   any entry strictly earlier than `loggedAt` must have `odometer <= newOdometer`,
///   and any entry strictly later than `loggedAt` must have `odometer >= newOdometer`.
/// - Equal odometer readings are allowed when chronologically consistent.
/// - Historical inserts (`loggedAt` earlier than `vehicle.createdAt`) may record
///   readings below `vehicle.initialOdometer` as long as they respect later logs,
///   and will never lower `vehicles.currentOdometer`.
/// - Updates and deletes reconcile `vehicles.currentOdometer` atomically to
///   `max(initialOdometer, max(fuelLogs.odometer), max(serviceLogs.odometer))`.
class OdometerConsistencyService {
  OdometerConsistencyService(this._db);

  final AppDatabase _db;

  /// Validates that [vehicleId] exists and [odometer] is chronologically consistent
  /// at [loggedAt] across both `fuel_logs` and `service_logs`.
  Future<void> validateOdometer({
    required int vehicleId,
    required DateTime loggedAt,
    required int odometer,
    bool requireAvailableVehicle = false,
    int? excludeFuelLogId,
    int? excludeServiceLogId,
  }) async {
    if (odometer < 0) {
      throw OdometerConsistencyException('Odometer tidak boleh negatif');
    }

    final vehicle = await (_db.select(
      _db.vehicles,
    )..where((v) => v.id.equals(vehicleId))).getSingleOrNull();
    if (vehicle == null) {
      throw ArgumentError.value(
        vehicleId,
        'vehicleId',
        'Kendaraan tidak ditemukan',
      );
    }

    if (requireAvailableVehicle && vehicle.isArchived) {
      throw ArgumentError.value(vehicleId, 'vehicleId', 'Kendaraan diarsipkan');
    }

    final fuelLogs = await (_db.select(
      _db.fuelLogs,
    )..where((f) => f.vehicleId.equals(vehicleId))).get();
    final serviceLogs = await (_db.select(
      _db.serviceLogs,
    )..where((s) => s.vehicleId.equals(vehicleId))).get();

    final timeline = <({DateTime loggedAt, int odometer})>[
      for (final f in fuelLogs)
        if (excludeFuelLogId == null || f.id != excludeFuelLogId)
          (loggedAt: f.loggedAt, odometer: f.odometer),
      for (final s in serviceLogs)
        if (excludeServiceLogId == null || s.id != excludeServiceLogId)
          (loggedAt: s.loggedAt, odometer: s.odometer),
    ];

    int? maxBefore;
    int? minAfter;

    for (final entry in timeline) {
      if (entry.loggedAt.isBefore(loggedAt)) {
        if (maxBefore == null || entry.odometer > maxBefore) {
          maxBefore = entry.odometer;
        }
      } else if (entry.loggedAt.isAfter(loggedAt)) {
        if (minAfter == null || entry.odometer < minAfter) {
          minAfter = entry.odometer;
        }
      }
    }

    if (maxBefore != null && odometer < maxBefore) {
      throw OdometerConsistencyException(
        'Odometer ($odometer km) lebih kecil dari catatan sebelumnya ($maxBefore km)',
      );
    }

    if (minAfter != null && odometer > minAfter) {
      throw OdometerConsistencyException(
        'Odometer ($odometer km) lebih besar dari catatan setelahnya ($minAfter km)',
      );
    }

    // Earlier historical logs never replace the baseline at vehicle creation.
    if (!loggedAt.isBefore(vehicle.createdAt) &&
        odometer < vehicle.initialOdometer) {
      throw OdometerConsistencyException(
        'Odometer ($odometer km) lebih kecil dari odometer awal kendaraan (${vehicle.initialOdometer} km)',
      );
    }
  }

  /// Reconciles `vehicles.currentOdometer` from `initialOdometer` and all
  /// remaining `fuel_logs` and `service_logs` for [vehicleId].
  Future<int> reconcileCurrentOdometer(int vehicleId) async {
    final vehicle = await (_db.select(
      _db.vehicles,
    )..where((v) => v.id.equals(vehicleId))).getSingleOrNull();
    if (vehicle == null) {
      throw ArgumentError.value(
        vehicleId,
        'vehicleId',
        'Kendaraan tidak ditemukan',
      );
    }

    final fuelLogs = await (_db.select(
      _db.fuelLogs,
    )..where((f) => f.vehicleId.equals(vehicleId))).get();
    final serviceLogs = await (_db.select(
      _db.serviceLogs,
    )..where((s) => s.vehicleId.equals(vehicleId))).get();

    var reconciled = vehicle.initialOdometer;
    for (final f in fuelLogs) {
      reconciled = math.max(reconciled, f.odometer);
    }
    for (final s in serviceLogs) {
      reconciled = math.max(reconciled, s.odometer);
    }

    await (_db.update(
      _db.vehicles,
    )..where((v) => v.id.equals(vehicleId))).write(
      VehiclesCompanion(
        currentOdometer: Value(reconciled),
        updatedAt: Value(DateTime.now()),
      ),
    );

    return reconciled;
  }
}
