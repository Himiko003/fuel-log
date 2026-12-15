import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_log/core/database/app_database.dart';
import 'package:fuel_log/core/database/odometer_consistency_service.dart';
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

  Future<Vehicle> getVehicle(int id) async {
    return (db.select(db.vehicles)..where((v) => v.id.equals(id))).getSingle();
  }

  test(
    'supports Fuel CRUD, partial-fill efficiency, and odometer reconciliation',
    () async {
      final vehicleId = await vehicleRepo.createVehicle(
        name: 'Honda HR-V',
        type: VehicleType.car,
        initialOdometer: 50000,
      );

      final baseDate = DateTime.now();

      // 1. Create full-tank start
      final id1 = await fuelRepo.createFuelLog(
        vehicleId: vehicleId,
        loggedAt: baseDate.add(const Duration(minutes: 1)),
        odometer: 50000,
        totalCost: 300000,
        pricePerLiter: 12500,
        volumeLiters: 24,
        isFullTank: true,
        fuelType: 'Pertamax',
        stationName: 'Pertamina',
      );
      expect((await getVehicle(vehicleId)).currentOdometer, 50000);

      // 2. Create partial fill
      final id2 = await fuelRepo.createFuelLog(
        vehicleId: vehicleId,
        loggedAt: baseDate.add(const Duration(days: 2)),
        odometer: 50200,
        totalCost: 125000,
        pricePerLiter: 12500,
        volumeLiters: 10,
        isFullTank: false,
      );
      expect((await getVehicle(vehicleId)).currentOdometer, 50200);

      // 3. Create closing full fill (500 km / (10 + 15) L = 20.0 km/L)
      final id3 = await fuelRepo.createFuelLog(
        vehicleId: vehicleId,
        loggedAt: baseDate.add(const Duration(days: 5)),
        odometer: 50500,
        totalCost: 187500,
        pricePerLiter: 12500,
        volumeLiters: 15,
        isFullTank: true,
      );
      expect((await getVehicle(vehicleId)).currentOdometer, 50500);

      // Read & verify fields
      final readLog = await fuelRepo.getFuelLogById(
        id: id1,
        vehicleId: vehicleId,
      );
      expect(readLog, isNotNull);
      expect(readLog!.fuelType, 'Pertamax');
      expect(readLog.stationName, 'Pertamina');

      // Dashboard reactive stream reflects partial + full-to-full calculation
      final vehicle = await getVehicle(vehicleId);
      final summary = await dashboardRepo
          .watchDashboardSummary(
            vehicle: vehicle,
            selectedMonth: DateTime(baseDate.year, baseDate.month),
          )
          .first;
      expect(summary.fuelEfficiencyKmPerLiter, closeTo(20.0, 0.001));

      // Update highest log odometer -> reconciles currentOdometer
      final updated = await fuelRepo.updateFuelLog(
        id: id3,
        vehicleId: vehicleId,
        loggedAt: baseDate.add(const Duration(days: 5)),
        odometer: 50550,
        totalCost: 187500,
        pricePerLiter: 12500,
        volumeLiters: 15,
        isFullTank: true,
      );
      expect(updated, isTrue);
      expect((await getVehicle(vehicleId)).currentOdometer, 50550);

      // Delete highest log -> reconciles currentOdometer back to id2 (50200)
      final deletedCount = await fuelRepo.deleteFuelLog(
        id: id3,
        vehicleId: vehicleId,
      );
      expect(deletedCount, 1);
      expect((await getVehicle(vehicleId)).currentOdometer, 50200);

      // Delete remaining -> reconciles back to initialOdometer (50000)
      await fuelRepo.deleteFuelLog(id: id2, vehicleId: vehicleId);
      await fuelRepo.deleteFuelLog(id: id1, vehicleId: vehicleId);
      expect((await getVehicle(vehicleId)).currentOdometer, 50000);
    },
  );

  test('supports Service CRUD including Rp0 warranty service', () async {
    final vehicleId = await vehicleRepo.createVehicle(
      name: 'Vario 160',
      type: VehicleType.motorcycle,
      initialOdometer: 10000,
    );

    final now = DateTime.now();
    final id = await serviceRepo.createServiceLog(
      vehicleId: vehicleId,
      loggedAt: now.add(const Duration(minutes: 1)),
      odometer: 10250,
      category: ServiceCategory.oil,
      title: 'Servis Garansi Gratis',
      totalCost: 0,
      workshopName: 'AHASS',
    );

    final log = await serviceRepo.getServiceLogById(
      id: id,
      vehicleId: vehicleId,
    );
    expect(log, isNotNull);
    expect(log!.totalCost, 0);
    expect(log.title, 'Servis Garansi Gratis');
    expect((await getVehicle(vehicleId)).currentOdometer, 10250);

    await serviceRepo.updateServiceLog(
      id: id,
      vehicleId: vehicleId,
      loggedAt: now.add(const Duration(minutes: 1)),
      odometer: 10300,
      category: ServiceCategory.engine,
      title: 'Servis Berkala',
      totalCost: 150000,
    );
    expect((await getVehicle(vehicleId)).currentOdometer, 10300);

    await serviceRepo.deleteServiceLog(id: id, vehicleId: vehicleId);
    expect((await getVehicle(vehicleId)).currentOdometer, 10000);
  });

  test('enforces vehicle isolation across CRUD operations', () async {
    final carId = await vehicleRepo.createVehicle(
      name: 'Car A',
      type: VehicleType.car,
      initialOdometer: 1000,
    );
    final bikeId = await vehicleRepo.createVehicle(
      name: 'Bike B',
      type: VehicleType.motorcycle,
      initialOdometer: 2000,
    );

    final now = DateTime.now().add(const Duration(minutes: 1));
    final carFuelId = await fuelRepo.createFuelLog(
      vehicleId: carId,
      loggedAt: now,
      odometer: 1100,
      totalCost: 100000,
      pricePerLiter: 10000,
      volumeLiters: 10,
      isFullTank: true,
    );
    final bikeServiceId = await serviceRepo.createServiceLog(
      vehicleId: bikeId,
      loggedAt: now,
      odometer: 2100,
      category: ServiceCategory.tire,
      title: 'Tambal Ban',
      totalCost: 20000,
    );

    // Cross-vehicle read/update/delete must not touch other vehicle's logs
    expect(
      await fuelRepo.getFuelLogById(id: carFuelId, vehicleId: bikeId),
      isNull,
    );
    expect(
      await fuelRepo.updateFuelLog(
        id: carFuelId,
        vehicleId: bikeId,
        loggedAt: now,
        odometer: 2200,
        totalCost: 50000,
        pricePerLiter: 10000,
        volumeLiters: 5,
        isFullTank: true,
      ),
      isFalse,
    );
    expect(await fuelRepo.deleteFuelLog(id: carFuelId, vehicleId: bikeId), 0);
    expect(
      await fuelRepo.getFuelLogById(id: carFuelId, vehicleId: carId),
      isNotNull,
    );

    expect(
      await serviceRepo.getServiceLogById(id: bikeServiceId, vehicleId: carId),
      isNull,
    );
    expect(
      await serviceRepo.deleteServiceLog(id: bikeServiceId, vehicleId: carId),
      0,
    );
    expect(
      await serviceRepo.getServiceLogById(id: bikeServiceId, vehicleId: bikeId),
      isNotNull,
    );
  });

  test('supports historical inserts, cross-table odometer validation, equal readings, and atomic rollback', () async {
    final vehicleId = await vehicleRepo.createVehicle(
      name: 'Jazz',
      type: VehicleType.car,
      initialOdometer: 50000,
    );

    final vehicle = await getVehicle(vehicleId);
    final day1 = vehicle.createdAt.subtract(const Duration(days: 5));
    final day2 = vehicle.createdAt.add(const Duration(days: 1));
    final day3 = vehicle.createdAt.add(const Duration(days: 2));

    // Current fuel log at 50.200 km
    await fuelRepo.createFuelLog(
      vehicleId: vehicleId,
      loggedAt: day2,
      odometer: 50200,
      totalCost: 200000,
      pricePerLiter: 10000,
      volumeLiters: 20,
      isFullTank: true,
    );
    expect((await getVehicle(vehicleId)).currentOdometer, 50200);

    // Historical insert before vehicle.createdAt with odometer < initialOdometer (49.500 km)
    // Must succeed AND must NOT lower currentOdometer (stays 50.200 km)
    await fuelRepo.createFuelLog(
      vehicleId: vehicleId,
      loggedAt: day1,
      odometer: 49500,
      totalCost: 150000,
      pricePerLiter: 10000,
      volumeLiters: 15,
      isFullTank: true,
    );
    expect((await getVehicle(vehicleId)).currentOdometer, 50200);

    // Equal odometer reading at day2 + 1 hour (service at same station/odometer) -> allowed
    await serviceRepo.createServiceLog(
      vehicleId: vehicleId,
      loggedAt: day2.add(const Duration(hours: 1)),
      odometer: 50200,
      category: ServiceCategory.other,
      title: 'Cek Tekanan Ban',
      totalCost: 0,
    );

    // Cross-table violation: service log at day3 with odometer 50.100 (< 50.200) must fail
    // and roll back atomically leaving no partial row and currentOdometer unchanged.
    await expectLater(
      () => serviceRepo.createServiceLog(
        vehicleId: vehicleId,
        loggedAt: day3,
        odometer: 50100,
        category: ServiceCategory.oil,
        title: 'Ganti Oli',
        totalCost: 300000,
      ),
      throwsA(isA<OdometerConsistencyException>()),
    );
    expect(
      await serviceRepo.watchServiceLogsByVehicle(vehicleId).first,
      hasLength(1),
    );
    expect((await getVehicle(vehicleId)).currentOdometer, 50200);

    // Historical violation: fuel log between day1 (49500) and day2 (50200) with 50300 (> 50200) fails
    await expectLater(
      () => fuelRepo.createFuelLog(
        vehicleId: vehicleId,
        loggedAt: vehicle.createdAt.subtract(const Duration(days: 2)),
        odometer: 50300,
        totalCost: 100000,
        pricePerLiter: 10000,
        volumeLiters: 10,
        isFullTank: true,
      ),
      throwsA(isA<OdometerConsistencyException>()),
    );
  });

  test(
    'triggers reactive DashboardRepository updates on fuel & service CRUD',
    () async {
      final vehicleId = await vehicleRepo.createVehicle(
        name: 'Brio',
        type: VehicleType.car,
        initialOdometer: 20000,
      );
      final vehicle = await getVehicle(vehicleId);
      final now = DateTime.now().add(const Duration(minutes: 1));

      final emissions = <double>[];
      final sub = dashboardRepo
          .watchDashboardSummary(
            vehicle: vehicle,
            selectedMonth: DateTime(now.year, now.month),
          )
          .listen((s) => emissions.add(s.monthlyTotalExpense));

      await Future<void>.delayed(const Duration(milliseconds: 20));
      await fuelRepo.createFuelLog(
        vehicleId: vehicleId,
        loggedAt: now,
        odometer: 20100,
        totalCost: 100000,
        pricePerLiter: 10000,
        volumeLiters: 10,
        isFullTank: true,
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await serviceRepo.createServiceLog(
        vehicleId: vehicleId,
        loggedAt: now.add(const Duration(hours: 1)),
        odometer: 20150,
        category: ServiceCategory.oil,
        title: 'Ganti Oli',
        totalCost: 250000,
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await sub.cancel();

      expect(emissions.first, 0);
      expect(emissions, containsAll([0, 100000, 350000]));
    },
  );
}
