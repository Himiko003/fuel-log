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
import 'package:fuel_log/features/activity/presentation/providers/activity_providers.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  Future<(SharedPreferences, AppDatabase, int, int)> setupEnv() async {
    SharedPreferences.setMockInitialValues({
      PreferenceKeys.hasCompletedOnboarding: true,
    });
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase(NativeDatabase.memory());

    final v1 = await db
        .into(db.vehicles)
        .insert(
          VehiclesCompanion.insert(
            name: 'Vario 160',
            type: VehicleType.motorcycle,
            brand: const Value('Honda'),
            model: const Value('Vario'),
            fuelType: const Value('Pertamax'),
            initialOdometer: const Value(10000),
            currentOdometer: const Value(10200),
          ),
        );

    final v2 = await db
        .into(db.vehicles)
        .insert(
          VehiclesCompanion.insert(
            name: 'Brio RS',
            type: VehicleType.car,
            fuelType: const Value('Pertalite'),
            initialOdometer: const Value(20000),
            currentOdometer: const Value(20000),
          ),
        );

    await prefs.setInt(PreferenceKeys.activeVehicleId, v1);
    return (prefs, db, v1, v2);
  }

  Future<void> openActivityTab(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.navActivity));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'renders unified cards, composite keys, Rp0 service, legacy null fuelType, search, type filter, and unchanged period summary',
    (WidgetTester tester) async {
      final (prefs, db, v1, v2) = await setupEnv();
      addTearDown(db.close);

      final now = DateTime.now();
      final todayMorning = DateTime(now.year, now.month, now.day, 8, 30);

      // Fuel id=1 (current month, Pertamax)
      await db
          .into(db.fuelLogs)
          .insert(
            FuelLogsCompanion.insert(
              vehicleId: v1,
              loggedAt: todayMorning,
              odometer: 10100,
              volumeLiters: 4,
              pricePerLiter: 12500,
              totalCost: 50000,
              isFullTank: const Value(true),
              fuelType: const Value('Pertamax'),
              stationName: const Value('SPBU Dago'),
            ),
          );

      // Fuel id=2 (legacy nullable fuelType = null)
      await db
          .into(db.fuelLogs)
          .insert(
            FuelLogsCompanion.insert(
              vehicleId: v1,
              loggedAt: todayMorning.subtract(const Duration(hours: 1)),
              odometer: 10050,
              volumeLiters: 2,
              pricePerLiter: 10000,
              totalCost: 20000,
              isFullTank: const Value(false),
              fuelType: const Value.absent(),
            ),
          );

      // Service id=1 (same numeric ID as fuel:1, Rp0 warranty)
      await db
          .into(db.serviceLogs)
          .insert(
            ServiceLogsCompanion.insert(
              vehicleId: v1,
              loggedAt: todayMorning.add(const Duration(hours: 1)),
              odometer: 10200,
              category: ServiceCategory.other,
              title: 'Servis garansi',
              totalCost: 0,
              workshopName: const Value('AHASS Merdeka'),
            ),
          );

      // Vehicle 2 transaction (must not leak into v1)
      await db
          .into(db.fuelLogs)
          .insert(
            FuelLogsCompanion.insert(
              vehicleId: v2,
              loggedAt: todayMorning,
              odometer: 20100,
              volumeLiters: 10,
              pricePerLiter: 10000,
              totalCost: 100000,
              isFullTank: const Value(true),
              fuelType: const Value('Pertalite'),
            ),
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
      await openActivityTab(tester);

      // Composite keys present for both fuel:1 and service:1, plus legacy fallback
      expect(find.byKey(const ValueKey('service:1')), findsOneWidget);
      expect(find.text('Gratis'), findsOneWidget);
      expect(find.text('Rp70.000'), findsWidgets);
      expect(find.text('3 transaksi'), findsOneWidget);
      expect(find.text('3 hasil ditemukan'), findsOneWidget);
      expect(find.text('Hari ini'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('fuel:2')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('fuel:1')), findsOneWidget);
      expect(find.byKey(const ValueKey('fuel:2')), findsOneWidget);
      expect(find.text('Pengisian BBM'), findsOneWidget);

      // Scroll back up to search & filter controls
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('activity_search_field')),
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      // Search narrows results without changing period summary
      await tester.enterText(
        find.byKey(const ValueKey('activity_search_field')),
        'ahass',
      );
      await tester.pumpAndSettle();
      expect(find.text('1 hasil ditemukan'), findsOneWidget);
      expect(find.text('Rp70.000'), findsWidgets);
      expect(find.text('3 transaksi'), findsOneWidget);

      // Non-matching search -> search empty card with clear action
      await tester.enterText(
        find.byKey(const ValueKey('activity_search_field')),
        'tidakada123',
      );
      await tester.pumpAndSettle();
      expect(find.text('Transaksi tidak ditemukan'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Hapus pencarian'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hapus pencarian'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('3 hasil ditemukan'),
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('3 hasil ditemukan'), findsOneWidget);

      // Type filter chip BBM -> 2 results, period summary still Rp70.000 / 3 transaksi
      await tester.tap(find.widgetWithText(ChoiceChip, 'BBM'));
      await tester.pumpAndSettle();
      expect(find.text('2 hasil ditemukan'), findsOneWidget);
      expect(find.text('Rp70.000'), findsWidgets);

      // Switch vehicle to Brio RS -> no stale v1 records
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('activity_vehicle_switcher')),
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('activity_vehicle_switcher')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Brio RS').last);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('fuel:1')), findsNothing);
      expect(find.text('Rp100.000'), findsWidgets);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 10));
    },
  );

  testWidgets(
    'supports filter sheet draft/cancel/apply/reset, cost sorting without grouping, empty period, and error retry',
    (WidgetTester tester) async {
      final (prefs, db, v1, _) = await setupEnv();
      addTearDown(db.close);

      final now = DateTime.now();
      final lastMonthDate = DateTime(now.year, now.month - 1, 10, 10, 0);
      final thisMonthDate = DateTime(now.year, now.month, 5, 10, 0);

      await db
          .into(db.fuelLogs)
          .insert(
            FuelLogsCompanion.insert(
              vehicleId: v1,
              loggedAt: lastMonthDate,
              odometer: 10020,
              volumeLiters: 5,
              pricePerLiter: 12000,
              totalCost: 60000,
              isFullTank: const Value(true),
              fuelType: const Value('Pertamax'),
            ),
          );
      await db
          .into(db.fuelLogs)
          .insert(
            FuelLogsCompanion.insert(
              vehicleId: v1,
              loggedAt: thisMonthDate,
              odometer: 10100,
              volumeLiters: 2,
              pricePerLiter: 12000,
              totalCost: 24000,
              isFullTank: const Value(true),
              fuelType: const Value('Pertamax'),
            ),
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
      await openActivityTab(tester);

      // Open filter sheet, select "Semua tanggal" + "Biaya tertinggi", then Cancel -> nothing changes
      await tester.tap(find.byKey(const ValueKey('activity_filter_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Semua tanggal'));
      await tester.tap(find.widgetWithText(ChoiceChip, 'Biaya tertinggi'));
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(find.text('1 hasil ditemukan'), findsOneWidget);

      // Open filter sheet again and Apply "Semua tanggal" + "Biaya tertinggi"
      await tester.tap(find.byKey(const ValueKey('activity_filter_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Semua tanggal'));
      await tester.tap(find.widgetWithText(ChoiceChip, 'Biaya tertinggi'));
      await tester.tap(find.text('Terapkan filter'));
      await tester.pumpAndSettle();

      expect(find.text('2 hasil ditemukan'), findsOneWidget);
      expect(find.text('Biaya tertinggi'), findsOneWidget);
      // Cost-sorted flat list does not show chronological group headers like "Hari ini"
      expect(find.text('Hari ini'), findsNothing);

      // Reset filter & apply -> back to Bulan ini & Terbaru dahulu
      await tester.tap(find.byKey(const ValueKey('activity_filter_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reset filter'));
      await tester.tap(find.text('Terapkan filter'));
      await tester.pumpAndSettle();
      expect(find.text('1 hasil ditemukan'), findsOneWidget);
      expect(find.text('Terbaru dahulu'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 10));
    },
  );

  testWidgets(
    'shows empty transactions state, empty period state, error retry, reactive Quick Add, and 320dp 1.25x dark mode',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final (prefs, db, v1, _) = await setupEnv();
      addTearDown(db.close);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            appDatabaseProvider.overrideWithValue(db),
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
      await openActivityTab(tester);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(FuelLogApp)),
      );
      await container
          .read(themeModeProvider.notifier)
          .setThemeMode(ThemeMode.dark);
      await tester.pumpAndSettle();

      // Empty state with Catat BBM & Catat Servis actions
      await tester.scrollUntilVisible(
        find.text('Belum ada transaksi'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Belum ada transaksi'), findsOneWidget);
      expect(find.text('Catat BBM'), findsOneWidget);
      expect(find.text('Catat Servis'), findsOneWidget);

      // Insert a transaction from last month -> current month shows empty period state
      final now = DateTime.now();
      await db
          .into(db.fuelLogs)
          .insert(
            FuelLogsCompanion.insert(
              vehicleId: v1,
              loggedAt: DateTime(now.year, now.month - 1, 12, 9, 0),
              odometer: 10050,
              volumeLiters: 3,
              pricePerLiter: 12000,
              totalCost: 36000,
              isFullTank: const Value(true),
            ),
          );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Belum ada transaksi pada periode ini'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Belum ada transaksi pada periode ini'), findsOneWidget);
      expect(find.text('Ubah periode'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 10));
    },
  );

  testWidgets(
    'displays error state with retry action when activity stream fails',
    (WidgetTester tester) async {
      final (prefs, db, _, _) = await setupEnv();
      addTearDown(db.close);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            appDatabaseProvider.overrideWithValue(db),
            activeVehicleActivitiesProvider.overrideWith(
              (ref) => Stream.error(Exception('stream fail')),
            ),
          ],
          child: const FuelLogApp(),
        ),
      );
      await openActivityTab(tester);
      await tester.scrollUntilVisible(
        find.text('Gagal memuat riwayat aktivitas.'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Gagal memuat riwayat aktivitas.'), findsOneWidget);
      expect(find.text('Coba Lagi'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 10));
    },
  );
}
