import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/tables/vehicles_table.dart';

/// Data access and domain validation for [Vehicle] records.
class VehicleRepository {
  VehicleRepository(this._db);

  final AppDatabase _db;

  /// Reactive stream of non-archived vehicles ordered by creation date.
  Stream<List<Vehicle>> watchActiveVehicles() {
    return (_db.select(_db.vehicles)
          ..where((v) => v.isArchived.equals(false))
          ..orderBy([(v) => OrderingTerm.asc(v.createdAt)]))
        .watch();
  }

  /// One-shot fetch of non-archived vehicles.
  Future<List<Vehicle>> getActiveVehicles() {
    return (_db.select(_db.vehicles)
          ..where((v) => v.isArchived.equals(false))
          ..orderBy([(v) => OrderingTerm.asc(v.createdAt)]))
        .get();
  }

  /// Creates and persists a new vehicle after domain validation.
  Future<int> createVehicle({
    required String name,
    required VehicleType type,
    String? brand,
    String? model,
    String? plateNumber,
    String fuelType = 'Pertamax',
    int initialOdometer = 0,
    double? tankCapacity,
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Nama kendaraan wajib diisi');
    }
    if (initialOdometer < 0) {
      throw ArgumentError.value(
        initialOdometer,
        'initialOdometer',
        'Odometer awal tidak boleh negatif',
      );
    }
    if (tankCapacity != null && tankCapacity <= 0) {
      throw ArgumentError.value(
        tankCapacity,
        'tankCapacity',
        'Kapasitas tangki harus lebih dari 0',
      );
    }

    final cleanBrand = brand?.trim();
    final cleanModel = model?.trim();
    final cleanPlate = plateNumber?.trim().toUpperCase();
    final cleanFuel = fuelType.trim().isEmpty ? 'Pertamax' : fuelType.trim();

    return _db
        .into(_db.vehicles)
        .insert(
          VehiclesCompanion.insert(
            name: cleanName,
            type: type,
            brand: Value(
              cleanBrand == null || cleanBrand.isEmpty ? null : cleanBrand,
            ),
            model: Value(
              cleanModel == null || cleanModel.isEmpty ? null : cleanModel,
            ),
            plateNumber: Value(
              cleanPlate == null || cleanPlate.isEmpty ? null : cleanPlate,
            ),
            fuelType: Value(cleanFuel),
            initialOdometer: Value(initialOdometer),
            currentOdometer: Value(initialOdometer),
            tankCapacity: Value(tankCapacity),
          ),
        );
  }
}
