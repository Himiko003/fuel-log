import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_log/app/app.dart';
import 'package:fuel_log/app/router/app_router.dart';
import 'package:fuel_log/core/constants/app_strings.dart';
import 'package:fuel_log/core/database/app_database.dart';
import 'package:fuel_log/core/database/tables/service_logs_table.dart';
import 'package:fuel_log/core/database/tables/vehicles_table.dart';
import 'package:fuel_log/core/providers/database_provider.dart';
import 'package:fuel_log/core/providers/preferences_provider.dart';
import 'package:fuel_log/core/providers/theme_provider.dart';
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

  Future<void> scrollTo(
    WidgetTester tester,
    Finder target, {
    double step = 250,
  }) async {
    final pageScrollables = find.byWidgetPredicate(
      (w) =>
          w is SingleChildScrollView || w is CustomScrollView || w is ListView,
    );
    for (var i = 0; i < 10; i++) {
      final scrollableFinder = pageScrollables.last;
      final viewportHeight = tester
          .renderObject<RenderBox>(scrollableFinder)
          .size
          .height;
      const topBound = 60.0;
      final bottomBound = (viewportHeight - 96.0).clamp(160.0, viewportHeight);

      if (target.evaluate().isNotEmpty) {
        final box = tester.renderObject(target) as RenderBox;
        final dy = box.localToGlobal(Offset.zero).dy;
        if (dy >= topBound && dy <= bottomBound) break;
        await tester.drag(
          scrollableFinder,
          Offset(0, dy > bottomBound ? -step : step),
        );
      } else {
        await tester.drag(scrollableFinder, Offset(0, -step));
      }
      await tester.pumpAndSettle();
    }
  }

  testWidgets(
    'opens fuel & service details with ID collision safety, Home tile tap, edit preservation, and delete flow',
    (WidgetTester tester) async {
      final (prefs, db, v1, v2) = await setupEnv();
      addTearDown(db.close);

      final now = DateTime.now();
      final todayMorning = DateTime(now.year, now.month, now.day, 8, 30);

      // Fuel id=1 (legacy null fuelType, exact receipt values)
      await db
          .into(db.fuelLogs)
          .insert(
            FuelLogsCompanion.insert(
              vehicleId: v1,
              loggedAt: todayMorning,
              odometer: 10100,
              volumeLiters: 4.0,
              pricePerLiter: 12500,
              totalCost: 50005, // receipt differs slightly from 4*12500=50000
              isFullTank: const Value(true),
              fuelType: const Value.absent(),
              stationName: const Value('SPBU Dago'),
              notes: const Value('Catatan awal'),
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
              workshopName: const Value('AHASS'),
            ),
          );

      // Vehicle 2 transaction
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
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();

      // Open service:1 from Home Recent Activity tile
      await scrollTo(tester, find.text('Servis garansi'));
      await tester.tap(find.text('Servis garansi'));
      await tester.pumpAndSettle();

      expect(find.text('Detail Transaksi'), findsOneWidget);
      expect(find.text('Servis garansi'), findsWidgets);
      expect(find.text('Rp0'), findsWidgets);
      expect(find.text('Gratis'), findsOneWidget);

      // Edit service -> custom title & Rp0 prefilled -> update cost to Rp75.000
      await scrollTo(tester, find.text('Edit Transaksi'));
      await tester.tap(find.text('Edit Transaksi'));
      await tester.pumpAndSettle();

      expect(find.text('Edit Servis'), findsOneWidget);
      expect(find.text('Simpan Perubahan'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('service_cost_field')),
        '75000',
      );
      await scrollTo(tester, find.text('Simpan Perubahan'));
      await tester.tap(find.text('Simpan Perubahan'));
      await tester.pumpAndSettle();

      // Detail updates reactively to Rp75.000
      expect(find.text('Detail Transaksi'), findsOneWidget);
      expect(find.text('Rp75.000'), findsWidgets);

      // Back to Home -> switch to Activity tab -> search & open fuel:1
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.navActivity));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('activity_search_field')),
        'Dago',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('fuel:1')), findsOneWidget);

      await scrollTo(tester, find.byKey(const ValueKey('fuel:1')));
      await tester.tap(find.byKey(const ValueKey('fuel:1')));
      await tester.pumpAndSettle();

      expect(find.text('Detail Transaksi'), findsOneWidget);
      expect(find.text('Tidak tercatat'), findsOneWidget);
      expect(find.text('Rp50.005'), findsWidgets);

      // Edit fuel:1 -> edit notes only, verify exact receipt totalCost (50005) preserved!
      await scrollTo(tester, find.text('Edit Transaksi'));
      await tester.tap(find.text('Edit Transaksi'));
      await tester.pumpAndSettle();
      expect(find.text('Edit Pengisian'), findsOneWidget);

      // No-op submit pops cleanly without error
      await scrollTo(tester, find.text('Simpan Perubahan'));
      await tester.tap(find.text('Simpan Perubahan'));
      await tester.pumpAndSettle();
      expect(find.text('Detail Transaksi'), findsOneWidget);

      // Re-open edit and change notes only
      await scrollTo(tester, find.text('Edit Transaksi'));
      await tester.tap(find.text('Edit Transaksi'));
      await tester.pumpAndSettle();
      await scrollTo(tester, find.byKey(const ValueKey('fuel_notes_field')));
      await tester.enterText(
        find.byKey(const ValueKey('fuel_notes_field')),
        'Catatan baru',
      );
      await scrollTo(tester, find.text('Simpan Perubahan'));
      await tester.tap(find.text('Simpan Perubahan'));
      await tester.pumpAndSettle();

      final editedFuel = await (db.select(
        db.fuelLogs,
      )..where((f) => f.id.equals(1))).getSingle();
      expect(editedFuel.totalCost, 50005);
      expect(editedFuel.fuelType, isNull);
      expect(editedFuel.notes, 'Catatan baru');

      // Delete confirmation -> Cancel preserves DB
      await scrollTo(tester, find.text('Hapus Transaksi'));
      await tester.tap(find.text('Hapus Transaksi'));
      await tester.pumpAndSettle();
      expect(find.text('Hapus transaksi?'), findsOneWidget);
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect((await db.select(db.fuelLogs).get()).length, 2);

      // Confirm Delete -> removes fuel:1, pops back to Activity, preserves search 'Dago'
      await tester.tap(find.text('Hapus Transaksi'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Hapus'));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('fuel:1')), findsNothing);
      final searchField = tester.widget<TextField>(
        find.byKey(const ValueKey('activity_search_field')),
      );
      expect(searchField.controller?.text, 'Dago');

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 10));
    },
  );

  testWidgets(
    'rejects invalid route identity, cross-vehicle detail, missing transaction, and renders 320dp 1.25x dark mode',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final (prefs, db, v1, v2) = await setupEnv();
      addTearDown(db.close);

      await db
          .into(db.fuelLogs)
          .insert(
            FuelLogsCompanion.insert(
              vehicleId: v1,
              loggedAt: DateTime.now(),
              odometer: 10100,
              volumeLiters: 4,
              pricePerLiter: 12500,
              totalCost: 50000,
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

      final router = container.read(appRouterProvider);

      // Malformed identity
      router.push('/activity/$v1/bad:1');
      await tester.pumpAndSettle();
      expect(find.text('Tautan transaksi tidak valid'), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();

      // Cross-vehicle detail rejection (fuel:1 belongs to v1, requested under v2)
      router.push('/activity/$v2/fuel:1');
      await tester.pumpAndSettle();
      expect(find.text('Transaksi tidak ditemukan'), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();

      // Valid detail at 320dp 1.25x dark mode
      router.push('/activity/$v1/fuel:1');
      await tester.pumpAndSettle();
      expect(find.text('Detail Transaksi'), findsOneWidget);
      expect(find.text('Pertamax'), findsWidgets);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 10));
    },
  );
}
