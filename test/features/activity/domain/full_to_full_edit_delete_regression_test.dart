import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_log/core/database/app_database.dart';
import 'package:fuel_log/core/database/tables/service_logs_table.dart';
import 'package:fuel_log/core/database/tables/vehicles_table.dart';
import 'package:fuel_log/features/dashboard/data/dashboard_repository.dart';
import 'package:fuel_log/features/fuel_log/data/fuel_log_repository.dart';
import 'package:fuel_log/features/garage/data/vehicle_repository.dart';
import 'package:fuel_log/features/service_log/data/service_log_repository.dart';

void main() {
  late AppDatabase db;
  late VehicleRepository vehicleRepo;
  late FuelLogRepository fuelRepo;
  late ServiceLogRepository serviceRepo;
  late DashboardRepository dashboardRepo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    vehicleRepo = VehicleRepository(db);
    fuelRepo = FuelLogRepository(db);
    serviceRepo = ServiceLogRepository(db);
    dashboardRepo = DashboardRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  Future<Vehicle> getVehicle(int id) {
    return (db.select(db.vehicles)..where((v) => v.id.equals(id))).getSingle();
  }

  test('recalculates full-to-full km/L and Rp/km accurately across edits, tank status toggles, deletions, and service updates', () async {
    final vId = await vehicleRepo.createVehicle(
      name: 'Vario 160',
      type: VehicleType.motorcycle,
      initialOdometer: 10000,
    );
    final month = DateTime(2026, 5);

    final f1 = await fuelRepo.createFuelLog(
      vehicleId: vId,
      loggedAt: DateTime(2026, 5, 1, 8, 0),
      odometer: 10000,
      volumeLiters: 4.0,
      pricePerLiter: 12500,
      totalCost: 50000,
      isFullTank: true,
    );
    final f2 = await fuelRepo.createFuelLog(
      vehicleId: vId,
      loggedAt: DateTime(2026, 5, 5, 8, 0),
      odometer: 10100,
      volumeLiters: 2.0,
      pricePerLiter: 12500,
      totalCost: 25000,
      isFullTank: false,
    );
    final f3 = await fuelRepo.createFuelLog(
      vehicleId: vId,
      loggedAt: DateTime(2026, 5, 10, 8, 0),
      odometer: 10200,
      volumeLiters: 3.0,
      pricePerLiter: 12500,
      totalCost: 37500,
      isFullTank: true,
    );

    // Baseline: 200 km / (2 + 3) L = 40 km/L, (25000 + 37500) / 200 = 312.5 Rp/km
    var summary = await dashboardRepo
        .watchDashboardSummary(
          vehicle: await getVehicle(vId),
          selectedMonth: month,
        )
        .first;
    expect(summary.fuelEfficiencyKmPerLiter, closeTo(40.0, 0.001));
    expect(summary.fuelCostPerKm, closeTo(312.5, 0.001));

    // 1. Edit partial fill volume & cost -> 200 km / (5 + 3) L = 25 km/L
    await fuelRepo.updateFuelLog(
      id: f2,
      vehicleId: vId,
      loggedAt: DateTime(2026, 5, 5, 8, 0),
      odometer: 10100,
      volumeLiters: 5.0,
      pricePerLiter: 12500,
      totalCost: 62500,
      isFullTank: false,
    );
    summary = await dashboardRepo
        .watchDashboardSummary(
          vehicle: await getVehicle(vId),
          selectedMonth: month,
        )
        .first;
    expect(summary.fuelEfficiencyKmPerLiter, closeTo(25.0, 0.001));
    expect(summary.fuelCostPerKm, closeTo(500.0, 0.001));

    // 2. Service add/edit/delete must NOT alter fuel efficiency or Rp/km
    final s1 = await serviceRepo.createServiceLog(
      vehicleId: vId,
      loggedAt: DateTime(2026, 5, 12, 9, 0),
      odometer: 10250,
      category: ServiceCategory.oil,
      title: 'Ganti oli',
      totalCost: 85000,
    );
    summary = await dashboardRepo
        .watchDashboardSummary(
          vehicle: await getVehicle(vId),
          selectedMonth: month,
        )
        .first;
    expect(summary.fuelEfficiencyKmPerLiter, closeTo(25.0, 0.001));
    expect(summary.currentOdometer, 10250);

    await serviceRepo.deleteServiceLog(id: s1, vehicleId: vId);
    expect((await getVehicle(vId)).currentOdometer, 10200);

    // 3. Change ending full tank (f3) to partial -> fewer than 2 full-tank logs -> null
    await fuelRepo.updateFuelLog(
      id: f3,
      vehicleId: vId,
      loggedAt: DateTime(2026, 5, 10, 8, 0),
      odometer: 10200,
      volumeLiters: 3.0,
      pricePerLiter: 12500,
      totalCost: 37500,
      isFullTank: false,
    );
    summary = await dashboardRepo
        .watchDashboardSummary(
          vehicle: await getVehicle(vId),
          selectedMonth: month,
        )
        .first;
    expect(summary.fuelEfficiencyKmPerLiter, isNull);
    expect(summary.fuelCostPerKm, isNull);

    // 4. Toggle f2 (partial) to full tank -> interval f1..f2: 100 km / 5 L = 20 km/L
    await fuelRepo.updateFuelLog(
      id: f2,
      vehicleId: vId,
      loggedAt: DateTime(2026, 5, 5, 8, 0),
      odometer: 10100,
      volumeLiters: 5.0,
      pricePerLiter: 12500,
      totalCost: 62500,
      isFullTank: true,
    );
    summary = await dashboardRepo
        .watchDashboardSummary(
          vehicle: await getVehicle(vId),
          selectedMonth: month,
        )
        .first;
    expect(summary.fuelEfficiencyKmPerLiter, closeTo(20.0, 0.001));

    // 5. Delete starting full tank f1 -> only 1 full tank remains -> null
    await fuelRepo.deleteFuelLog(id: f1, vehicleId: vId);
    summary = await dashboardRepo
        .watchDashboardSummary(
          vehicle: await getVehicle(vId),
          selectedMonth: month,
        )
        .first;
    expect(summary.fuelEfficiencyKmPerLiter, isNull);
    expect(summary.fuelCostPerKm, isNull);
  });
}
