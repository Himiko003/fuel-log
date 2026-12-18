import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_log/app/app.dart';
import 'package:fuel_log/app/router/app_router.dart';
import 'package:fuel_log/app/router/app_routes.dart';
import 'package:fuel_log/core/database/app_database.dart';
import 'package:fuel_log/core/database/tables/reminders_table.dart';
import 'package:fuel_log/core/database/tables/service_logs_table.dart';
import 'package:fuel_log/core/database/tables/vehicles_table.dart';
import 'package:fuel_log/core/providers/database_provider.dart';
import 'package:fuel_log/core/providers/preferences_provider.dart';
import 'package:fuel_log/features/garage/data/vehicle_repository.dart';
import 'package:fuel_log/features/reminders/data/reminder_repository.dart';
import 'package:fuel_log/features/reminders/domain/reminder_schedule.dart';
import 'package:fuel_log/features/reminders/presentation/providers/reminder_providers.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;
  late GoRouter router;
  late VehicleRepository vehicles;
  late ReminderRepository reminders;
  late int van;
  late int bike;
  late DateTime now;

  setUpAll(() => initializeDateFormatting('id_ID'));
  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    vehicles = VehicleRepository(db);
    reminders = ReminderRepository(db);
    now = DateTime(2028, 4, 10);
    van = await vehicles.createVehicle(
      name: 'Mobil Harian',
      type: VehicleType.car,
      initialOdometer: 1000,
    );
    bike = await vehicles.createVehicle(
      name: 'Motor Kedua',
      type: VehicleType.motorcycle,
    );
    SharedPreferences.setMockInitialValues({
      PreferenceKeys.activeVehicleId: van,
      PreferenceKeys.hasCompletedOnboarding: true,
    });
    final prefs = await SharedPreferences.getInstance();
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        sharedPreferencesProvider.overrideWithValue(prefs),
        reminderClockProvider.overrideWithValue(() => now),
      ],
    );
    router = container.read(appRouterProvider);
  });

  tearDown(() async {
    router.dispose();
    container.dispose();
    await db.close();
  });

  Future<int> add(String title, ReminderSchedule schedule, {int? owner}) =>
      reminders.createReminder(
        vehicleId: owner ?? van,
        title: title,
        schedule: schedule,
      );

  Future<void> open(
    WidgetTester t,
    String path, {
    double width = 390,
    double scale = 1,
    bool dark = false,
  }) async {
    await t.binding.setSurfaceSize(Size(width, 850));
    addTearDown(() => t.binding.setSurfaceSize(null));
    t.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    if (dark) {
      t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
    }
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const FuelLogApp(),
      ),
    );
    await t.pump(const Duration(milliseconds: 700));
    await t.pumpAndSettle();
    router.go(path);
    await t.pumpAndSettle();
  }

  Future<void> press(WidgetTester t, String label) async {
    final finder = find.text(label).last;
    if (finder.evaluate().isEmpty) {
      await t.scrollUntilVisible(
        finder,
        220,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await t.ensureVisible(finder);
    await t.tap(finder);
    await t.pumpAndSettle();
  }

  Finder field(String label) => find.byWidgetPredicate(
    (w) => w is TextField && w.decoration?.labelText == label,
  );
  Future<void> enter(WidgetTester t, String label, String value) async {
    final finder = field(label);
    if (finder.evaluate().isEmpty) {
      await t.scrollUntilVisible(
        finder,
        220,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await t.ensureVisible(finder);
    await t.enterText(finder, value);
    await t.pumpAndSettle();
  }

  const odometer = ReminderSchedule(
    triggerType: ReminderTriggerType.odometer,
    targetOdometer: 1500,
  );

  for (final width in [320.0, 360.0, 390.0, 430.0, 1200.0]) {
    for (final dark in [false, true]) {
      for (final scale in [1.0, 1.25]) {
        testWidgets(
          'grouped reminder list width $width dark $dark scale $scale',
          (t) async {
            await add(
              'Perawatan yang tertunda pada kendaraan operasional',
              const ReminderSchedule(
                triggerType: ReminderTriggerType.odometer,
                targetOdometer: 999,
              ),
            );
            await add('Kondisi servis berikutnya', odometer);
            final inactive = await add('Servis nonaktif', odometer);
            await reminders.disableReminder(vehicleId: van, id: inactive);
            await open(
              t,
              AppRoutes.reminders(van),
              width: width,
              scale: scale,
              dark: dark,
            );
            expect(find.text('1 terlambat'), findsOneWidget);
            expect(find.text('1 mendatang'), findsOneWidget);
            expect(find.text('0 dekat atau jatuh tempo'), findsOneWidget);
            expect(find.text('Perlu perhatian'), findsOneWidget);
            expect(t.takeException(), isNull);
            await t.pumpWidget(const SizedBox.shrink());
          },
        );
      }
    }
  }

  testWidgets('add and no-op edit use explicit vehicle scope', (t) async {
    await open(t, AppRoutes.reminders(bike));
    expect(
      find.text('Belum ada pengingat untuk kendaraan ini.'),
      findsOneWidget,
    );
    await press(t, 'Tambah pengingat');
    await enter(t, 'Nama pengingat', 'Servis khusus');
    await enter(t, 'Target odometer (km)', '1500');
    await press(t, 'Simpan pengingat');
    final saved = (await db.select(db.reminders).get()).single;
    expect(saved.vehicleId, bike);
    expect(saved.targetOdometer, 1500);
    await press(t, 'Servis khusus');
    await press(t, 'Edit pengingat');
    expect(find.text('Servis khusus'), findsWidgets);
    expect(find.text('1.500'), findsOneWidget);
    await press(t, 'Simpan pengingat');
    expect((await db.select(db.reminders).get()).single, saved);
    expect(container.read(activeVehicleIdProvider), van);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'discard, foreign detail, archived read-only, toggle and delete',
    (t) async {
      final id = await add('Servis uji', odometer);
      await open(t, AppRoutes.reminderDetail(bike, id));
      expect(find.text('Pengingat tidak ditemukan.'), findsOneWidget);
      router.go(AppRoutes.reminderDetail(van, id));
      await t.pumpAndSettle();
      await press(t, 'Edit pengingat');
      await enter(t, 'Nama pengingat', 'Perubahan dibuang');
      await press(t, 'Batal');
      await press(t, 'Buang');
      expect(find.text('Servis uji'), findsOneWidget);
      await press(t, 'Nonaktifkan');
      expect(find.text('Nonaktif'), findsOneWidget);
      await press(t, 'Aktifkan');
      await press(t, 'Hapus pengingat');
      await press(t, 'Batal');
      expect(find.text('Servis uji'), findsOneWidget);
      await t.runAsync(() => vehicles.archiveVehicle(van));
      await t.pumpAndSettle();
      expect(find.text('Hapus pengingat'), findsNothing);
      expect(find.text('Ditangguhkan'), findsOneWidget);
      await t.runAsync(() => vehicles.restoreVehicle(van));
      await t.pumpAndSettle();
      await press(t, 'Hapus pengingat');
      await press(t, 'Hapus');
      expect(await db.select(db.reminders).get(), isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Beranda reacts to resumed date and links to active vehicle reminders',
    (t) async {
      await add(
        'Pajak kendaraan',
        ReminderSchedule(
          triggerType: ReminderTriggerType.date,
          targetDate: DateTime(2028, 4, 11),
        ),
      );
      await open(t, AppRoutes.home);
      final search = find.text('Pajak kendaraan');
      await t.scrollUntilVisible(
        search,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Mendekati jatuh tempo'), findsOneWidget);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      now = DateTime(2028, 4, 12);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(find.text('Terlambat'), findsOneWidget);
      await press(t, 'Lihat semua pengingat');
      expect(find.text('Pengingat Perawatan'), findsOneWidget);
      expect(find.text('Mobil Harian'), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  test(
    'atomic recurring completion rolls back a duplicate service and odometer',
    () async {
      final id = await add(
        'Servis campuran',
        ReminderSchedule(
          triggerType: ReminderTriggerType.both,
          targetDate: now,
          targetOdometer: 1050,
          intervalDays: 30,
          intervalKm: 400,
        ),
      );
      final snapshot = (await reminders.getReminderById(
        vehicleId: van,
        id: id,
      ))!;
      Future<void> complete(int km) => reminders.recordServiceAndComplete(
        expected: snapshot,
        loggedAt: now,
        odometer: km,
        category: ServiceCategory.oil,
        title: snapshot.title,
        totalCost: 0,
      );
      await complete(1100);
      await expectLater(complete(1150), throwsArgumentError);
      expect((await db.select(db.serviceLogs).get()).single.odometer, 1100);
      expect((await vehicles.getVehicleById(van))?.currentOdometer, 1100);
      final after = (await reminders.getReminderById(vehicleId: van, id: id))!;
      expect(after.targetOdometer, 1500);
      expect(after.targetDate, DateTime(2028, 5, 10));
    },
  );

  for (final mode in ['Tanggal', 'Tanggal dan kilometer']) {
    testWidgets('calendar form saves $mode with validated recurrence', (
      t,
    ) async {
      await open(
        t,
        AppRoutes.reminders(van),
        width: 320,
        scale: 1.25,
        dark: true,
      );
      await press(t, 'Tambah pengingat');
      await enter(t, 'Nama pengingat', 'Jadwal kalender');
      await press(t, 'Kilometer');
      await press(t, mode);
      await press(t, 'Pilih tanggal target');
      await press(t, 'OKE');
      if (mode == 'Tanggal dan kilometer') {
        await enter(t, 'Target odometer (km)', '1200');
      }
      await press(t, 'Sekali saja');
      await press(t, 'Berulang');
      await t.drag(find.byType(ListView).first, const Offset(0, -400));
      await t.pumpAndSettle();
      await press(t, 'Simpan pengingat');
      expect(find.text('Masukkan Interval (hari) yang valid.'), findsOneWidget);
      expect(await db.select(db.reminders).get(), isEmpty);
      // Navigate back up through the scrolling form to fill the intervals.
      await enter(t, 'Interval (hari)', '30');
      if (mode == 'Tanggal dan kilometer') {
        await enter(t, 'Interval (km)', '500');
      }
      await press(t, 'Simpan pengingat');
      final saved = (await db.select(db.reminders).get()).single;
      expect(saved.targetDate, now);
      expect(saved.intervalDays, 30);
      expect(saved.intervalKm, mode == 'Tanggal dan kilometer' ? 500 : null);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('failed insert preserves input and retry persists one reminder', (
    t,
  ) async {
    await db.customStatement(
      "CREATE TRIGGER fail_reminder BEFORE INSERT ON reminders BEGIN SELECT RAISE(ABORT, 'fixture'); END",
    );
    await open(t, AppRoutes.reminderAdd(van));
    await enter(t, 'Nama pengingat', 'Pengingat dipertahankan');
    await enter(t, 'Target odometer (km)', '1500');
    await press(t, 'Simpan pengingat');
    expect(find.text('Pengingat gagal disimpan. Coba lagi.'), findsOneWidget);
    expect(find.text('Pengingat dipertahankan'), findsOneWidget);
    await t.runAsync(() => db.customStatement('DROP TRIGGER fail_reminder'));
    final save = find.text('Simpan pengingat');
    await t.ensureVisible(save);
    await t.tap(save);
    await t.tap(save, warnIfMissed: false);
    await t.pumpAndSettle();
    expect(
      (await db.select(db.reminders).get()).single.title,
      'Pengingat dipertahankan',
    );
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('foreground midnight updates due date without a database write', (
    t,
  ) async {
    now = DateTime(2028, 4, 10, 23, 59, 45);
    await add(
      'Pajak tahunan',
      ReminderSchedule(
        triggerType: ReminderTriggerType.date,
        targetDate: DateTime(2028, 4, 10),
      ),
    );
    await open(t, AppRoutes.reminders(van));
    expect(find.text('Jatuh tempo'), findsOneWidget);
    now = DateTime(2028, 4, 11);
    await t.pump(const Duration(seconds: 16));
    await t.pumpAndSettle();
    expect(find.text('Terlambat'), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'completion reuses service form for nonactive vehicle and records Rp0',
    (t) async {
      final id = await add('Servis khusus', odometer, owner: bike);
      await open(t, AppRoutes.reminderDetail(bike, id));
      await press(t, 'Catat perawatan');
      expect(find.text('Selesaikan pengingat'), findsOneWidget);
      final cost = find.byKey(const ValueKey('service_cost_field'));
      await t.ensureVisible(cost);
      await t.enterText(cost, '0');
      await t.pumpAndSettle();
      await press(t, 'Simpan Servis');
      final log = (await db.select(db.serviceLogs).get()).single;
      expect(log.vehicleId, bike);
      expect(log.title, 'Servis khusus');
      expect(log.totalCost, 0);
      expect(
        (await reminders.getReminderById(vehicleId: bike, id: id))?.status,
        ReminderStatus.completed,
      );
      expect(container.read(activeVehicleIdProvider), van);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
}
