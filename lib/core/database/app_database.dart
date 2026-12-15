import 'package:drift/drift.dart';

import 'connection/database_connection.dart';
import 'tables/fuel_logs_table.dart';
import 'tables/reminders_table.dart';
import 'tables/service_logs_table.dart';
import 'tables/vehicles_table.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [Vehicles, FuelLogs, ServiceLogs, Reminders])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? openAppDatabaseConnection());

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (Migrator m) async {
        await m.createAll();
      },
      onUpgrade: (Migrator m, int from, int to) async {
        if (from < 2) {
          await m.addColumn(vehicles, vehicles.currentOdometer);
          await m.addColumn(fuelLogs, fuelLogs.fuelType);
          // Backfill current_odometer deterministically from initial_odometer
          // and any existing fuel_logs / service_logs.
          await customStatement('''
            UPDATE vehicles
            SET current_odometer = MAX(
              initial_odometer,
              COALESCE(
                (SELECT MAX(odometer) FROM fuel_logs WHERE fuel_logs.vehicle_id = vehicles.id),
                0
              ),
              COALESCE(
                (SELECT MAX(odometer) FROM service_logs WHERE service_logs.vehicle_id = vehicles.id),
                0
              )
            )
          ''');
        }
      },
      beforeOpen: (OpeningDetails details) async {
        await customStatement('PRAGMA foreign_keys = ON');
      },
    );
  }
}
