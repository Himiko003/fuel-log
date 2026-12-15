import 'dart:async';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_log/app/app.dart';
import 'package:fuel_log/core/constants/app_strings.dart';
import 'package:fuel_log/core/database/app_database.dart';
import 'package:fuel_log/core/database/tables/service_logs_table.dart';
import 'package:fuel_log/core/database/tables/vehicles_table.dart';
import 'package:fuel_log/core/providers/database_provider.dart';
import 'package:fuel_log/core/providers/preferences_provider.dart';
import 'package:fuel_log/core/providers/theme_provider.dart';
import 'package:fuel_log/features/service_log/data/service_log_repository.dart';
import 'package:fuel_log/features/service_log/presentation/providers/service_log_providers.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _DelayedFailingServiceRepository extends ServiceLogRepository {
  _DelayedFailingServiceRepository(super.db, this.completer);

  final Completer<int> completer;
  int createCalls = 0;

  @override
  Future<int> createServiceLog({
    required int vehicleId,
    required DateTime loggedAt,
    required int odometer,
    required ServiceCategory category,
    required String title,
    required double totalCost,
    String? workshopName,
    String? notes,
  }) {
    createCalls++;
    return completer.future;
  }
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  Future<(SharedPreferences, AppDatabase, int, int)>
  setupDbAndVehicles() async {
    SharedPreferences.setMockInitialValues({
      PreferenceKeys.hasCompletedOnboarding: true,
    });
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase(NativeDatabase.memory());

    final carId = await db
        .into(db.vehicles)
        .insert(
          VehiclesCompanion.insert(
            name: 'Honda HR-V',
            type: VehicleType.car,
            brand: const Value('Honda'),
            model: const Value('HR-V SE'),
            initialOdometer: const Value(50000),
            currentOdometer: const Value(50000),
          ),
        );

    final bikeId = await db
        .into(db.vehicles)
        .insert(
          VehiclesCompanion.insert(
            name: 'Vario 160',
            type: VehicleType.motorcycle,
            initialOdometer: const Value(12000),
            currentOdometer: const Value(12000),
          ),
        );

    return (prefs, db, carId, bikeId);
  }

  Future<void> scrollTo(
    WidgetTester tester,
    Finder target, {
    double step = 200,
  }) async {
    await tester.scrollUntilVisible(
      target,
      step,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'opens from Home, validates categories/title/odometer, saves service, and updates Dashboard without altering fuel metrics',
    (WidgetTester tester) async {
      final (prefs, db, carId, _) = await setupDbAndVehicles();
      addTearDown(() async => db.close());

      // Seed 2 full-tank fuel logs in current month: 20,0 km/L, Rp450.000
      final now = DateTime.now();
      await db
          .into(db.fuelLogs)
          .insert(
            FuelLogsCompanion.insert(
              vehicleId: carId,
              loggedAt: DateTime(now.year, now.month, 1),
              odometer: 50000,
              totalCost: 200000,
              pricePerLiter: 12500,
              volumeLiters: 16,
              isFullTank: const Value(true),
            ),
          );
      await db
          .into(db.fuelLogs)
          .insert(
            FuelLogsCompanion.insert(
              vehicleId: carId,
              loggedAt: DateTime(now.year, now.month, 2),
              odometer: 50400,
              totalCost: 250000,
              pricePerLiter: 12500,
              volumeLiters: 20,
              isFullTank: const Value(true),
            ),
          );
      await (db.update(db.vehicles)..where((v) => v.id.equals(carId))).write(
        const VehiclesCompanion(currentOdometer: Value(50400)),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            appDatabaseProvider.overrideWithValue(db),
          ],
          child: const FuelLogApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();

      expect(find.text('20,0 km/L'), findsOneWidget);
      expect(find.text('Rp450.000'), findsWidgets);

      // Open AddServiceScreen from Home
      await scrollTo(tester, find.text('Catat Servis'));
      await tester.tap(find.text('Catat Servis'));
      await tester.pumpAndSettle();

      expect(find.text('Catat Servis'), findsOneWidget);
      expect(find.text('Honda HR-V'), findsOneWidget);
      // Car categories shown, motorcycle CVT not shown
      expect(find.text('Spooring & balancing'), findsOneWidget);
      expect(find.text('Servis CVT'), findsNothing);

      // Empty cost rejected cleanly
      await scrollTo(tester, find.text('Simpan Servis'));
      await tester.tap(find.text('Simpan Servis'));
      await tester.pumpAndSettle();
      await scrollTo(
        tester,
        find.byKey(const ValueKey('service_cost_field')),
        step: -200,
      );
      expect(
        find.text('Biaya servis wajib diisi (masukkan Rp0 jika gratis)'),
        findsOneWidget,
      );

      // Select Lainnya -> clears auto-populated title & requires custom title
      await scrollTo(tester, find.text('Lainnya'), step: -200);
      await tester.tap(find.text('Lainnya'));
      await tester.pumpAndSettle();

      await scrollTo(
        tester,
        find.byKey(const ValueKey('service_cost_field')),
        step: -200,
      );
      await tester.enterText(
        find.byKey(const ValueKey('service_cost_field')),
        '150000',
      );
      await tester.pumpAndSettle();
      expect(find.text('Rp150.000'), findsWidgets);

      await scrollTo(tester, find.text('Simpan Servis'));
      await tester.tap(find.text('Simpan Servis'));
      await tester.pumpAndSettle();
      await scrollTo(
        tester,
        find.byKey(const ValueKey('service_title_field')),
        step: -200,
      );
      expect(find.text('Nama perawatan wajib diisi'), findsOneWidget);

      // Enter custom title & check it is NOT overwritten when switching category
      await tester.enterText(
        find.byKey(const ValueKey('service_title_field')),
        '  Ganti Karet Wiper  ',
      );
      await tester.pumpAndSettle();

      await scrollTo(tester, find.text('Ban'), step: -200);
      await tester.tap(find.text('Ban'));
      await tester.pumpAndSettle();
      expect(find.text('  Ganti Karet Wiper  '), findsOneWidget);

      // Cross-table odometer validation: enter 50.100 (< 50.400 fuel log) -> error
      await scrollTo(
        tester,
        find.byKey(const ValueKey('service_odometer_field')),
      );
      await tester.enterText(
        find.byKey(const ValueKey('service_odometer_field')),
        '50100',
      );
      await tester.pumpAndSettle();
      expect(find.text('50.100'), findsOneWidget);

      await scrollTo(tester, find.text('Simpan Servis'));
      await tester.tap(find.text('Simpan Servis'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('lebih kecil dari catatan sebelumnya'),
        findsOneWidget,
      );

      // Fix odometer to 50.600 and submit
      await scrollTo(
        tester,
        find.byKey(const ValueKey('service_odometer_field')),
        step: -200,
      );
      await tester.enterText(
        find.byKey(const ValueKey('service_odometer_field')),
        '50600',
      );
      await tester.pumpAndSettle();

      await scrollTo(tester, find.text('Simpan Servis'));
      await tester.tap(find.text('Simpan Servis'));
      await tester.pumpAndSettle();

      // Dashboard updated reactively: combined Rp600.000, service Rp150.000, odometer 50.600 km
      expect(find.text('Rp600.000'), findsOneWidget);
      expect(find.text('Rp150.000'), findsOneWidget);
      expect(find.text('50.600 km'), findsOneWidget);
      // Fuel metrics remain unaffected!
      expect(find.text('Rp450.000'), findsOneWidget);
      expect(find.text('20,0 km/L'), findsOneWidget);

      final saved = await db.select(db.serviceLogs).get();
      expect(saved, hasLength(1));
      expect(saved.first.title, 'Ganti Karet Wiper');
      expect(saved.first.totalCost, 150000);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 10));
    },
  );

  testWidgets(
    'opens from QuickAdd on Activity tab, supports Rp0 warranty service, locked vehicle, and unsaved guard',
    (WidgetTester tester) async {
      final (prefs, db, carId, bikeId) = await setupDbAndVehicles();
      addTearDown(() async => db.close());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            appDatabaseProvider.overrideWithValue(db),
          ],
          child: const FuelLogApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();

      // Switch to Activity tab, then open QuickAdd -> Catat Servis & Perawatan
      await tester.tap(find.text(AppStrings.navActivity));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.activityPlaceholderTitle), findsOneWidget);

      await tester.tap(find.byIcon(LucideIcons.plus));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(AppStrings.quickAddServiceTitle));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.quickAddServiceTitle));
      await tester.pumpAndSettle();

      expect(find.text('Honda HR-V'), findsOneWidget);

      // Background active vehicle change must not change locked vehicle
      final container = ProviderScope.containerOf(
        tester.element(find.byType(FuelLogApp)),
      );
      await container
          .read(activeVehicleIdProvider.notifier)
          .setActiveVehicleId(bikeId);
      await tester.pumpAndSettle();
      expect(find.text('Honda HR-V'), findsOneWidget);

      // Enter Rp0 warranty service
      await tester.enterText(
        find.byKey(const ValueKey('service_cost_field')),
        '0',
      );
      await tester.pumpAndSettle();
      expect(find.text('Rp0'), findsWidgets);

      // Test unsaved changes confirmation dialog
      await tester.tap(find.byIcon(LucideIcons.arrowLeft));
      await tester.pumpAndSettle();
      expect(find.text('Batalkan pencatatan?'), findsOneWidget);
      await tester.tap(find.text('Lanjut Isi'));
      await tester.pumpAndSettle();

      await scrollTo(tester, find.text('Simpan Servis'));
      await tester.tap(find.text('Simpan Servis'));
      await tester.pumpAndSettle();

      // Returns to Activity tab!
      expect(find.text(AppStrings.activityPlaceholderTitle), findsOneWidget);

      final saved = await db.select(db.serviceLogs).get();
      expect(saved, hasLength(1));
      expect(saved.first.vehicleId, carId);
      expect(saved.first.totalCost, 0);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 10));
    },
  );

  testWidgets(
    'prevents duplicate submission, preserves input on DB error, and renders at 320dp dark mode',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final (prefs, db, _, bikeId) = await setupDbAndVehicles();
      addTearDown(() async => db.close());

      // Set Vario 160 (motorcycle) as active vehicle
      await prefs.setInt(PreferenceKeys.activeVehicleId, bikeId);

      final completer = Completer<int>();
      final fakeRepo = _DelayedFailingServiceRepository(db, completer);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            appDatabaseProvider.overrideWithValue(db),
            serviceLogRepositoryProvider.overrideWithValue(fakeRepo),
          ],
          child: const MediaQuery(
            data: MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(1.25),
            ),
            child: FuelLogApp(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(FuelLogApp)),
      );
      await container
          .read(themeModeProvider.notifier)
          .setThemeMode(ThemeMode.dark);
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(LucideIcons.plus));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(AppStrings.quickAddServiceTitle));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.quickAddServiceTitle));
      await tester.pumpAndSettle();

      // Motorcycle categories shown & expandable
      expect(find.text('Servis CVT'), findsOneWidget);
      await scrollTo(tester, find.textContaining('Lihat kategori lainnya'));
      await tester.tap(find.textContaining('Lihat kategori lainnya'));
      await tester.pumpAndSettle();
      expect(find.text('Rantai'), findsOneWidget);

      await scrollTo(
        tester,
        find.byKey(const ValueKey('service_cost_field')),
        step: -200,
      );
      await tester.enterText(
        find.byKey(const ValueKey('service_cost_field')),
        '75000',
      );
      await tester.pumpAndSettle();

      await scrollTo(tester, find.text('Simpan Servis'));
      await tester.tap(find.text('Simpan Servis'));
      await tester.pump();
      expect(find.text('Menyimpan...'), findsOneWidget);
      await tester.tap(find.text('Menyimpan...'));
      await tester.pump();
      expect(fakeRepo.createCalls, 1);

      completer.completeError(Exception('DB error'));
      await tester.pumpAndSettle();
      expect(
        find.text('Gagal menyimpan catatan servis. Silakan coba lagi.'),
        findsOneWidget,
      );

      await scrollTo(
        tester,
        find.byKey(const ValueKey('service_cost_field')),
        step: -200,
      );
      expect(find.text('Rp75.000'), findsWidgets);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 10));
    },
  );
}
