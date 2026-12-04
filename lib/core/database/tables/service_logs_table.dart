import 'package:drift/drift.dart';

import 'vehicles_table.dart';

/// Categories for vehicle maintenance and service logs.
enum ServiceCategory { oil, tire, brake, engine, electrical, body, tax, other }

/// Drift table definition for `service_logs`.
class ServiceLogs extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get vehicleId =>
      integer().references(Vehicles, #id, onDelete: KeyAction.cascade)();
  DateTimeColumn get loggedAt => dateTime()();
  IntColumn get odometer => integer()();
  TextColumn get category => textEnum<ServiceCategory>()();
  TextColumn get title => text().withLength(min: 1, max: 120)();
  RealColumn get totalCost => real()();
  TextColumn get workshopName => text().nullable()();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}
