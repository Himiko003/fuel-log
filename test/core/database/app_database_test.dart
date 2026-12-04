import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_log/core/database/app_database.dart';
import 'package:fuel_log/core/database/tables/reminders_table.dart';
import 'package:fuel_log/core/database/tables/service_logs_table.dart';
import 'package:fuel_log/core/database/tables/vehicles_table.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'enables foreign keys and cascades deletes from vehicle to logs',
    () async {
      final fkPragma = await db.customSelect('PRAGMA foreign_keys').getSingle();
      expect(fkPragma.read<int>('foreign_keys'), 1);

      final vehicleId = await db
          .into(db.vehicles)
          .insert(
            VehiclesCompanion.insert(
              name: 'Honda HR-V',
              type: VehicleType.car,
              initialOdometer: const Value(12000),
            ),
          );

      await db
          .into(db.fuelLogs)
          .insert(
            FuelLogsCompanion.insert(
              vehicleId: vehicleId,
              loggedAt: DateTime(2026, 12, 4),
              odometer: 12300,
              totalCost: 250000,
              pricePerLiter: 12950,
              volumeLiters: 19.3,
            ),
          );

      await db
          .into(db.serviceLogs)
          .insert(
            ServiceLogsCompanion.insert(
              vehicleId: vehicleId,
              loggedAt: DateTime(2026, 12, 4),
              odometer: 12300,
              category: ServiceCategory.oil,
              title: 'Ganti Oli Mesin',
              totalCost: 450000,
            ),
          );

      await db
          .into(db.reminders)
          .insert(
            RemindersCompanion.insert(
              vehicleId: vehicleId,
              title: 'Servis Berkala',
              triggerType: ReminderTriggerType.odometer,
              targetOdometer: const Value(20000),
            ),
          );

      expect(await db.select(db.fuelLogs).get(), hasLength(1));
      expect(await db.select(db.serviceLogs).get(), hasLength(1));
      expect(await db.select(db.reminders).get(), hasLength(1));

      await (db.delete(db.vehicles)..where((v) => v.id.equals(vehicleId))).go();

      expect(await db.select(db.fuelLogs).get(), isEmpty);
      expect(await db.select(db.serviceLogs).get(), isEmpty);
      expect(await db.select(db.reminders).get(), isEmpty);
    },
  );
}
