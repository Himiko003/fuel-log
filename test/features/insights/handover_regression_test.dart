import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_log/core/database/app_database.dart';
import 'package:fuel_log/core/database/odometer_consistency_service.dart';
import 'package:fuel_log/core/database/tables/service_logs_table.dart';
import 'package:fuel_log/core/database/tables/vehicles_table.dart';
import 'package:fuel_log/features/dashboard/domain/dashboard_summary.dart';
import 'package:fuel_log/features/fuel_log/data/fuel_log_repository.dart';
import 'package:fuel_log/features/garage/data/vehicle_repository.dart';
import 'package:fuel_log/features/service_log/data/service_log_repository.dart';

void main() {
  late AppDatabase db;
  late Vehicle vehicle;
  late FuelLogRepository repo;
  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    await VehicleRepository(db)
        .createVehicle(name: 'QA', type: VehicleType.car, initialOdometer: 100);
    vehicle = await db.select(db.vehicles).getSingle();
    repo = FuelLogRepository(db);
  });
  tearDown(() => db.close());
  Future<int> fill(DateTime time, int km, {bool full = true}) =>
      repo.createFuelLog(
        vehicleId: vehicle.id,
        loggedAt: time,
        odometer: km,
        totalCost: 10000,
        pricePerLiter: 10000,
        volumeLiters: 1,
        isFullTank: full,
      );
  test('historical fuel below initial is valid but cannot lower the floor for subsequent service', () async {
    await fill(vehicle.createdAt.subtract(const Duration(days: 1)), 50);
    final service = ServiceLogRepository(db);
    Future<int> save(int km) => service.createServiceLog(
      vehicleId: vehicle.id,
      loggedAt: vehicle.createdAt,
      odometer: km,
      category: ServiceCategory.oil,
      title: 'Oli',
      totalCost: 0,
    );
    await expectLater(save(75), throwsA(isA<OdometerConsistencyException>()));
    await save(100);
    expect((await db.select(db.serviceLogs).getSingle()).odometer, 100);
  });
  test(
    'tied partial then full uses insertion ID even with reversed query order',
    () async {
      final day = DateTime(2024, 1, 1);
      await fill(day, 100);
      await fill(DateTime(2024, 1, 2), 200, full: false);
      await fill(DateTime(2024, 1, 2), 200);
      final rows = await db.select(db.fuelLogs).get();
      for (final logs in [rows, rows.reversed.toList()]) {
        final result = DashboardAggregator.build(
          vehicle: vehicle,
          fuelLogs: logs,
          serviceLogs: [],
          reminders: [],
          selectedMonth: day,
        );
        expect(result.fuelEfficiencyKmPerLiter, 50);
        expect(result.fuelCostPerKm, 200);
      }
    },
  );
}
