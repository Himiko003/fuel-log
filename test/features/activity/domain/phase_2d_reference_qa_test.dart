import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_log/core/database/app_database.dart';
import 'package:fuel_log/core/database/tables/service_logs_table.dart';
import 'package:fuel_log/core/database/tables/vehicles_table.dart';
import 'package:fuel_log/features/activity/data/activity_repository.dart';
import 'package:fuel_log/features/activity/domain/activity_filter.dart';
import 'package:fuel_log/features/activity/domain/activity_item.dart';
import 'package:fuel_log/features/activity/domain/activity_query.dart';
import 'package:fuel_log/features/dashboard/data/dashboard_repository.dart';
import 'package:fuel_log/features/fuel_log/data/fuel_log_repository.dart';
import 'package:fuel_log/features/garage/data/vehicle_repository.dart';
import 'package:fuel_log/features/service_log/data/service_log_repository.dart';

void main() {
  late AppDatabase db;
  late VehicleRepository vehicleRepo;
  late FuelLogRepository fuelRepo;
  late ServiceLogRepository serviceRepo;
  late ActivityRepository activityRepo;
  late DashboardRepository dashboardRepo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    vehicleRepo = VehicleRepository(db);
    fuelRepo = FuelLogRepository(db);
    serviceRepo = ServiceLogRepository(db);
    activityRepo = ActivityRepository(
      fuelLogRepository: fuelRepo,
      serviceLogRepository: serviceRepo,
    );
    dashboardRepo = DashboardRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  Future<Vehicle> getVehicle(int id) {
    return (db.select(db.vehicles)..where((v) => v.id.equals(id))).getSingle();
  }

  Future<
    ({
      int vehicleId,
      int fuel1Id,
      int fuel2Id,
      int fuel3Id,
      int service1Id,
      int service2Id,
      DateTime month,
    })
  >
  seedBaseline() async {
    final vehicleId = await vehicleRepo.createVehicle(
      name: 'Vario 160 QA',
      type: VehicleType.motorcycle,
      initialOdometer: 52000,
    );
    final month = DateTime(2026, 5);

    final f1 = await fuelRepo.createFuelLog(
      vehicleId: vehicleId,
      loggedAt: DateTime(2026, 5, 1, 8, 0),
      odometer: 52000,
      volumeLiters: 5.0,
      pricePerLiter: 12500,
      totalCost: 62500,
      isFullTank: true,
    );
    final f2 = await fuelRepo.createFuelLog(
      vehicleId: vehicleId,
      loggedAt: DateTime(2026, 5, 5, 8, 0),
      odometer: 52100,
      volumeLiters: 2.0,
      pricePerLiter: 12500,
      totalCost: 25000,
      isFullTank: false,
    );
    final f3 = await fuelRepo.createFuelLog(
      vehicleId: vehicleId,
      loggedAt: DateTime(2026, 5, 10, 8, 0),
      odometer: 52250,
      volumeLiters: 4.0,
      pricePerLiter: 12500,
      totalCost: 50000,
      isFullTank: true,
    );
    final s1 = await serviceRepo.createServiceLog(
      vehicleId: vehicleId,
      loggedAt: DateTime(2026, 5, 12, 9, 0),
      odometer: 52300,
      category: ServiceCategory.oil,
      title: 'Ganti oli mesin',
      totalCost: 150000,
    );
    final s2 = await serviceRepo.createServiceLog(
      vehicleId: vehicleId,
      loggedAt: DateTime(2026, 5, 12, 10, 0),
      odometer: 52300,
      category: ServiceCategory.other,
      title: 'Servis berkala',
      totalCost: 0,
    );

    return (
      vehicleId: vehicleId,
      fuel1Id: f1,
      fuel2Id: f2,
      fuel3Id: f3,
      service1Id: s1,
      service2Id: s2,
      month: month,
    );
  }

  group('Phase 2D Integrated Reference Dataset & Scenarios A-G', () {
    test('verifies baseline expectations', () async {
      final b = await seedBaseline();
      final summary = await dashboardRepo
          .watchDashboardSummary(
            vehicle: await getVehicle(b.vehicleId),
            selectedMonth: b.month,
          )
          .first;
      final activitySummary = ActivityQueryProcessor.summarize(
        await activityRepo.getActivitiesByVehicle(b.vehicleId),
      );

      expect(summary.monthlyFuelExpense, 137500);
      expect(summary.monthlyServiceExpense, 150000);
      expect(summary.monthlyTotalExpense, 287500);
      expect(summary.monthlyFuelVolumeLiters, 11.0);
      expect(summary.currentOdometer, 52300);
      expect(summary.recordedDistanceKm, 300);
      expect(summary.fuelEfficiencyKmPerLiter, closeTo(41.6667, 0.001));
      expect(summary.fuelCostPerKm, closeTo(300.0, 0.001));
      expect(activitySummary.totalCount, 5);
    });

    test(
      'Scenario A: edit service cost leaves fuel efficiency & volume unchanged',
      () async {
        final b = await seedBaseline();
        await serviceRepo.updateServiceLog(
          id: b.service1Id,
          vehicleId: b.vehicleId,
          loggedAt: DateTime(2026, 5, 12, 9, 0),
          odometer: 52300,
          category: ServiceCategory.oil,
          title: 'Ganti oli mesin',
          totalCost: 175000,
        );

        final summary = await dashboardRepo
            .watchDashboardSummary(
              vehicle: await getVehicle(b.vehicleId),
              selectedMonth: b.month,
            )
            .first;
        final activities = await activityRepo.getActivitiesByVehicle(
          b.vehicleId,
        );

        expect(summary.monthlyTotalExpense, 312500);
        expect(summary.fuelEfficiencyKmPerLiter, closeTo(41.6667, 0.001));
        expect(summary.monthlyFuelVolumeLiters, 11.0);
        expect(activities.length, 5);
      },
    );

    test(
      'Scenario B: edit final fuel volume recalculates efficiency and Rp/km',
      () async {
        final b = await seedBaseline();
        await fuelRepo.updateFuelLog(
          id: b.fuel3Id,
          vehicleId: b.vehicleId,
          loggedAt: DateTime(2026, 5, 10, 8, 0),
          odometer: 52250,
          volumeLiters: 5.0,
          pricePerLiter: 12500,
          totalCost: 62500,
          isFullTank: true,
        );

        final summary = await dashboardRepo
            .watchDashboardSummary(
              vehicle: await getVehicle(b.vehicleId),
              selectedMonth: b.month,
            )
            .first;

        expect(summary.monthlyFuelExpense, 150000);
        expect(summary.monthlyTotalExpense, 300000);
        expect(summary.monthlyFuelVolumeLiters, 12.0);
        expect(summary.fuelEfficiencyKmPerLiter, closeTo(35.7143, 0.001));
        expect(summary.fuelCostPerKm, closeTo(350.0, 0.001));
      },
    );

    test('Scenario C: delete partial fuel record updates recorded interval & count', () async {
      final b = await seedBaseline();
      await activityRepo.deleteActivityByIdentity(
        vehicleId: b.vehicleId,
        identity: ActivityIdentity(type: ActivityType.fuel, id: b.fuel2Id),
      );

      final summary = await dashboardRepo
          .watchDashboardSummary(
            vehicle: await getVehicle(b.vehicleId),
            selectedMonth: b.month,
          )
          .first;
      final activities = await activityRepo.getActivitiesByVehicle(b.vehicleId);

      expect(summary.monthlyFuelExpense, 112500);
      expect(summary.monthlyTotalExpense, 262500);
      expect(summary.monthlyFuelVolumeLiters, 9.0);
      expect(summary.fuelEfficiencyKmPerLiter, closeTo(62.5, 0.001));
      expect(summary.fuelCostPerKm, closeTo(200.0, 0.001));
      expect(activities.length, 4);
    });

    test('Scenario D: delete ending full-tank record yields insufficient data without fabrication', () async {
      final b = await seedBaseline();
      await activityRepo.deleteActivityByIdentity(
        vehicleId: b.vehicleId,
        identity: ActivityIdentity(type: ActivityType.fuel, id: b.fuel3Id),
      );

      final summary = await dashboardRepo
          .watchDashboardSummary(
            vehicle: await getVehicle(b.vehicleId),
            selectedMonth: b.month,
          )
          .first;

      expect(summary.monthlyFuelExpense, 87500);
      expect(summary.monthlyTotalExpense, 237500);
      expect(summary.monthlyFuelVolumeLiters, 7.0);
      expect(summary.fuelEfficiencyKmPerLiter, isNull);
      expect(summary.fuelCostPerKm, isNull);
    });

    test('Scenario E: delete paid service keeps 52,300 km odometer from remaining Rp0 service', () async {
      final b = await seedBaseline();
      await activityRepo.deleteActivityByIdentity(
        vehicleId: b.vehicleId,
        identity: ActivityIdentity(
          type: ActivityType.service,
          id: b.service1Id,
        ),
      );

      final summary = await dashboardRepo
          .watchDashboardSummary(
            vehicle: await getVehicle(b.vehicleId),
            selectedMonth: b.month,
          )
          .first;
      final activities = await activityRepo.getActivitiesByVehicle(b.vehicleId);

      expect(summary.monthlyTotalExpense, 137500);
      expect(summary.monthlyServiceExpense, 0);
      expect(summary.currentOdometer, 52300);
      expect(activities.length, 4);
    });

    test('Scenario F: delete both service records reconciles odometer to 52,250 km', () async {
      final b = await seedBaseline();
      await activityRepo.deleteActivityByIdentity(
        vehicleId: b.vehicleId,
        identity: ActivityIdentity(
          type: ActivityType.service,
          id: b.service1Id,
        ),
      );
      await activityRepo.deleteActivityByIdentity(
        vehicleId: b.vehicleId,
        identity: ActivityIdentity(
          type: ActivityType.service,
          id: b.service2Id,
        ),
      );

      final summary = await dashboardRepo
          .watchDashboardSummary(
            vehicle: await getVehicle(b.vehicleId),
            selectedMonth: b.month,
          )
          .first;
      final activities = await activityRepo.getActivitiesByVehicle(b.vehicleId);

      expect(summary.currentOdometer, 52250);
      expect(summary.monthlyTotalExpense, 137500);
      expect(summary.fuelEfficiencyKmPerLiter, closeTo(41.6667, 0.001));
      expect(activities.length, 3);
    });

    test('Scenario G: cross-vehicle lookup, update, and delete are strictly rejected', () async {
      final b = await seedBaseline();
      final v2 = await vehicleRepo.createVehicle(
        name: 'Mobil Kedua',
        type: VehicleType.car,
        initialOdometer: 10000,
      );

      // Mismatched detail lookup
      expect(
        await activityRepo.getActivityByIdentity(
          vehicleId: v2,
          identity: ActivityIdentity(type: ActivityType.fuel, id: b.fuel1Id),
        ),
        isNull,
      );

      // Mismatched update
      final updated = await fuelRepo.updateFuelLog(
        id: b.fuel1Id,
        vehicleId: v2,
        loggedAt: DateTime(2026, 5, 1, 8, 0),
        odometer: 10100,
        volumeLiters: 5.0,
        pricePerLiter: 12500,
        totalCost: 62500,
        isFullTank: true,
      );
      expect(updated, isFalse);

      // Mismatched delete
      final deleted = await activityRepo.deleteActivityByIdentity(
        vehicleId: v2,
        identity: ActivityIdentity(
          type: ActivityType.service,
          id: b.service1Id,
        ),
      );
      expect(deleted, isFalse);

      // Concurrent delete followed by update returns false without recreating
      await activityRepo.deleteActivityByIdentity(
        vehicleId: b.vehicleId,
        identity: ActivityIdentity(type: ActivityType.fuel, id: b.fuel2Id),
      );
      final staleUpdate = await fuelRepo.updateFuelLog(
        id: b.fuel2Id,
        vehicleId: b.vehicleId,
        loggedAt: DateTime(2026, 5, 5, 8, 0),
        odometer: 52100,
        volumeLiters: 2.0,
        pricePerLiter: 12500,
        totalCost: 25000,
        isFullTank: false,
      );
      expect(staleUpdate, isFalse);
      expect(
        (await activityRepo.getActivitiesByVehicle(b.vehicleId)).length,
        4,
      );
      expect((await getVehicle(v2)).currentOdometer, 10000);
    });
  });

  test('edited transaction moving outside selected month disappears naturally from filtered list', () async {
    final b = await seedBaseline();
    await fuelRepo.updateFuelLog(
      id: b.fuel1Id,
      vehicleId: b.vehicleId,
      loggedAt: DateTime(2026, 4, 28, 8, 0),
      odometer: 52000,
      volumeLiters: 5.0,
      pricePerLiter: 12500,
      totalCost: 62500,
      isFullTank: true,
    );

    final allItems = await activityRepo.getActivitiesByVehicle(b.vehicleId);
    final mayItems = ActivityQueryProcessor.applyFilter(
      allItems,
      const ActivityFilter(dateRange: ActivityDateRange.currentMonth()),
      now: DateTime(2026, 5, 15),
    );
    expect(mayItems.length, 4);
    expect(
      mayItems.any((e) => e.id == b.fuel1Id && e is FuelActivityItem),
      isFalse,
    );
  });
}
