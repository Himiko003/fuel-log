import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_log/core/database/app_database.dart';
import 'package:fuel_log/core/database/tables/service_logs_table.dart';
import 'package:fuel_log/core/database/tables/vehicles_table.dart';
import 'package:fuel_log/core/providers/database_provider.dart';
import 'package:fuel_log/core/providers/preferences_provider.dart';
import 'package:fuel_log/features/activity/data/activity_repository.dart';
import 'package:fuel_log/features/activity/domain/activity_filter.dart';
import 'package:fuel_log/features/activity/domain/activity_item.dart';
import 'package:fuel_log/features/activity/presentation/providers/activity_providers.dart';
import 'package:fuel_log/features/fuel_log/data/fuel_log_repository.dart';
import 'package:fuel_log/features/garage/data/vehicle_repository.dart';
import 'package:fuel_log/features/garage/presentation/providers/vehicle_providers.dart';
import 'package:fuel_log/features/service_log/data/service_log_repository.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  late AppDatabase db;
  late VehicleRepository vehicleRepo;
  late FuelLogRepository fuelRepo;
  late ServiceLogRepository serviceRepo;
  late ActivityRepository activityRepo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    vehicleRepo = VehicleRepository(db);
    fuelRepo = FuelLogRepository(db);
    serviceRepo = ServiceLogRepository(db);
    activityRepo = ActivityRepository(
      fuelLogRepository: fuelRepo,
      serviceLogRepository: serviceRepo,
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('combines fuel and service logs with collision-free identity, vehicle isolation, and reactive mutations', () async {
    final v1 = await vehicleRepo.createVehicle(
      name: 'Vario 160',
      type: VehicleType.motorcycle,
      initialOdometer: 1000,
    );
    final v2 = await vehicleRepo.createVehicle(
      name: 'Brio RS',
      type: VehicleType.car,
      initialOdometer: 5000,
    );

    final f1 = await fuelRepo.createFuelLog(
      vehicleId: v1,
      loggedAt: DateTime(2026, 5, 1, 8, 0),
      odometer: 1000,
      volumeLiters: 4,
      pricePerLiter: 12500,
      totalCost: 50000,
      isFullTank: true,
      fuelType: 'Pertamax',
      stationName: 'SPBU Dago',
    );
    final s1 = await serviceRepo.createServiceLog(
      vehicleId: v1,
      loggedAt: DateTime(2026, 5, 2, 10, 0),
      odometer: 1120,
      category: ServiceCategory.oil,
      title: 'Ganti oli mesin',
      totalCost: 85000,
      workshopName: 'AHASS',
    );
    await fuelRepo.createFuelLog(
      vehicleId: v2,
      loggedAt: DateTime(2026, 5, 3, 9, 0),
      odometer: 5100,
      volumeLiters: 10,
      pricePerLiter: 12500,
      totalCost: 125000,
      isFullTank: true,
    );

    // Both first rows have numeric ID 1 -> composite identity distinguishes them
    expect(f1, 1);
    expect(s1, 1);

    final v1Items = await activityRepo.getActivitiesByVehicle(v1);
    expect(v1Items.length, 2);
    expect(v1Items[0].identity.key, 'service:1');
    expect(v1Items[1].identity.key, 'fuel:1');

    // Lookup scoped to vehicleId prevents cross-vehicle leakage
    final foundFuel = await activityRepo.getActivityByIdentity(
      vehicleId: v1,
      identity: const ActivityIdentity(type: ActivityType.fuel, id: 1),
    );
    expect(foundFuel, isA<FuelActivityItem>());
    expect(
      await activityRepo.getActivityByIdentity(
        vehicleId: v2,
        identity: const ActivityIdentity(type: ActivityType.service, id: 1),
      ),
      isNull,
    );

    // Cross-vehicle delete must fail cleanly without touching v1
    final crossDeleted = await activityRepo.deleteActivityByIdentity(
      vehicleId: v2,
      identity: const ActivityIdentity(type: ActivityType.service, id: 1),
    );
    expect(crossDeleted, isFalse);
    expect((await activityRepo.getActivitiesByVehicle(v1)).length, 2);

    // Reactive watch emits updates on delete and reconciles vehicle currentOdometer
    final streamEvents = <int>[];
    final sub = activityRepo
        .watchActivitiesByVehicle(v1)
        .listen((rows) => streamEvents.add(rows.length));
    await Future<void>.delayed(const Duration(milliseconds: 50));

    final deleted = await activityRepo.deleteActivityByIdentity(
      vehicleId: v1,
      identity: const ActivityIdentity(type: ActivityType.service, id: 1),
    );
    expect(deleted, isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(streamEvents, [2, 1]);
    final updatedV1 = await (db.select(
      db.vehicles,
    )..where((v) => v.id.equals(v1))).getSingle();
    expect(updatedV1.currentOdometer, 1000);

    await sub.cancel();
  });

  test('Riverpod providers react to active vehicle switching, filters, and search without distorting summary', () async {
    final v1 = await vehicleRepo.createVehicle(
      name: 'Motor 1',
      type: VehicleType.motorcycle,
      initialOdometer: 1000,
    );
    final v2 = await vehicleRepo.createVehicle(
      name: 'Mobil 2',
      type: VehicleType.car,
      initialOdometer: 2000,
    );

    await fuelRepo.createFuelLog(
      vehicleId: v1,
      loggedAt: DateTime(2026, 5, 10, 8, 0),
      odometer: 1000,
      volumeLiters: 4,
      pricePerLiter: 10000,
      totalCost: 40000,
      isFullTank: true,
      stationName: 'Pertamina',
    );
    await serviceRepo.createServiceLog(
      vehicleId: v1,
      loggedAt: DateTime(2026, 5, 11, 8, 0),
      odometer: 1050,
      category: ServiceCategory.other,
      title: 'Servis gratis',
      totalCost: 0,
    );
    await fuelRepo.createFuelLog(
      vehicleId: v2,
      loggedAt: DateTime(2026, 5, 12, 8, 0),
      odometer: 2000,
      volumeLiters: 20,
      pricePerLiter: 12500,
      totalCost: 250000,
      isFullTank: true,
    );

    SharedPreferences.setMockInitialValues({
      PreferenceKeys.activeVehicleId: v1,
    });
    final prefs = await SharedPreferences.getInstance();

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        appDatabaseProvider.overrideWithValue(db),
      ],
    );
    addTearDown(container.dispose);

    // Wait for vehicles stream & active vehicle activities stream
    container
        .read(activityDateRangeProvider.notifier)
        .setRange(const ActivityDateRange.allDates());
    container.listen(vehiclesStreamProvider, (_, _) {});
    await container.read(vehiclesStreamProvider.future);
    container.listen(activeVehicleActivitiesProvider, (_, _) {});
    await container.read(activeVehicleActivitiesProvider.future);

    expect(container.read(activeVehicleProvider)?.id, v1);
    expect(container.read(activityResultCountProvider), 2);
    expect(
      container.read(activitySummaryProvider).value?.combinedExpense,
      40000,
    );

    // Search & type filter narrow the list without altering period summary
    container.read(activitySearchQueryProvider.notifier).setQuery('gratis');
    container
        .read(activityTypeFilterProvider.notifier)
        .setType(ActivityTypeFilter.serviceOnly);

    expect(container.read(activityResultCountProvider), 1);
    expect(container.read(activitySummaryProvider).value?.totalCount, 2);
    expect(
      container.read(activitySummaryProvider).value?.combinedExpense,
      40000,
    );

    // Switch active vehicle -> results switch cleanly to v2
    container.read(activitySearchQueryProvider.notifier).clear();
    container
        .read(activityTypeFilterProvider.notifier)
        .setType(ActivityTypeFilter.all);
    await container
        .read(activeVehicleIdProvider.notifier)
        .setActiveVehicleId(v2);
    await container.read(activeVehicleActivitiesProvider.future);

    expect(container.read(activeVehicleProvider)?.id, v2);
    expect(container.read(activityResultCountProvider), 1);
    expect(
      container.read(activitySummaryProvider).value?.combinedExpense,
      250000,
    );
  });
}
