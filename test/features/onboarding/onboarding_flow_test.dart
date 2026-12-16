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
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FailingSelectionNotifier extends ActiveVehicleIdNotifier {
  @override
  Future<void> setActiveVehicleId(int? id) async {
    throw StateError('Preference write failed');
  }
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });
  testWidgets(
    'first launch flows from Splash to Onboarding to Vehicle Setup to Home',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final db = AppDatabase(NativeDatabase.memory());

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

      // Wait for Splash minimumDuration (650ms) and route transition
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();

      // Should be on Onboarding Slide 1
      expect(find.text(AppStrings.onboardingTitle1), findsOneWidget);

      // Advance to Slide 2 and Slide 3
      await tester.tap(find.text(AppStrings.onboardingNext));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.onboardingTitle2), findsOneWidget);

      await tester.tap(find.text(AppStrings.onboardingNext));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.onboardingTitle3), findsOneWidget);

      // Tap CTA to go to Vehicle Setup
      await tester.tap(find.text(AppStrings.onboardingStart));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.vehicleSetupTitle), findsOneWidget);
      expect(prefs.getBool(PreferenceKeys.hasCompletedOnboarding), isTrue);

      // Submit empty form -> shows validation error
      await tester.ensureVisible(find.text(AppStrings.vehicleSaveButton));
      await tester.tap(find.text(AppStrings.vehicleSaveButton));
      await tester.pumpAndSettle();
      expect(find.text('Nama Kendaraan wajib diisi'), findsOneWidget);

      // Fill vehicle details including formatted odometer (52000 -> 52.000) and decimal tank (7,1)
      await tester.enterText(find.byType(TextFormField).first, 'Honda HR-V');
      await tester.enterText(find.byType(TextFormField).at(4), '52000');
      await tester.pump();
      expect(find.text('52.000'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).at(5), '7,1');
      await tester.pump();
      expect(find.text('7,1'), findsOneWidget);

      await tester.ensureVisible(find.text(AppStrings.vehicleSaveButton));
      await tester.tap(find.text(AppStrings.vehicleSaveButton));
      await tester.pumpAndSettle();

      // Should land on Home with the new active vehicle badge and numeric DB values
      expect(find.text(AppStrings.navHome), findsWidgets);
      expect(find.text('Honda HR-V'), findsOneWidget);
      final savedVehicles = await db.select(db.vehicles).get();
      expect(savedVehicles, hasLength(1));
      expect(savedVehicles.first.initialOdometer, 52000);
      expect(savedVehicles.first.tankCapacity, closeTo(7.1, 0.0001));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 10));
    },
  );

  testWidgets('returning user with vehicle goes directly from Splash to Home', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      PreferenceKeys.hasCompletedOnboarding: true,
    });
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase(NativeDatabase.memory());

    await db
        .into(db.vehicles)
        .insert(
          VehiclesCompanion.insert(
            name: 'Vario 160',
            type: VehicleType.motorcycle,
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

    expect(find.text(AppStrings.navHome), findsWidgets);
    expect(find.text('Vario 160'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  });

  testWidgets(
    'user who completed onboarding without vehicle goes from Splash to Vehicle Setup',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        PreferenceKeys.hasCompletedOnboarding: true,
      });
      final prefs = await SharedPreferences.getInstance();
      final db = AppDatabase(NativeDatabase.memory());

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

      expect(find.text(AppStrings.vehicleSetupTitle), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 10));
    },
  );

  testWidgets('vehicle creation still completes if selecting it fails', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      PreferenceKeys.hasCompletedOnboarding: true,
    });
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          appDatabaseProvider.overrideWithValue(db),
          activeVehicleIdProvider.overrideWith(_FailingSelectionNotifier.new),
        ],
        child: const FuelLogApp(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).first, 'Mobil Uji');
    final save = find.text(AppStrings.vehicleSaveButton);
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(find.text(AppStrings.navHome), findsWidgets);
    expect(find.text('Mobil Uji'), findsOneWidget);
    expect((await db.select(db.vehicles).get()).single.name, 'Mobil Uji');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  });
}
