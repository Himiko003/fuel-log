import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_log/core/database/app_database.dart';
import 'package:fuel_log/core/database/tables/reminders_table.dart';
import 'package:fuel_log/core/database/tables/service_logs_table.dart';
import 'package:fuel_log/core/database/tables/vehicles_table.dart';
import 'package:fuel_log/core/providers/database_provider.dart';
import 'package:fuel_log/core/providers/preferences_provider.dart';
import 'package:fuel_log/features/activity/presentation/providers/activity_providers.dart';
import 'package:fuel_log/features/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:fuel_log/features/fuel_log/data/fuel_log_repository.dart';
import 'package:fuel_log/features/garage/data/vehicle_repository.dart';
import 'package:fuel_log/features/garage/presentation/providers/vehicle_providers.dart';
import 'package:fuel_log/features/insights/presentation/providers/analytics_providers.dart';
import 'package:fuel_log/features/service_log/data/service_log_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';
// Test the failure path at the plugin boundary.
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

class _FailingStore extends InMemorySharedPreferencesStore {
  _FailingStore(super.data) : super.withData();
  bool failWrites = false;

  @override
  Future<bool> setValue(String valueType, String key, Object value) async =>
      failWrites ? false : super.setValue(valueType, key, value);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late VehicleRepository vehicles;
  late int first;
  late int second;
  final date = DateTime(2024, 5, 10);

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    vehicles = VehicleRepository(db);
    first = await vehicles.createVehicle(
      name: 'Mobil',
      type: VehicleType.car,
      initialOdometer: 100,
    );
    second = await vehicles.createVehicle(
      name: 'Motor',
      type: VehicleType.motorcycle,
      initialOdometer: 200,
    );
  });
  tearDown(() => db.close());

  Future<ProviderContainer> connect(
    int selected, {
    _FailingStore? store,
  }) async {
    SharedPreferences.setMockInitialValues({
      PreferenceKeys.activeVehicleId: selected,
    });
    if (store != null) SharedPreferencesStorePlatform.instance = store;
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        sharedPreferencesProvider.overrideWithValue(prefs),
        analyticsReferenceDateProvider.overrideWithValue(date),
      ],
    );
    addTearDown(container.dispose);
    container.read(selectedDashboardMonthProvider.notifier).setMonth(date);
    container.listen(vehiclesStreamProvider, (_, _) {});
    await container
        .read(vehiclesStreamProvider.future)
        .timeout(const Duration(seconds: 5));
    return container;
  }

  Future<void> settled(ProviderContainer c, int? id) async {
    final ready = Completer<void>();
    final sub = c.listen(activeVehicleProvider, (_, value) {
      if (value?.id == id && !ready.isCompleted) ready.complete();
    }, fireImmediately: true);
    try {
      await ready.future.timeout(const Duration(seconds: 5));
      await c.read(activeVehicleIdProvider.notifier).reconcile();
    } finally {
      sub.close();
    }
  }

  Future<int> addFuel(int id, int odometer) =>
      FuelLogRepository(db).createFuelLog(
        vehicleId: id,
        loggedAt: date,
        odometer: odometer,
        totalCost: 40000,
        pricePerLiter: 10000,
        volumeLiters: 4,
        isFullTank: true,
        fuelType: 'Pertalite',
      );
  Future<int> addService(int id, int odometer) =>
      ServiceLogRepository(db).createServiceLog(
        vehicleId: id,
        loggedAt: date,
        odometer: odometer,
        category: ServiceCategory.oil,
        title: 'Oli',
        totalCost: 25000,
      );

  test(
    'archive and restore preserve identity, odometer and owned history',
    () async {
      expect((await vehicles.getActiveVehicles()).map((v) => v.id), [
        first,
        second,
      ]);
      await addFuel(first, 150);
      await addService(first, 160);
      final reminder = await db
          .into(db.reminders)
          .insert(
            RemindersCompanion.insert(
              vehicleId: first,
              title: 'Servis',
              triggerType: ReminderTriggerType.odometer,
            ),
          );
      final detail = StreamIterator(vehicles.watchVehicleById(first));
      addTearDown(detail.cancel);
      expect(await detail.moveNext(), isTrue);
      expect(detail.current?.isArchived, isFalse);
      await vehicles.archiveVehicle(first);
      expect(await detail.moveNext(), isTrue);
      expect(detail.current?.isArchived, isTrue);
      expect(detail.current?.currentOdometer, 160);
      expect((await vehicles.getArchivedVehicles()).single.id, first);
      expect((await db.select(db.fuelLogs).getSingle()).vehicleId, first);
      expect((await db.select(db.serviceLogs).getSingle()).vehicleId, first);
      final savedReminder = await db.select(db.reminders).getSingle();
      expect((savedReminder.id, savedReminder.vehicleId), (reminder, first));

      // A form can retain this ID after the vehicle has left the switcher.
      await expectLater(addFuel(first, 170), throwsArgumentError);
      await expectLater(addService(first, 170), throwsArgumentError);
      expect((await db.select(db.fuelLogs).get()).length, 1);
      expect((await db.select(db.serviceLogs).get()).length, 1);
      expect((await vehicles.getVehicleById(second))?.currentOdometer, 200);
      await vehicles.restoreVehicle(first);
      expect(await detail.moveNext(), isTrue);
      expect(detail.current?.isArchived, isFalse);
      expect(detail.current?.currentOdometer, 160);
      await addFuel(first, 170);
      await addService(first, 180);
    },
  );

  test(
    'archived vehicle rejects stale transaction updates and deletes',
    () async {
      final fuelId = await addFuel(first, 150);
      final serviceId = await addService(first, 160);
      final fuel = FuelLogRepository(db);
      final service = ServiceLogRepository(db);
      final beforeFuel = await db.select(db.fuelLogs).getSingle();
      final beforeService = await db.select(db.serviceLogs).getSingle();
      await vehicles.archiveVehicle(first);

      expect(await fuel.deleteFuelLog(id: fuelId, vehicleId: first), 0);
      expect(
        await service.deleteServiceLog(id: serviceId, vehicleId: first),
        0,
      );
      await expectLater(
        fuel.updateFuelLog(
          id: fuelId,
          vehicleId: first,
          loggedAt: date,
          odometer: 160,
          totalCost: 50000,
          pricePerLiter: 12500,
          volumeLiters: 4,
          isFullTank: true,
        ),
        throwsArgumentError,
      );
      await expectLater(
        service.updateServiceLog(
          id: serviceId,
          vehicleId: first,
          loggedAt: date,
          odometer: 165,
          title: 'Servis baru',
          category: ServiceCategory.oil,
          totalCost: 10000,
        ),
        throwsArgumentError,
      );
      expect(await db.select(db.fuelLogs).getSingle(), beforeFuel);
      expect(await db.select(db.serviceLogs).getSingle(), beforeService);
      expect((await vehicles.getVehicleById(first))?.currentOdometer, 160);
    },
  );

  test(
    'metadata update validates fields and preserves historical snapshots',
    () async {
      await addFuel(first, 150);
      await vehicles.updateVehicle(
        id: first,
        name: '  Mobil baru ',
        type: VehicleType.other,
        plateNumber: ' b 100 aa ',
        fuelType: 'Pertamax',
        tankCapacity: 42,
      );
      final vehicle = (await vehicles.getVehicleById(first))!;
      expect(
        (vehicle.name, vehicle.type, vehicle.plateNumber, vehicle.tankCapacity),
        ('Mobil baru', VehicleType.other, 'B 100 AA', 42),
      );
      expect((vehicle.initialOdometer, vehicle.currentOdometer), (100, 150));
      final log = await db.select(db.fuelLogs).getSingle();
      expect(
        (log.fuelType, log.volumeLiters, log.odometer),
        ('Pertalite', 4, 150),
      );
      await expectLater(vehicles.archiveVehicle(999), throwsArgumentError);
      await expectLater(
        vehicles.updateVehicle(
          id: first,
          name: ' ',
          type: VehicleType.car,
          fuelType: 'Pertamax',
        ),
        throwsArgumentError,
      );
      await expectLater(
        vehicles.createVehicle(
          name: 'Motor',
          type: VehicleType.motorcycle,
          tankCapacity: double.nan,
        ),
        throwsArgumentError,
      );
    },
  );

  test('stale preference reconciles and explicit selection survives a new container', () async {
    final c = await connect(999);
    await settled(c, first);
    final prefs = c.read(sharedPreferencesProvider)!;
    expect(prefs.getInt(PreferenceKeys.activeVehicleId), first);
    final notifier = c.read(activeVehicleIdProvider.notifier);
    await expectLater(notifier.setActiveVehicleId(999), throwsArgumentError);
    await notifier.setActiveVehicleId(second);
    await prefs.reload();
    final restarted = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
    );
    addTearDown(restarted.dispose);
    restarted.listen(vehiclesStreamProvider, (_, _) {});
    await restarted
        .read(vehiclesStreamProvider.future)
        .timeout(const Duration(seconds: 5));
    expect(restarted.read(activeVehicleProvider)?.id, second);
  });

  test(
    'archive inactive, archive selected, restore and archive last vehicle',
    () async {
      final c = await connect(first);
      await settled(c, first);
      await vehicles.archiveVehicle(second);
      c.listen(archivedVehiclesProvider, (_, _) {});
      expect((await c.read(archivedVehiclesProvider.future)).single.id, second);
      await settled(c, first);
      await expectLater(
        c.read(activeVehicleIdProvider.notifier).setActiveVehicleId(second),
        throwsArgumentError,
      );
      await vehicles.restoreVehicle(second);
      await vehicles.archiveVehicle(first);
      await settled(c, second);
      await vehicles.restoreVehicle(first);
      await settled(c, second);
      await vehicles.archiveVehicle(first);
      await vehicles.archiveVehicle(second);
      await settled(c, null);
      expect(
        c
            .read(sharedPreferencesProvider)!
            .getInt(PreferenceKeys.activeVehicleId),
        isNull,
      );
    },
  );

  test(
    'preference failure rejects explicit selection and fallback recovers',
    () async {
      final store = _FailingStore({
        'flutter.${PreferenceKeys.activeVehicleId}': first,
      });
      final c = await connect(first, store: store);
      final notifier = c.read(activeVehicleIdProvider.notifier);
      store.failWrites = true;
      await expectLater(notifier.setActiveVehicleId(second), throwsStateError);
      expect(c.read(activeVehicleProvider)?.id, first);
      await vehicles.archiveVehicle(first);
      await expectLater(notifier.reconcile(), throwsStateError);
      expect(c.read(activeVehicleIdProvider), second);
      await vehicles.restoreVehicle(first);
      store.failWrites = false;
      await settled(c, second);
      expect(
        c
            .read(sharedPreferencesProvider)!
            .getInt(PreferenceKeys.activeVehicleId),
        second,
      );
    },
  );

  test(
    'archive fallback updates Dashboard, Activity and Analytics scopes',
    () async {
      await addFuel(first, 150);
      await addService(second, 250);
      final c = await connect(first);
      c.listen(dashboardSummaryProvider, (_, _) {});
      c.listen(activeVehicleActivitiesProvider, (_, _) {});
      await settled(c, first);
      expect(
        (await c.read(dashboardSummaryProvider.future))?.monthlyTotalExpense,
        40000,
      );
      expect(
        (await c.read(activeVehicleActivitiesProvider.future)).single.vehicleId,
        first,
      );
      final ready = Completer<void>();
      final sub = c.listen(activeVehicleAnalyticsProvider, (_, value) {
        if (value.asData?.value?.summary.metrics.expenses.combinedExpense ==
                25000 &&
            !ready.isCompleted) {
          ready.complete();
        }
      }, fireImmediately: true);
      addTearDown(sub.close);
      await vehicles.archiveVehicle(first);
      await settled(c, second);
      await ready.future.timeout(const Duration(seconds: 5));
      expect(
        (await c.read(dashboardSummaryProvider.future))?.monthlyTotalExpense,
        25000,
      );
      expect(
        (await c.read(activeVehicleActivitiesProvider.future)).single.vehicleId,
        second,
      );
    },
  );
}
