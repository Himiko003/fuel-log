import 'package:drift/drift.dart';

import 'vehicles_table.dart';

/// Drift table definition for `fuel_logs`.
class FuelLogs extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get vehicleId =>
      integer().references(Vehicles, #id, onDelete: KeyAction.cascade)();
  DateTimeColumn get loggedAt => dateTime()();
  TextColumn get fuelType => text().nullable()();
  IntColumn get odometer => integer()();
  RealColumn get totalCost => real()();
  RealColumn get pricePerLiter => real()();
  RealColumn get volumeLiters => real()();
  BoolColumn get isFullTank => boolean().withDefault(const Constant(true))();
  TextColumn get stationName => text().nullable()();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}
