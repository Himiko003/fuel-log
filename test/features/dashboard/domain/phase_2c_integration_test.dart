import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_log/core/database/app_database.dart';
import 'package:fuel_log/core/database/odometer_consistency_service.dart';
import 'package:fuel_log/core/database/tables/service_logs_table.dart';
import 'package:fuel_log/core/database/tables/vehicles_table.dart';
import 'package:fuel_log/features/dashboard/data/dashboard_repository.dart';
import 'package:fuel_log/features/dashboard/domain/dashboard_summary.dart';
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

  group('Phase 2C Integrated Reference Scenario', () {
    test('computes exact expenses, efficiency, cost/km, distribution, and odometer across fuel & service logs', () async {
      final vehicleId = await vehicleRepo.createVehicle(
        name: 'Vario 160',
        type: VehicleType.motorcycle,
        fuelType: 'Pertamax',
        initialOdometer: 52000,
        tankCapacity: 5.5,
      );

      final selectedMonth = DateTime(2026, 5);

      await fuelRepo.createFuelLog(
        vehicleId: vehicleId,
        loggedAt: DateTime(2026, 5, 1, 8, 0),
        odometer: 52000,
        volumeLiters: 5.0,
        pricePerLiter: 12500,
        totalCost: 62500,
        isFullTank: true,
        fuelType: 'Pertamax',
      );

      await fuelRepo.createFuelLog(
        vehicleId: vehicleId,
        loggedAt: DateTime(2026, 5, 5, 8, 0),
        odometer: 52100,
        volumeLiters: 2.0,
        pricePerLiter: 12500,
        totalCost: 25000,
        isFullTank: false,
        fuelType: 'Pertamax',
      );

      await fuelRepo.createFuelLog(
        vehicleId: vehicleId,
        loggedAt: DateTime(2026, 5, 10, 8, 0),
        odometer: 52250,
        volumeLiters: 4.0,
        pricePerLiter: 12500,
        totalCost: 50000,
        isFullTank: true,
        fuelType: 'Pertamax',
      );

      final vehicleBeforeService = await getVehicle(vehicleId);
      final summaryBeforeService = await dashboardRepo
          .watchDashboardSummary(
            vehicle: vehicleBeforeService,
            selectedMonth: selectedMonth,
          )
          .first;

      expect(
        summaryBeforeService.fuelEfficiencyKmPerLiter,
        closeTo(41.6667, 0.001),
      );
      expect(summaryBeforeService.fuelCostPerKm, closeTo(300.0, 0.001));

      await serviceRepo.createServiceLog(
        vehicleId: vehicleId,
        loggedAt: DateTime(2026, 5, 12, 10, 0),
        odometer: 52300,
        category: ServiceCategory.oil,
        title: 'Ganti oli mesin',
        totalCost: 150000,
      );

      await serviceRepo.createServiceLog(
        vehicleId: vehicleId,
        loggedAt: DateTime(2026, 5, 12, 10, 0),
        odometer: 52300,
        category: ServiceCategory.other,
        title: 'Servis berkala',
        totalCost: 0,
      );

      final vehicle = await getVehicle(vehicleId);
      final summary = await dashboardRepo
          .watchDashboardSummary(vehicle: vehicle, selectedMonth: selectedMonth)
          .first;

      expect(summary.monthlyFuelExpense, 137500);
      expect(summary.monthlyServiceExpense, 150000);
      expect(summary.monthlyTotalExpense, 287500);
      expect(summary.monthlyFuelVolumeLiters, 11.0);
      expect(summary.currentOdometer, 52300);

      // Full-to-full interval: 52250 - 52000 = 250 km; consumed = 2 + 4 = 6 L
      expect(summary.fuelEfficiencyKmPerLiter, closeTo(41.6667, 0.001));
      expect(summary.fuelCostPerKm, closeTo(300.0, 0.001));

      // Service records must not alter fuel efficiency or fuel cost/km
      expect(
        summary.fuelEfficiencyKmPerLiter,
        summaryBeforeService.fuelEfficiencyKmPerLiter,
      );
      expect(summary.fuelCostPerKm, summaryBeforeService.fuelCostPerKm);

      // Expense distribution ratios
      final fuelShare =
          summary.monthlyFuelExpense / summary.monthlyTotalExpense;
      final serviceShare =
          summary.monthlyServiceExpense / summary.monthlyTotalExpense;
      expect(fuelShare, closeTo(0.4783, 0.001));
      expect(serviceShare, closeTo(0.5217, 0.001));

      // Recorded travel distance follows documented min-to-max odometer delta across logs in month
      expect(summary.recordedDistanceKm, 300);

      // Recent activity: newest 3, deterministic tie-breaker for identical timestamp & odometer
      expect(summary.recentActivities.length, 3);
      expect(summary.recentActivities[0].title, 'Servis berkala');
      expect(summary.recentActivities[1].title, 'Ganti oli mesin');
      expect(summary.recentActivities[2].odometer, 52250);
    });

    test('isolates second vehicle data and handles cross-month full-to-full intervals', () async {
      final v1 = await vehicleRepo.createVehicle(
        name: 'Motor Utama',
        type: VehicleType.motorcycle,
        initialOdometer: 10000,
      );
      final v2 = await vehicleRepo.createVehicle(
        name: 'Mobil Keluarga',
        type: VehicleType.car,
        initialOdometer: 30000,
      );

      // Vehicle 1: full tank in April, partial + full tank in May
      await fuelRepo.createFuelLog(
        vehicleId: v1,
        loggedAt: DateTime(2026, 4, 28, 9, 0),
        odometer: 10000,
        volumeLiters: 4.0,
        pricePerLiter: 12000,
        totalCost: 48000,
        isFullTank: true,
      );
      await fuelRepo.createFuelLog(
        vehicleId: v1,
        loggedAt: DateTime(2026, 5, 3, 9, 0),
        odometer: 10120,
        volumeLiters: 3.0,
        pricePerLiter: 12000,
        totalCost: 36000,
        isFullTank: false,
      );
      await fuelRepo.createFuelLog(
        vehicleId: v1,
        loggedAt: DateTime(2026, 5, 8, 9, 0),
        odometer: 10200,
        volumeLiters: 2.0,
        pricePerLiter: 12000,
        totalCost: 24000,
        isFullTank: true,
      );

      // Vehicle 2: independent expense in May
      await serviceRepo.createServiceLog(
        vehicleId: v2,
        loggedAt: DateTime(2026, 5, 6, 14, 0),
        odometer: 30200,
        category: ServiceCategory.tire,
        title: 'Spooring & balancing',
        totalCost: 200000,
      );

      final v1SummaryMay = await dashboardRepo
          .watchDashboardSummary(
            vehicle: await getVehicle(v1),
            selectedMonth: DateTime(2026, 5),
          )
          .first;

      final v2SummaryMay = await dashboardRepo
          .watchDashboardSummary(
            vehicle: await getVehicle(v2),
            selectedMonth: DateTime(2026, 5),
          )
          .first;

      // Cross-month interval ends in May: 200 km / (3 + 2) L = 40 km/L
      expect(v1SummaryMay.monthlyFuelExpense, 60000);
      expect(v1SummaryMay.monthlyServiceExpense, 0);
      expect(v1SummaryMay.fuelEfficiencyKmPerLiter, closeTo(40.0, 0.001));
      expect(v1SummaryMay.fuelCostPerKm, closeTo(300.0, 0.001));
      expect(v1SummaryMay.currentOdometer, 10200);

      // Vehicle 2 remains completely isolated
      expect(v2SummaryMay.monthlyFuelExpense, 0);
      expect(v2SummaryMay.monthlyServiceExpense, 200000);
      expect(v2SummaryMay.fuelEfficiencyKmPerLiter, isNull);
      expect(v2SummaryMay.currentOdometer, 30200);
    });

    test('rejects invalid historical odometer, preserves atomicity on rollback, and reconciles on edit/delete', () async {
      final v1 = await vehicleRepo.createVehicle(
        name: 'Motor Uji',
        type: VehicleType.motorcycle,
        initialOdometer: 1000,
      );
      final v2 = await vehicleRepo.createVehicle(
        name: 'Mobil Lain',
        type: VehicleType.car,
        initialOdometer: 5000,
      );

      final f1 = await fuelRepo.createFuelLog(
        vehicleId: v1,
        loggedAt: DateTime(2026, 5, 1, 8, 0),
        odometer: 1000,
        volumeLiters: 3.0,
        pricePerLiter: 10000,
        totalCost: 30000,
        isFullTank: true,
      );
      final s1 = await serviceRepo.createServiceLog(
        vehicleId: v1,
        loggedAt: DateTime(2026, 5, 5, 8, 0),
        odometer: 1300,
        category: ServiceCategory.oil,
        title: 'Ganti oli mesin',
        totalCost: 75000,
      );

      // Invalid historical odometer (between May 1 (1000) and May 5 (1300), trying 1350 > 1300)
      await expectLater(
        () => fuelRepo.createFuelLog(
          vehicleId: v1,
          loggedAt: DateTime(2026, 5, 3, 8, 0),
          odometer: 1350,
          volumeLiters: 2.0,
          pricePerLiter: 10000,
          totalCost: 20000,
          isFullTank: true,
        ),
        throwsA(isA<OdometerConsistencyException>()),
      );
      expect((await getVehicle(v1)).currentOdometer, 1300);

      // Cross-vehicle isolation: updating or deleting v1 log with v2 ID must fail / affect 0
      final crossUpdate = await fuelRepo.updateFuelLog(
        id: f1,
        vehicleId: v2,
        loggedAt: DateTime(2026, 5, 1, 8, 0),
        odometer: 5100,
        volumeLiters: 4.0,
        pricePerLiter: 10000,
        totalCost: 40000,
        isFullTank: true,
      );
      expect(crossUpdate, isFalse);
      expect((await getVehicle(v1)).currentOdometer, 1300);
      expect((await getVehicle(v2)).currentOdometer, 5000);

      // Delete highest odometer service log -> reconciles back to 1000
      await serviceRepo.deleteServiceLog(id: s1, vehicleId: v1);
      expect((await getVehicle(v1)).currentOdometer, 1000);

      // Update remaining fuel log odometer -> reconciles to 1150
      await fuelRepo.updateFuelLog(
        id: f1,
        vehicleId: v1,
        loggedAt: DateTime(2026, 5, 1, 8, 0),
        odometer: 1150,
        volumeLiters: 3.0,
        pricePerLiter: 10000,
        totalCost: 30000,
        isFullTank: true,
      );
      expect((await getVehicle(v1)).currentOdometer, 1150);
    });

    test('orders fuel before service deterministically when loggedAt, odometer, and id are identical', () async {
      final vehicle = Vehicle(
        id: 1,
        name: 'Test',
        type: VehicleType.motorcycle,
        fuelType: 'Pertamax',
        initialOdometer: 1000,
        currentOdometer: 1200,
        isArchived: false,
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1),
      );
      final sameTime = DateTime(2026, 5, 10, 12, 0);
      final summary = DashboardAggregator.build(
        vehicle: vehicle,
        selectedMonth: DateTime(2026, 5),
        fuelLogs: [
          FuelLog(
            id: 7,
            vehicleId: 1,
            loggedAt: sameTime,
            odometer: 1200,
            volumeLiters: 3,
            pricePerLiter: 10000,
            totalCost: 30000,
            isFullTank: true,
            fuelType: 'Pertamax',
            createdAt: sameTime,
            updatedAt: sameTime,
          ),
        ],
        serviceLogs: [
          ServiceLog(
            id: 7,
            vehicleId: 1,
            loggedAt: sameTime,
            odometer: 1200,
            category: ServiceCategory.oil,
            title: 'Ganti oli mesin',
            totalCost: 50000,
            createdAt: sameTime,
            updatedAt: sameTime,
          ),
        ],
        reminders: const [],
      );

      expect(summary.recentActivities.length, 2);
      expect(summary.recentActivities[0].isFuel, isFalse);
      expect(summary.recentActivities[1].isFuel, isTrue);
    });
  });
}
