import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_log/core/database/app_database.dart';

void main() {
  test(
    'migrates v1 schema to v2 preserving data and backfilling currentOdometer',
    () async {
      final db = AppDatabase(
        NativeDatabase.memory(
          setup: (rawDb) {
            rawDb.execute('PRAGMA user_version = 1;');
            rawDb.execute('''
            CREATE TABLE vehicles (
              id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
              name TEXT NOT NULL,
              type TEXT NOT NULL,
              brand TEXT NULL,
              model TEXT NULL,
              plate_number TEXT NULL,
              fuel_type TEXT NOT NULL DEFAULT 'Pertamax',
              initial_odometer INTEGER NOT NULL DEFAULT 0,
              tank_capacity REAL NULL,
              is_archived INTEGER NOT NULL DEFAULT 0,
              created_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now')),
              updated_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now'))
            );
          ''');
            rawDb.execute('''
            CREATE TABLE fuel_logs (
              id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
              vehicle_id INTEGER NOT NULL REFERENCES vehicles(id) ON DELETE CASCADE,
              logged_at INTEGER NOT NULL,
              odometer INTEGER NOT NULL,
              total_cost REAL NOT NULL,
              price_per_liter REAL NOT NULL,
              volume_liters REAL NOT NULL,
              is_full_tank INTEGER NOT NULL DEFAULT 1,
              station_name TEXT NULL,
              notes TEXT NULL,
              created_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now')),
              updated_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now'))
            );
          ''');
            rawDb.execute('''
            CREATE TABLE service_logs (
              id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
              vehicle_id INTEGER NOT NULL REFERENCES vehicles(id) ON DELETE CASCADE,
              logged_at INTEGER NOT NULL,
              odometer INTEGER NOT NULL,
              category TEXT NOT NULL,
              title TEXT NOT NULL,
              total_cost REAL NOT NULL,
              workshop_name TEXT NULL,
              notes TEXT NULL,
              created_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now')),
              updated_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now'))
            );
          ''');
            rawDb.execute('''
            CREATE TABLE reminders (
              id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
              vehicle_id INTEGER NOT NULL REFERENCES vehicles(id) ON DELETE CASCADE,
              title TEXT NOT NULL,
              trigger_type TEXT NOT NULL,
              target_date INTEGER NULL,
              interval_days INTEGER NULL,
              target_odometer INTEGER NULL,
              interval_km INTEGER NULL,
              status TEXT NOT NULL DEFAULT 'active',
              notifications_enabled INTEGER NOT NULL DEFAULT 1,
              completed_at INTEGER NULL,
              notes TEXT NULL,
              created_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now')),
              updated_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now'))
            );
          ''');

            rawDb.execute(
              "INSERT INTO vehicles (id, name, type, initial_odometer) VALUES (1, 'Honda HR-V', 'car', 50000);",
            );
            rawDb.execute(
              'INSERT INTO fuel_logs (id, vehicle_id, logged_at, odometer, total_cost, price_per_liter, volume_liters) VALUES (1, 1, 1733000000, 50420, 200000, 12950, 15.44);',
            );
            rawDb.execute(
              "INSERT INTO service_logs (id, vehicle_id, logged_at, odometer, category, title, total_cost) VALUES (1, 1, 1733100000, 50800, 'oil', 'Ganti Oli', 350000);",
            );
          },
        ),
      );

      addTearDown(() async {
        await db.close();
      });

      final vehicles = await db.select(db.vehicles).get();
      expect(vehicles, hasLength(1));
      expect(vehicles.first.initialOdometer, 50000);
      expect(vehicles.first.currentOdometer, 50800);

      final fuels = await db.select(db.fuelLogs).get();
      expect(fuels, hasLength(1));
      expect(fuels.first.fuelType, isNull);
      expect(fuels.first.odometer, 50420);

      final fkPragma = await db.customSelect('PRAGMA foreign_keys').getSingle();
      expect(fkPragma.read<int>('foreign_keys'), 1);
    },
  );
}
