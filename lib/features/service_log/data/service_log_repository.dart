import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/odometer_consistency_service.dart';
import '../../../core/database/tables/service_logs_table.dart';
import '../../../core/utils/validators.dart';

/// Vehicle-isolated data access and validation for `service_logs`.
class ServiceLogRepository {
  ServiceLogRepository(this._db, {OdometerConsistencyService? odometerService})
    : _odometerService = odometerService ?? OdometerConsistencyService(_db);

  final AppDatabase _db;
  final OdometerConsistencyService _odometerService;

  void _validateFields({
    required String title,
    required double totalCost,
    required int odometer,
  }) {
    final titleErr = AppValidators.validateRequiredText(
      title,
      'Deskripsi servis',
    );
    if (titleErr != null) throw ArgumentError.value(title, 'title', titleErr);

    // Supports Rp0 for warranty or complimentary service.
    final costErr = AppValidators.validateNonNegativeDouble(
      totalCost,
      'Total biaya',
    );
    if (costErr != null) {
      throw ArgumentError.value(totalCost, 'totalCost', costErr);
    }

    final odoErr = AppValidators.validateNonNegativeInt(odometer, 'Odometer');
    if (odoErr != null) {
      throw ArgumentError.value(odometer, 'odometer', odoErr);
    }
  }

  /// Watches all service logs for [vehicleId], ordered newest first.
  Stream<List<ServiceLog>> watchServiceLogsByVehicle(int vehicleId) {
    return (_db.select(_db.serviceLogs)
          ..where((t) => t.vehicleId.equals(vehicleId))
          ..orderBy([
            (t) => OrderingTerm.desc(t.loggedAt),
            (t) => OrderingTerm.desc(t.odometer),
            (t) => OrderingTerm.desc(t.id),
          ]))
        .watch();
  }

  /// Reads a single service log by [id], scoped to [vehicleId].
  Future<ServiceLog?> getServiceLogById({
    required int id,
    required int vehicleId,
  }) {
    return (_db.select(_db.serviceLogs)
          ..where((t) => t.id.equals(id) & t.vehicleId.equals(vehicleId)))
        .getSingleOrNull();
  }

  /// Creates a service log and reconciles `vehicles.currentOdometer` atomically.
  Future<int> createServiceLog({
    required int vehicleId,
    required DateTime loggedAt,
    required int odometer,
    required ServiceCategory category,
    required String title,
    required double totalCost,
    String? workshopName,
    String? notes,
  }) {
    _validateFields(title: title, totalCost: totalCost, odometer: odometer);

    final cleanTitle = title.trim();
    final cleanWorkshop = _normalizeOptional(workshopName);
    final cleanNotes = _normalizeOptional(notes);

    return _db.transaction(() async {
      await _odometerService.validateOdometer(
        requireAvailableVehicle: true,
        vehicleId: vehicleId,
        loggedAt: loggedAt,
        odometer: odometer,
      );

      final id = await _db
          .into(_db.serviceLogs)
          .insert(
            ServiceLogsCompanion.insert(
              vehicleId: vehicleId,
              loggedAt: loggedAt,
              odometer: odometer,
              category: category,
              title: cleanTitle,
              totalCost: totalCost,
              workshopName: Value(cleanWorkshop),
              notes: Value(cleanNotes),
            ),
          );

      await _odometerService.reconcileCurrentOdometer(vehicleId);
      return id;
    });
  }

  /// Updates an existing service log scoped to [vehicleId] and reconciles odometer.
  Future<bool> updateServiceLog({
    required int id,
    required int vehicleId,
    required DateTime loggedAt,
    required int odometer,
    required ServiceCategory category,
    required String title,
    required double totalCost,
    String? workshopName,
    String? notes,
  }) {
    _validateFields(title: title, totalCost: totalCost, odometer: odometer);

    final cleanTitle = title.trim();
    final cleanWorkshop = _normalizeOptional(workshopName);
    final cleanNotes = _normalizeOptional(notes);

    return _db.transaction(() async {
      final existing = await getServiceLogById(id: id, vehicleId: vehicleId);
      if (existing == null) return false;

      await _odometerService.validateOdometer(
        requireAvailableVehicle: true,
        vehicleId: vehicleId,
        loggedAt: loggedAt,
        odometer: odometer,
        excludeServiceLogId: id,
      );

      final updated =
          await (_db.update(_db.serviceLogs)
                ..where((t) => t.id.equals(id) & t.vehicleId.equals(vehicleId)))
              .write(
                ServiceLogsCompanion(
                  loggedAt: Value(loggedAt),
                  odometer: Value(odometer),
                  category: Value(category),
                  title: Value(cleanTitle),
                  totalCost: Value(totalCost),
                  workshopName: Value(cleanWorkshop),
                  notes: Value(cleanNotes),
                  updatedAt: Value(DateTime.now()),
                ),
              );

      if (updated > 0) {
        await _odometerService.reconcileCurrentOdometer(vehicleId);
      }
      return updated > 0;
    });
  }

  /// Deletes a service log scoped to [vehicleId] and reconciles odometer.
  Future<int> deleteServiceLog({required int id, required int vehicleId}) {
    return _db.transaction(() async {
      final availableVehicle = _db.selectOnly(_db.vehicles)
        ..addColumns([_db.vehicles.id])
        ..where(
          _db.vehicles.id.equals(vehicleId) &
              _db.vehicles.isArchived.equals(false),
        );
      final deleted =
          await (_db.delete(_db.serviceLogs)..where(
                (t) =>
                    t.id.equals(id) &
                    t.vehicleId.equals(vehicleId) &
                    t.vehicleId.isInQuery(availableVehicle),
              ))
              .go();

      if (deleted > 0) {
        await _odometerService.reconcileCurrentOdometer(vehicleId);
      }
      return deleted;
    });
  }

  static String? _normalizeOptional(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }
}
