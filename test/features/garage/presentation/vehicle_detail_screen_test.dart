import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_log/app/app.dart';
import 'package:fuel_log/app/router/app_router.dart';
import 'package:fuel_log/app/router/app_routes.dart';
import 'package:fuel_log/app/theme/app_theme.dart';
import 'package:fuel_log/core/constants/app_strings.dart';
import 'package:fuel_log/core/database/app_database.dart';
import 'package:fuel_log/core/database/tables/reminders_table.dart';
import 'package:fuel_log/core/database/tables/service_logs_table.dart';
import 'package:fuel_log/core/database/tables/vehicles_table.dart';
import 'package:fuel_log/core/providers/database_provider.dart';
import 'package:fuel_log/core/providers/preferences_provider.dart';
import 'package:fuel_log/features/activity/presentation/widgets/activity_transaction_card.dart';
import 'package:fuel_log/features/fuel_log/data/fuel_log_repository.dart';
import 'package:fuel_log/features/garage/data/vehicle_repository.dart';
import 'package:fuel_log/features/garage/presentation/vehicle_detail_screen.dart';
import 'package:fuel_log/features/service_log/data/service_log_repository.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late AppDatabase db;
  late VehicleRepository vehicles;
  late SharedPreferences prefs;
  late ProviderContainer container;
  late GoRouter router;
  late bool closed;
  late int selected;
  late int other;
  late int fuel;
  final date = DateTime(2024, 4, 3);

  setUpAll(() => initializeDateFormatting('id_ID'));
  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    vehicles = VehicleRepository(db);
    selected = await vehicles.createVehicle(
      name: 'Mobil aktif',
      type: VehicleType.car,
    );
    other = await vehicles.createVehicle(
      name: 'Motor Riwayat',
      type: VehicleType.motorcycle,
      brand: 'Honda',
      initialOdometer: 100,
      tankCapacity: 5.12345,
    );
    await ServiceLogRepository(db).createServiceLog(
      vehicleId: selected,
      loggedAt: date,
      odometer: 0,
      category: ServiceCategory.oil,
      title: 'Servis kendaraan lain',
      totalCost: 15000,
    );
    fuel = await FuelLogRepository(db).createFuelLog(
      vehicleId: other,
      loggedAt: date,
      odometer: 120,
      totalCost: 40000,
      pricePerLiter: 10000,
      volumeLiters: 4,
      isFullTank: true,
      fuelType: 'Pertalite',
    );
    await db
        .into(db.reminders)
        .insert(
          RemindersCompanion.insert(
            vehicleId: other,
            title: 'Pengingat Uji',
            triggerType: ReminderTriggerType.odometer,
          ),
        );
    SharedPreferences.setMockInitialValues({
      PreferenceKeys.activeVehicleId: selected,
      PreferenceKeys.hasCompletedOnboarding: true,
    });
    prefs = await SharedPreferences.getInstance();
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
    );
    router = container.read(appRouterProvider);
    closed = false;
  });
  tearDown(() async {
    if (!closed) {
      router.dispose();
      container.dispose();
    }
    await db.close();
  });

  Future<void> open(WidgetTester t, String path) async {
    await t.binding.setSurfaceSize(const Size(390, 850));
    addTearDown(() => t.binding.setSurfaceSize(null));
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

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox.shrink());
    router.dispose();
    container.dispose();
    closed = true;
    await t.pump(const Duration(milliseconds: 20));
  }

  Future<void> press(WidgetTester t, String text) async {
    final button = find.text(text);
    if (button.evaluate().isEmpty) {
      await t.scrollUntilVisible(button, 240);
    } else {
      await t.ensureVisible(button);
    }
    await t.tap(button);
    await t.pumpAndSettle();
  }

  testWidgets(
    'explicit non-active vehicle detail scopes stats and transaction history',
    (t) async {
      await open(t, AppRoutes.garage);
      await press(t, 'Motor Riwayat');
      expect(find.text('Tersedia'), findsOneWidget);
      expect(find.text('Sepanjang riwayat'), findsOneWidget);
      expect(find.text('Rp 40.000'), findsOneWidget);
      expect(find.text('120 km'), findsOneWidget);
      expect(prefs.getInt(PreferenceKeys.activeVehicleId), selected);
      await press(t, 'Riwayat transaksi');
      expect(find.byType(ActivityTransactionCard), findsOneWidget);
      expect(find.text('Pertalite'), findsOneWidget);
      expect(find.text('Servis kendaraan lain'), findsNothing);
      await close(t);
    },
  );

  testWidgets('invalid and missing IDs never resolve to active vehicle', (
    t,
  ) async {
    await open(t, '/garage/bukan-id');
    expect(find.text('ID kendaraan tidak valid'), findsOneWidget);
    router.go('/garage/9999');
    await t.pumpAndSettle();
    expect(find.text('Kendaraan tidak ditemukan'), findsOneWidget);
    expect(find.text('Sepanjang riwayat'), findsNothing);
    await close(t);
  });

  testWidgets(
    'edit validates input and keeps original odometers and fuel snapshot',
    (t) async {
      await open(t, AppRoutes.vehicleEdit(other));
      final fields = find.byType(TextFormField);
      final odometer = t.widget<TextFormField>(fields.at(4));
      expect(odometer.controller?.text, '100');
      expect(
        t
            .widget<EditableText>(
              find.descendant(
                of: fields.at(4),
                matching: find.byType(EditableText),
              ),
            )
            .readOnly,
        isTrue,
      );
      await t.enterText(fields.first, '');
      await press(t, 'Simpan perubahan');
      expect(find.text('Nama Kendaraan wajib diisi'), findsOneWidget);
      await t.enterText(fields.first, 'Motor Baru');
      await press(t, 'Solar');
      await press(t, 'Simpan perubahan');
      expect(find.text('Motor Baru'), findsOneWidget);
      final row = (await vehicles.getVehicleById(other))!;
      expect(
        (
          row.id,
          row.initialOdometer,
          row.currentOdometer,
          row.tankCapacity,
          row.fuelType,
        ),
        (other, 100, 120, 5.12345, 'Solar'),
      );
      final log = await db.select(db.fuelLogs).getSingle();
      expect((log.fuelType, log.volumeLiters), ('Pertalite', 4));
      await close(t);
    },
  );

  testWidgets('no-op edit does not write and dirty edit asks before leaving', (
    t,
  ) async {
    await open(t, AppRoutes.vehicleEdit(other));
    final before = await vehicles.getVehicleById(other);
    await press(t, 'Simpan perubahan');
    expect(await vehicles.getVehicleById(other), before);
    await press(t, 'Edit kendaraan');
    await t.enterText(find.byType(TextFormField).first, 'Draf');
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('Buang perubahan?'), findsOneWidget);
    await press(t, 'Lanjut isi');
    expect(find.text('Draf'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await press(t, 'Buang');
    await t.scrollUntilVisible(find.text('Motor Riwayat'), -240);
    expect(find.text('Motor Riwayat'), findsOneWidget);
    expect(await vehicles.getVehicleById(other), before);
    await close(t);
  });

  testWidgets(
    'archive cancel and restore preserve selection and archived history is read-only',
    (t) async {
      await open(t, AppRoutes.vehicleDetail(other));
      await press(t, 'Arsipkan kendaraan');
      await press(t, 'Batal');
      expect((await vehicles.getVehicleById(other))?.isArchived, isFalse);
      await press(t, 'Arsipkan kendaraan');
      await press(t, 'Arsipkan');
      expect((await vehicles.getVehicleById(other))?.isArchived, isTrue);
      await t.scrollUntilVisible(find.text('Diarsipkan'), -240);
      expect(find.text('Diarsipkan'), findsOneWidget);
      expect(find.text('Edit kendaraan'), findsNothing);
      await press(t, 'Riwayat transaksi');
      final card = t.widget<ActivityTransactionCard>(
        find.byType(ActivityTransactionCard),
      );
      expect(card.onTap, isNull);
      router.go(AppRoutes.activityEdit(other, 'fuel:$fuel'));
      await t.pumpAndSettle();
      expect(find.text('Kendaraan tidak ditemukan'), findsOneWidget);
      expect(find.byType(TextFormField), findsNothing);
      router.go(AppRoutes.vehicleDetail(other));
      await t.pumpAndSettle();
      await press(t, 'Pulihkan kendaraan');
      await press(t, 'Pulihkan');
      await t.scrollUntilVisible(find.text('Tersedia'), -240);
      expect(find.text('Tersedia'), findsOneWidget);
      expect(prefs.getInt(PreferenceKeys.activeVehicleId), selected);
      expect((await db.select(db.fuelLogs).getSingle()).id, fuel);
      expect((await db.select(db.reminders).getSingle()).vehicleId, other);
      await close(t);
    },
  );

  testWidgets(
    'active archive falls back, last archive opens Garage on splash',
    (t) async {
      await open(t, AppRoutes.vehicleDetail(selected));
      await press(t, 'Arsipkan kendaraan');
      await press(t, 'Arsipkan');
      expect(prefs.getInt(PreferenceKeys.activeVehicleId), other);
      router.go(AppRoutes.vehicleDetail(other));
      await t.pumpAndSettle();
      await press(t, 'Arsipkan kendaraan');
      await press(t, 'Arsipkan');
      expect(prefs.getInt(PreferenceKeys.activeVehicleId), isNull);
      router.go(AppRoutes.splash);
      await t.pump();
      await t.pump(const Duration(milliseconds: 700));
      await t.pumpAndSettle();
      expect(find.text('Tidak ada kendaraan aktif'), findsOneWidget);
      expect(find.text(AppStrings.vehicleSetupTitle), findsOneWidget);
      await close(t);
    },
  );

  testWidgets('lifecycle change while editing blocks metadata saves', (
    t,
  ) async {
    await open(t, AppRoutes.vehicleEdit(other));
    await t.enterText(find.byType(TextFormField).first, 'Draf');
    await t.runAsync(() => vehicles.archiveVehicle(other));
    await t.pumpAndSettle();
    expect(
      find.text('Pulihkan kendaraan sebelum mengeditnya.'),
      findsOneWidget,
    );
    expect(find.text('Simpan perubahan'), findsNothing);
    await expectLater(
      vehicles.updateVehicle(
        id: other,
        name: 'Draf',
        type: VehicleType.car,
        fuelType: 'Solar',
      ),
      throwsArgumentError,
    );
    expect((await vehicles.getVehicleById(other))?.name, 'Motor Riwayat');
    await close(t);
  });

  testWidgets(
    'edit save is reachable with a narrow viewport and keyboard inset',
    (t) async {
      await open(t, AppRoutes.vehicleEdit(other));
      await t.binding.setSurfaceSize(const Size(320, 640));
      t.view.viewInsets = FakeViewPadding(
        bottom: 290 * t.view.devicePixelRatio,
      );
      addTearDown(t.view.resetViewInsets);
      await t.pumpAndSettle();
      await t.enterText(
        find.byType(TextFormField).first,
        'Motor dengan keyboard',
      );
      await t.pumpAndSettle();
      final save = find.text('Simpan perubahan');
      await t.scrollUntilVisible(
        save.hitTestable(),
        160,
        scrollable: find
            .ancestor(of: save, matching: find.byType(Scrollable))
            .first,
      );
      await t.pumpAndSettle();
      expect(save.hitTestable(), findsOneWidget);
      expect(t.takeException(), isNull);
      t.view.resetViewInsets();
      await close(t);
    },
  );

  for (final width in [320.0, 360.0, 390.0, 430.0, 1200.0]) {
    for (final scale in [1.0, 1.25]) {
      for (final dark in [false, true]) {
        testWidgets('detail and edit $width at $scale dark=$dark', (t) async {
          await t.binding.setSurfaceSize(Size(width, 780));
          addTearDown(() => t.binding.setSurfaceSize(null));
          Future<void> mount(Widget screen) async {
            await t.pumpWidget(
              UncontrolledProviderScope(
                container: container,
                child: MaterialApp(
                  theme: dark ? AppTheme.dark : AppTheme.light,
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(context)
                        .copyWith(textScaler: TextScaler.linear(scale)),
                    child: child!,
                  ),
                  home: screen,
                ),
              ),
            );
            await t.pumpAndSettle();
          }

          await mount(VehicleDetailScreen(vehicleId: other));
          expect(find.text('Motor Riwayat'), findsOneWidget);
          await t.scrollUntilVisible(find.text('Arsipkan kendaraan'), 240);
          expect(t.takeException(), isNull);
          await mount(VehicleEditScreen(vehicleId: other));
          await t.ensureVisible(find.text('Simpan perubahan'));
          expect(find.text('Simpan perubahan').hitTestable(), findsOneWidget);
          expect(t.takeException(), isNull);
          await close(t);
        });
      }
    }
  }
}
