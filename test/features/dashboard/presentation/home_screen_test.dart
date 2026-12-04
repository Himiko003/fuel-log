import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_log/app/app.dart';
import 'package:fuel_log/core/constants/app_strings.dart';
import 'package:fuel_log/core/database/app_database.dart';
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

  testWidgets(
    'displays vehicle isolation, switcher, reactive updates, and dark mode cleanly',
    (WidgetTester tester) async {
      // Narrow 360dp mobile viewport check
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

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
              initialOdometer: const Value(50000),
            ),
          );

      final bikeId = await db
          .into(db.vehicles)
          .insert(
            VehiclesCompanion.insert(
              name: 'Vario 160',
              type: VehicleType.motorcycle,
              initialOdometer: const Value(12000),
            ),
          );

      final now = DateTime.now();
      final monthLog1 = DateTime(now.year, now.month, 1);
      final monthLog2 = DateTime(now.year, now.month, 2);

      // Insert 2 full-tank logs for carId
      await db
          .into(db.fuelLogs)
          .insert(
            FuelLogsCompanion.insert(
              vehicleId: carId,
              loggedAt: monthLog1,
              odometer: 50000,
              totalCost: 200000,
              pricePerLiter: 12500,
              volumeLiters: 16,
            ),
          );
      await db
          .into(db.fuelLogs)
          .insert(
            FuelLogsCompanion.insert(
              vehicleId: carId,
              loggedAt: monthLog2,
              odometer: 50400,
              totalCost: 250000,
              pricePerLiter: 12500,
              volumeLiters: 20,
            ),
          );

      // Insert 1 isolated log for bikeId
      await db
          .into(db.fuelLogs)
          .insert(
            FuelLogsCompanion.insert(
              vehicleId: bikeId,
              loggedAt: monthLog1,
              odometer: 12000,
              totalCost: 85000,
              pricePerLiter: 10000,
              volumeLiters: 8.5,
            ),
          );

      addTearDown(() async {
        await db.close();
      });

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

      // Active vehicle is Honda HR-V (first inserted)
      expect(find.text('Honda HR-V'), findsOneWidget);
      expect(find.text('50.400 km'), findsOneWidget);
      expect(find.text('Rp450.000'), findsWidgets);
      expect(find.text('20,0 km/L'), findsOneWidget);

      // Reactive update: insert another fuel log for Honda HR-V
      await db
          .into(db.fuelLogs)
          .insert(
            FuelLogsCompanion.insert(
              vehicleId: carId,
              loggedAt: DateTime(now.year, now.month, 3),
              odometer: 50600,
              totalCost: 150000,
              pricePerLiter: 12500,
              volumeLiters: 12,
            ),
          );
      await tester.pumpAndSettle();
      expect(find.text('Rp600.000'), findsWidgets);
      expect(find.text('50.600 km'), findsOneWidget);

      // Switch vehicle via Vehicle Switcher modal sheet
      await tester.tap(find.text('Honda HR-V'));
      await tester.pumpAndSettle();
      expect(find.text('Pilih Kendaraan'), findsOneWidget);

      await tester.tap(find.text('Vario 160'));
      await tester.pumpAndSettle();

      // Dashboard now reflects Vario 160's isolated data (insufficient efficiency data)
      expect(find.text('Vario 160'), findsOneWidget);
      expect(find.text('Rp85.000'), findsWidgets);
      expect(find.text('Butuh 2 isi penuh'), findsOneWidget);
      expect(prefs.getInt(PreferenceKeys.activeVehicleId), bikeId);

      // Verify Dark Theme renders cleanly
      final container = ProviderScope.containerOf(
        tester.element(find.byType(FuelLogApp)),
      );
      await container
          .read(themeModeProvider.notifier)
          .setThemeMode(ThemeMode.dark);
      await tester.pumpAndSettle();
      expect(find.text('Vario 160'), findsOneWidget);

      // Scroll down and navigate via "Lihat semua" to Activity
      await tester.scrollUntilVisible(
        find.text('Lihat semua'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lihat semua'));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.activityPlaceholderTitle), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 10));
    },
  );

  testWidgets(
    'renders bottom nav and 50dp quick action buttons cleanly at 320dp width',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({
        PreferenceKeys.hasCompletedOnboarding: true,
      });
      final prefs = await SharedPreferences.getInstance();
      final db = AppDatabase(NativeDatabase.memory());

      await db
          .into(db.vehicles)
          .insert(
            VehiclesCompanion.insert(
              name: 'NMAX 155',
              type: VehicleType.motorcycle,
              initialOdometer: const Value(8000),
            ),
          );

      addTearDown(() async {
        await db.close();
      });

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

      expect(find.text(AppStrings.navHome), findsOneWidget);
      expect(find.text(AppStrings.navActivity), findsOneWidget);
      expect(find.text(AppStrings.navInsights), findsOneWidget);
      expect(find.text(AppStrings.navGarage), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Catat BBM'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      final bbmButtonSize = tester.getSize(
        find.ancestor(
          of: find.text('Catat BBM'),
          matching: find.byType(FilledButton),
        ),
      );
      expect(bbmButtonSize.height, inInclusiveRange(48, 52));

      final servisButtonSize = tester.getSize(
        find.ancestor(
          of: find.text('Catat Servis'),
          matching: find.byType(OutlinedButton),
        ),
      );
      expect(servisButtonSize.height, inInclusiveRange(48, 52));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 10));
    },
  );
}
