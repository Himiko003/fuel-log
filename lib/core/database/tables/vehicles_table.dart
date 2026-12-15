import 'package:drift/drift.dart';

/// Supported vehicle categories.
enum VehicleType { car, motorcycle, other }

/// Drift table definition for `vehicles`.
class Vehicles extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 100)();
  TextColumn get type => textEnum<VehicleType>()();
  TextColumn get brand => text().nullable()();
  TextColumn get model => text().nullable()();
  TextColumn get plateNumber => text().nullable()();
  TextColumn get fuelType => text().withDefault(const Constant('Pertamax'))();
  IntColumn get initialOdometer => integer().withDefault(const Constant(0))();
  IntColumn get currentOdometer => integer().withDefault(const Constant(0))();
  RealColumn get tankCapacity => real().nullable()();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}
