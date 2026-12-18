import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/odometer_consistency_service.dart';
import '../../../core/utils/validators.dart';

/// Vehicle-isolated data access and validation for `fuel_logs`.
class FuelLogRepository {
  FuelLogRepository(this._db, {OdometerConsistencyService? odometerService})
    : _odometerService = odometerService ?? OdometerConsistencyService(_db);

  final AppDatabase _db;
  final OdometerConsistencyService _odometerService;

  void _validateFields({
    required double totalCost,
    required double pricePerLiter,
    required double volumeLiters,
    required int odometer,
  }) {
    final costErr = AppValidators.validatePositiveDouble(
      totalCost,
      'Total biaya',
    );
    if (costErr != null) {
      throw ArgumentError.value(totalCost, 'totalCost', costErr);
    }

    final priceErr = AppValidators.validatePositiveDouble(
      pricePerLiter,
      'Harga per liter',
    );
    if (priceErr != null) {
      throw ArgumentError.value(pricePerLiter, 'pricePerLiter', priceErr);
    }

    final volErr = AppValidators.validatePositiveDouble(
      volumeLiters,
      'Volume BBM',
    );
    if (volErr != null) {
      throw ArgumentError.value(volumeLiters, 'volumeLiters', volErr);
    }

    final odoErr = AppValidators.validateNonNegativeInt(odometer, 'Odometer');
    if (odoErr != null) {
      throw ArgumentError.value(odometer, 'odometer', odoErr);
    }
  }

  /// Watches all fuel logs for [vehicleId], ordered newest first.
  Stream<List<FuelLog>> watchFuelLogsByVehicle(int vehicleId) {
    return (_db.select(_db.fuelLogs)
          ..where((t) => t.vehicleId.equals(vehicleId))
          ..orderBy([
            (t) => OrderingTerm.desc(t.loggedAt),
            (t) => OrderingTerm.desc(t.odometer),
            (t) => OrderingTerm.desc(t.id),
          ]))
        .watch();
  }

  /// Reads a single fuel log by [id], scoped to [vehicleId].
  Future<FuelLog?> getFuelLogById({required int id, required int vehicleId}) {
    return (_db.select(_db.fuelLogs)
          ..where((t) => t.id.equals(id) & t.vehicleId.equals(vehicleId)))
        .getSingleOrNull();
  }

  /// Returns the latest `pricePerLiter` recorded for [vehicleId] and [fuelType].
  Future<double?> getLatestPricePerLiter({
    required int vehicleId,
    required String fuelType,
  }) async {
    final normalized = fuelType.trim();
    if (normalized.isEmpty) return null;

    final row =
        await (_db.select(_db.fuelLogs)
              ..where(
                (t) =>
                    t.vehicleId.equals(vehicleId) &
                    t.fuelType.equals(normalized),
              )
              ..orderBy([
                (t) => OrderingTerm.desc(t.loggedAt),
                (t) => OrderingTerm.desc(t.id),
              ])
              ..limit(1))
            .getSingleOrNull();

    return row?.pricePerLiter;
  }

  /// Creates a fuel log and reconciles `vehicles.currentOdometer` atomically.
  Future<int> createFuelLog({
    required int vehicleId,
    required DateTime loggedAt,
    required int odometer,
    required double totalCost,
    required double pricePerLiter,
    required double volumeLiters,
    required bool isFullTank,
    String? fuelType,
    String? stationName,
    String? notes,
  }) {
    _validateFields(
      totalCost: totalCost,
      pricePerLiter: pricePerLiter,
      volumeLiters: volumeLiters,
      odometer: odometer,
    );

    final cleanFuelType = _normalizeOptional(fuelType);
    final cleanStation = _normalizeOptional(stationName);
    final cleanNotes = _normalizeOptional(notes);

    return _db.transaction(() async {
      await _odometerService.validateOdometer(
        requireAvailableVehicle: true,
        vehicleId: vehicleId,
        loggedAt: loggedAt,
        odometer: odometer,
      );

      final id = await _db
          .into(_db.fuelLogs)
          .insert(
            FuelLogsCompanion.insert(
              vehicleId: vehicleId,
              loggedAt: loggedAt,
              fuelType: Value(cleanFuelType),
              odometer: odometer,
              totalCost: totalCost,
              pricePerLiter: pricePerLiter,
              volumeLiters: volumeLiters,
              isFullTank: Value(isFullTank),
              stationName: Value(cleanStation),
              notes: Value(cleanNotes),
            ),
          );

      await _odometerService.reconcileCurrentOdometer(vehicleId);
      return id;
    });
  }

  /// Updates an existing fuel log scoped to [vehicleId] and reconciles odometer.
  Future<bool> updateFuelLog({
    required int id,
    required int vehicleId,
    required DateTime loggedAt,
    required int odometer,
    required double totalCost,
    required double pricePerLiter,
    required double volumeLiters,
    required bool isFullTank,
    String? fuelType,
    String? stationName,
    String? notes,
  }) {
    _validateFields(
      totalCost: totalCost,
      pricePerLiter: pricePerLiter,
      volumeLiters: volumeLiters,
      odometer: odometer,
    );

    final cleanFuelType = _normalizeOptional(fuelType);
    final cleanStation = _normalizeOptional(stationName);
    final cleanNotes = _normalizeOptional(notes);

    return _db.transaction(() async {
      final existing = await getFuelLogById(id: id, vehicleId: vehicleId);
      if (existing == null) return false;

      await _odometerService.validateOdometer(
        requireAvailableVehicle: true,
        vehicleId: vehicleId,
        loggedAt: loggedAt,
        odometer: odometer,
        excludeFuelLogId: id,
      );

      final updated =
          await (_db.update(_db.fuelLogs)
                ..where((t) => t.id.equals(id) & t.vehicleId.equals(vehicleId)))
              .write(
                FuelLogsCompanion(
                  loggedAt: Value(loggedAt),
                  fuelType: Value(cleanFuelType),
                  odometer: Value(odometer),
                  totalCost: Value(totalCost),
                  pricePerLiter: Value(pricePerLiter),
                  volumeLiters: Value(volumeLiters),
                  isFullTank: Value(isFullTank),
                  stationName: Value(cleanStation),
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

  /// Deletes a fuel log scoped to [vehicleId] and reconciles odometer.
  Future<int> deleteFuelLog({required int id, required int vehicleId}) {
    return _db.transaction(() async {
      final availableVehicle = _db.selectOnly(_db.vehicles)
        ..addColumns([_db.vehicles.id])
        ..where(
          _db.vehicles.id.equals(vehicleId) &
              _db.vehicles.isArchived.equals(false),
        );
      final deleted =
          await (_db.delete(_db.fuelLogs)..where(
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
