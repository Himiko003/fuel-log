import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/tables/vehicles_table.dart';
import '../../../core/utils/validators.dart';

/// Data access and domain validation for [Vehicle] records.
class VehicleRepository {
  VehicleRepository(this._db);

  final AppDatabase _db;

  SimpleSelectStatement<$VehiclesTable, Vehicle> _list(bool archived) =>
      _db.select(_db.vehicles)
        ..where((v) => v.isArchived.equals(archived))
        ..orderBy([
          (v) => OrderingTerm.asc(v.createdAt),
          (v) => OrderingTerm.asc(v.id),
        ]);

  SimpleSelectStatement<$VehiclesTable, Vehicle> _byId(int id) =>
      _db.select(_db.vehicles)..where((v) => v.id.equals(id));

  Stream<List<Vehicle>> watchActiveVehicles() => _list(false).watch();
  Future<List<Vehicle>> getActiveVehicles() => _list(false).get();
  Stream<List<Vehicle>> watchArchivedVehicles() => _list(true).watch();
  Future<List<Vehicle>> getArchivedVehicles() => _list(true).get();

  /// Direct lookup includes archived vehicles so their history remains accessible.
  Future<Vehicle?> getVehicleById(int id) => _byId(id).getSingleOrNull();
  Stream<Vehicle?> watchVehicleById(int id) => _byId(id).watchSingleOrNull();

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
    final error = AppValidators.validateNonNegativeInt(
      initialOdometer,
      'Odometer awal',
    );
    if (error != null) {
      throw ArgumentError.value(initialOdometer, 'initialOdometer', error);
    }
    final metadata = _metadata(
      name: name,
      type: type,
      brand: brand,
      model: model,
      plateNumber: plateNumber,
      fuelType: fuelType,
      tankCapacity: tankCapacity,
    );
    return _db
        .into(_db.vehicles)
        .insert(
          metadata.copyWith(
            initialOdometer: Value(initialOdometer),
            currentOdometer: Value(initialOdometer),
          ),
        );
  }

  /// Replaces editable metadata. Optional null values clear those fields.
  Future<void> updateVehicle({
    required int id,
    required String name,
    required VehicleType type,
    String? brand,
    String? model,
    String? plateNumber,
    required String fuelType,
    double? tankCapacity,
  }) async {
    await _update(
      id,
      _metadata(
        name: name,
        type: type,
        brand: brand,
        model: model,
        plateNumber: plateNumber,
        fuelType: fuelType,
        tankCapacity: tankCapacity,
      ),
      availableOnly: true,
    );
  }

  Future<void> archiveVehicle(int id) =>
      _update(id, const VehiclesCompanion(isArchived: Value(true)));

  Future<void> restoreVehicle(int id) =>
      _update(id, const VehiclesCompanion(isArchived: Value(false)));

  Future<void> _update(
    int id,
    VehiclesCompanion update, {
    bool availableOnly = false,
  }) async {
    final count =
        await (_db.update(_db.vehicles)..where(
              (v) => availableOnly
                  ? v.id.equals(id) & v.isArchived.equals(false)
                  : v.id.equals(id),
            ))
            .write(update.copyWith(updatedAt: Value(DateTime.now())));
    if (count == 0) {
      throw ArgumentError.value(id, 'id', 'Kendaraan tidak tersedia');
    }
  }

  VehiclesCompanion _metadata({
    required String name,
    required VehicleType type,
    String? brand,
    String? model,
    String? plateNumber,
    required String fuelType,
    double? tankCapacity,
  }) {
    final cleanName = name.trim();
    final nameError = AppValidators.validateRequiredText(
      cleanName,
      'Nama kendaraan',
    );
    if (nameError != null || cleanName.length > 100) {
      throw ArgumentError.value(
        name,
        'name',
        nameError ?? 'Nama kendaraan maksimal 100 karakter',
      );
    }
    if (tankCapacity != null) {
      final error = AppValidators.validatePositiveDouble(
        tankCapacity,
        'Kapasitas tangki',
      );
      if (error != null) {
        throw ArgumentError.value(tankCapacity, 'tankCapacity', error);
      }
    }

    String? optionalText(String? value) {
      final clean = value?.trim();
      return clean == null || clean.isEmpty ? null : clean;
    }

    return VehiclesCompanion(
      name: Value(cleanName),
      type: Value(type),
      brand: Value(optionalText(brand)),
      model: Value(optionalText(model)),
      plateNumber: Value(optionalText(plateNumber)?.toUpperCase()),
      fuelType: Value(optionalText(fuelType) ?? 'Pertamax'),
      tankCapacity: Value(tankCapacity),
    );
  }
}
