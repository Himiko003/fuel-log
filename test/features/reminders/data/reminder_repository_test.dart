import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_log/core/database/app_database.dart';
import 'package:fuel_log/core/database/tables/reminders_table.dart';
import 'package:fuel_log/core/database/tables/service_logs_table.dart';
import 'package:fuel_log/core/database/tables/vehicles_table.dart';
import 'package:fuel_log/core/providers/database_provider.dart';
import 'package:fuel_log/core/providers/preferences_provider.dart';
import 'package:fuel_log/features/fuel_log/data/fuel_log_repository.dart';
import 'package:fuel_log/features/garage/data/vehicle_repository.dart';
import 'package:fuel_log/features/reminders/data/reminder_repository.dart';
import 'package:fuel_log/features/reminders/domain/reminder_schedule.dart';
import 'package:fuel_log/features/reminders/presentation/providers/reminder_providers.dart';
import 'package:fuel_log/features/service_log/data/service_log_repository.dart';

void main() {
  late AppDatabase db;
  late VehicleRepository vehicles;
  late ReminderRepository reminders;
  late ServiceLogRepository services;
  late int a;
  late int b;
  final today = DateTime(2028, 3, 1);
  const distance = ReminderSchedule(
    triggerType: ReminderTriggerType.odometer,
    targetOdometer: 500,
  );
  const recurringDistance = ReminderSchedule(
    triggerType: ReminderTriggerType.odometer,
    targetOdometer: 500,
    intervalKm: 350,
  );

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    vehicles = VehicleRepository(db);
    reminders = ReminderRepository(db);
    services = ServiceLogRepository(db);
    a = await vehicles.createVehicle(name: 'Mobil', type: VehicleType.car);
    b = await vehicles.createVehicle(
      name: 'Motor',
      type: VehicleType.motorcycle,
    );
  });
  tearDown(() => db.close());

  Future<int> create(ReminderSchedule schedule, {int? vehicleId}) =>
      reminders.createReminder(
        vehicleId: vehicleId ?? a,
        title: '  Ganti oli  ',
        schedule: schedule,
      );

  Future<Reminder> read(int id) async =>
      (await reminders.getReminderById(vehicleId: a, id: id))!;

  Future<int> addService(int vehicleId) => services.createServiceLog(
    vehicleId: vehicleId,
    loggedAt: today,
    odometer: 520,
    category: ServiceCategory.oil,
    title: 'Oli',
    totalCost: 0,
  );

  test('CRUD scopes each operation and detail stream to the owner', () async {
    final id = await create(distance);
    final streams = StreamIterator(
      reminders.watchReminderById(vehicleId: a, id: id),
    );
    addTearDown(streams.cancel);
    expect(await streams.moveNext(), isTrue);
    expect(streams.current?.reminder.title, 'Ganti oli');
    expect(await reminders.getReminderById(vehicleId: b, id: id), isNull);
    expect(
      await reminders.watchReminderById(vehicleId: b, id: id).first,
      isNull,
    );
    expect(await reminders.watchRemindersByVehicle(b).first, isEmpty);

    Future<bool> update(int vehicleId) => reminders.updateReminder(
      vehicleId: vehicleId,
      id: id,
      title: 'Servis berkala',
      schedule: recurringDistance,
      notificationsEnabled: false,
    );
    expect(await update(b), isFalse);
    expect(await reminders.disableReminder(vehicleId: b, id: id), isFalse);
    expect(await reminders.enableReminder(vehicleId: b, id: id), isFalse);
    expect(await reminders.deleteReminder(vehicleId: b, id: id), isFalse);
    expect(await update(a), isTrue);
    expect(await streams.moveNext(), isTrue);
    expect(streams.current?.reminder.title, 'Servis berkala');
    expect(streams.current?.reminder.notificationsEnabled, isFalse);
    expect(streams.current?.reminder.intervalKm, 350);
    final serviceId = await addService(a);
    expect(await reminders.deleteReminder(vehicleId: a, id: id), isTrue);
    expect(await reminders.getReminderById(vehicleId: a, id: id), isNull);
    expect(
      await services.getServiceLogById(id: serviceId, vehicleId: a),
      isNotNull,
    );
  });

  test(
    'validation rejects invalid IDs, names, targets and ambiguous recurrence',
    () async {
      for (final schedule in [
        const ReminderSchedule(triggerType: ReminderTriggerType.date),
        ReminderSchedule(
          triggerType: ReminderTriggerType.date,
          targetDate: DateTime(10000),
        ),
        const ReminderSchedule(
          triggerType: ReminderTriggerType.odometer,
          targetOdometer: -1,
        ),
        const ReminderSchedule(
          triggerType: ReminderTriggerType.odometer,
          targetOdometer: 500,
          intervalKm: 0,
        ),
        ReminderSchedule(
          triggerType: ReminderTriggerType.date,
          targetDate: today,
          targetOdometer: 10,
        ),
        ReminderSchedule(
          triggerType: ReminderTriggerType.date,
          targetDate: today,
          intervalKm: 10,
        ),
        ReminderSchedule(
          triggerType: ReminderTriggerType.both,
          targetDate: today,
          targetOdometer: 20,
          intervalDays: 1,
        ),
      ]) {
        await expectLater(create(schedule), throwsArgumentError);
      }
      for (final name in ['', '  ', 'a' * 121]) {
        await expectLater(
          reminders.createReminder(
            vehicleId: a,
            title: name,
            schedule: distance,
          ),
          throwsArgumentError,
        );
      }
      await expectLater(create(distance, vehicleId: 9999), throwsArgumentError);
      expect(await reminders.watchRemindersByVehicle(a).first, isEmpty);
    },
  );

  test(
    'one-time completion preserves original target and is terminal',
    () async {
      final id = await create(distance);
      final expected = await read(id);
      expect(
        await reminders.completeReminder(expected: expected, servicedAt: today),
        isTrue,
      );
      final saved = await read(id);
      expect(saved.status, ReminderStatus.completed);
      expect(saved.completedAt, today);
      expect(saved.targetOdometer, 500);
      expect(await reminders.enableReminder(vehicleId: a, id: id), isFalse);
      expect(
        await reminders.completeReminder(expected: expected, servicedAt: today),
        isFalse,
      );
    },
  );

  for (final (actual, next) in [
    (DateTime(2028, 2, 28), DateTime(2028, 2, 29)),
    (DateTime(2028, 2, 29), DateTime(2028, 3, 1)),
    (DateTime(2029, 2, 28), DateTime(2029, 3, 1)),
    (DateTime(2028, 12, 31), DateTime(2029, 1, 1)),
  ]) {
    test('recurring date advances one calendar day from $actual', () async {
      final id = await create(
        ReminderSchedule(
          triggerType: ReminderTriggerType.date,
          targetDate: DateTime(2027),
          intervalDays: 1,
        ),
      );
      expect(
        await reminders.completeReminder(
          expected: await read(id),
          servicedAt: actual,
        ),
        isTrue,
      );
      final saved = await read(id);
      expect(saved.status, ReminderStatus.active);
      expect(saved.targetDate, next);
      expect(saved.completedAt, actual);
    });
  }

  test(
    'owned service log supplies actual odometer and date without side effects',
    () async {
      final id = await create(recurringDistance);
      final original = await read(id);
      final foreign = await addService(b);
      final owned = await addService(a);
      expect(
        await reminders.completeReminder(
          expected: original.copyWith(vehicleId: b),
          serviceLogId: foreign,
        ),
        isFalse,
      );
      expect(
        await reminders.completeReminder(
          expected: original,
          serviceLogId: foreign,
        ),
        isFalse,
      );
      expect(await read(id), original);
      expect(
        await reminders.completeReminder(
          expected: original,
          serviceLogId: owned,
        ),
        isTrue,
      );
      final next = await read(id);
      expect(next.targetOdometer, 870);
      expect(next.completedAt, today);
      expect(
        await reminders.completeReminder(expected: next, serviceLogId: owned),
        isFalse,
      );
      expect(await read(id), next);
      expect(
        (await services.getServiceLogById(id: owned, vehicleId: a))?.odometer,
        520,
      );
    },
  );

  test('combined cycle advances both targets and rejects concurrent duplicate completion', () async {
    final id = await create(
      ReminderSchedule(
        triggerType: ReminderTriggerType.both,
        targetDate: DateTime(2027, 12),
        targetOdometer: 500,
        intervalDays: 30,
        intervalKm: 300,
      ),
    );
    final expected = await read(id);
    await expectLater(
      reminders.completeReminder(expected: expected, servicedAt: today),
      throwsArgumentError,
    );
    expect(await read(id), expected);
    final results = await Future.wait([
      reminders.completeReminder(
        expected: expected,
        servicedAt: today,
        serviceOdometer: 620,
      ),
      reminders.completeReminder(
        expected: expected,
        servicedAt: today,
        serviceOdometer: 620,
      ),
    ]);
    expect(results, unorderedEquals([true, false]));
    final saved = await read(id);
    expect(saved.targetDate, DateTime(2028, 3, 31));
    expect(saved.targetOdometer, 920);
    expect(saved.status, ReminderStatus.active);
    expect((await vehicles.getVehicleById(a))?.currentOdometer, 0);
  });

  test('archive suspends active reminders and preserves disabled and original targets', () async {
    final active = await create(distance);
    final disabled = await create(distance);
    expect(await reminders.disableReminder(vehicleId: a, id: disabled), isTrue);
    final originals = await reminders.watchRemindersByVehicle(a).first;
    await vehicles.archiveVehicle(a);
    final archived = await reminders.watchRemindersByVehicle(a).first;
    expect(
      archived.map((row) => row.reminder),
      originals.map((row) => row.reminder),
    );
    expect(
      archived.map(
        (row) => ReminderEvaluation.calculate(
          row.reminder,
          row.vehicle,
          today: today,
        ).status,
      ),
      [ReminderDueStatus.suspended, ReminderDueStatus.disabled],
    );
    await expectLater(create(distance), throwsArgumentError);
    await expectLater(
      reminders.completeReminder(
        expected: await read(active),
        servicedAt: today,
      ),
      throwsArgumentError,
    );
    await expectLater(
      reminders.enableReminder(vehicleId: a, id: disabled),
      throwsArgumentError,
    );
    await expectLater(
      reminders.deleteReminder(vehicleId: a, id: active),
      throwsArgumentError,
    );
    await vehicles.restoreVehicle(a);
    await addService(a);
    final restored = await reminders.watchRemindersByVehicle(a).first;
    expect(
      restored.map((row) => row.reminder),
      originals.map((row) => row.reminder),
    );
    expect(
      restored.map(
        (row) => ReminderEvaluation.calculate(
          row.reminder,
          row.vehicle,
          today: today,
        ).status,
      ),
      [ReminderDueStatus.overdue, ReminderDueStatus.disabled],
    );
    expect(await reminders.enableReminder(vehicleId: a, id: disabled), isTrue);
  });

  test('legacy row without a target stays readable and unscheduled', () async {
    final id = await db
        .into(db.reminders)
        .insert(
          RemindersCompanion.insert(
            vehicleId: a,
            title: 'Catatan lama',
            triggerType: ReminderTriggerType.odometer,
            targetOdometer: const Value(null),
          ),
        );
    final row = (await reminders
        .watchReminderById(vehicleId: a, id: id)
        .first)!;
    expect(
      ReminderEvaluation.calculate(
        row.reminder,
        row.vehicle,
        today: today,
      ).status,
      ReminderDueStatus.unscheduled,
    );
  });

  test('Riverpod follows fuel create/edit/delete, date refresh and vehicle selection', () async {
    final dateTarget = DateTime(2028, 3, 2);
    final id = await create(
      ReminderSchedule(
        triggerType: ReminderTriggerType.both,
        targetDate: dateTarget,
        targetOdometer: 500,
      ),
    );
    final second = await create(distance, vehicleId: b);
    var clock = today;
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        reminderClockProvider.overrideWithValue(() => clock),
      ],
    );
    addTearDown(container.dispose);
    final updates = StreamController<List<ReminderEvaluation>>();
    final subscription = container.listen(activeVehicleRemindersProvider, (
      _,
      state,
    ) {
      if (state is AsyncData<List<ReminderEvaluation>>) {
        updates.add(state.value);
      }
      if (state.hasError) {
        updates.addError(state.error!, state.stackTrace);
      }
    }, fireImmediately: true);
    final iterator = StreamIterator(updates.stream);
    addTearDown(() async {
      subscription.close();
      await iterator.cancel();
      await updates.close();
    });

    Future<void> expectNext(int expectedId, ReminderDueStatus status) async {
      while (await iterator.moveNext().timeout(const Duration(seconds: 5))) {
        final entries = iterator.current;
        if (entries.length == 1 &&
            entries.single.reminder.id == expectedId &&
            entries.single.status == status) {
          return;
        }
      }
      fail('No matching reminder evaluation');
    }

    final fuel = FuelLogRepository(db);
    await expectNext(id, ReminderDueStatus.dueSoon);
    expect(
      container.read(upcomingRemindersProvider).requireValue.single.reminder.id,
      id,
    );
    final log = await fuel.createFuelLog(
      vehicleId: a,
      loggedAt: today,
      odometer: 500,
      totalCost: 20000,
      pricePerLiter: 10000,
      volumeLiters: 2,
      isFullTank: true,
      fuelType: 'Pertalite',
    );
    await expectNext(id, ReminderDueStatus.due);
    expect(
      container
          .read(dueRemindersProvider)
          .requireValue
          .single
          .remainingKilometers,
      0,
    );
    expect(
      await fuel.updateFuelLog(
        id: log,
        vehicleId: a,
        loggedAt: today,
        odometer: 501,
        totalCost: 20000,
        pricePerLiter: 10000,
        volumeLiters: 2,
        isFullTank: true,
        fuelType: 'Pertalite',
      ),
      isTrue,
    );
    await expectNext(id, ReminderDueStatus.overdue);
    expect(await fuel.deleteFuelLog(id: log, vehicleId: a), 1);
    await expectNext(id, ReminderDueStatus.dueSoon);
    final service = await addService(a);
    await expectNext(id, ReminderDueStatus.overdue);
    expect(
      await services.updateServiceLog(
        id: service,
        vehicleId: a,
        loggedAt: today,
        odometer: 500,
        category: ServiceCategory.oil,
        title: 'Oli',
        totalCost: 0,
      ),
      isTrue,
    );
    await expectNext(id, ReminderDueStatus.due);
    expect(await services.deleteServiceLog(id: service, vehicleId: a), 1);
    await expectNext(id, ReminderDueStatus.dueSoon);
    clock = dateTarget;
    container.invalidate(remindersByVehicleProvider);
    await expectNext(id, ReminderDueStatus.due);
    await container
        .read(activeVehicleIdProvider.notifier)
        .setActiveVehicleId(b);
    await expectNext(second, ReminderDueStatus.upcoming);
    expect(container.read(dueRemindersProvider).requireValue, isEmpty);
    clock = DateTime(2028, 3, 3);
    await vehicles.archiveVehicle(a);
    await vehicles.restoreVehicle(a);
    await container
        .read(activeVehicleIdProvider.notifier)
        .setActiveVehicleId(a);
    await expectNext(id, ReminderDueStatus.overdue);
  });
}
