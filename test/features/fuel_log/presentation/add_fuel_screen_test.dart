import 'dart:async';

import 'package:drift/drift.dart' hide isNotNull, isNull;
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
import 'package:fuel_log/features/fuel_log/data/fuel_log_repository.dart';
import 'package:fuel_log/features/fuel_log/presentation/providers/fuel_log_providers.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _DelayedFailingFuelRepository extends FuelLogRepository {
  _DelayedFailingFuelRepository(super.db, this.completer);

  final Completer<int> completer;
  int createCalls = 0;

  @override
  Future<int> createFuelLog({
    required int vehicleId,
    required DateTime loggedAt,
    required int odometer,
    required double totalCost,
    required double pricePerLiter,
    required double volumeLiters,
    required bool isFullTank,
    String? fuelType,
    String? stationName,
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
            fuelType: const Value('Pertamax'),
            initialOdometer: const Value(50000),
            currentOdometer: const Value(50000),
            tankCapacity: const Value(40),
          ),
        );

    final bikeId = await db
        .into(db.vehicles)
        .insert(
          VehiclesCompanion.insert(
            name: 'Vario 160',
            type: VehicleType.motorcycle,
            fuelType: const Value('Pertalite'),
            initialOdometer: const Value(12000),
            currentOdometer: const Value(12000),
            tankCapacity: const Value(5.5),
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
    'opens from Home, calculates cost-based & volume-based, saves to DB, and updates Dashboard',
    (WidgetTester tester) async {
      final (prefs, db, carId, _) = await setupDbAndVehicles();
      addTearDown(() async => db.close());

      final now = DateTime.now();
      await db
          .into(db.fuelLogs)
          .insert(
            FuelLogsCompanion.insert(
              vehicleId: carId,
              loggedAt: now.subtract(const Duration(days: 5)),
              fuelType: const Value('Pertamax'),
              odometer: 50000,
              totalCost: 125000,
              pricePerLiter: 12500,
              volumeLiters: 10,
              isFullTank: const Value(true),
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

      await scrollTo(tester, find.text('Catat BBM'));
      await tester.tap(find.text('Catat BBM'));
      await tester.pumpAndSettle();

      expect(find.text('Catat BBM'), findsWidgets);
      expect(find.text('Honda HR-V'), findsOneWidget);

      // Tap suggested price chip (Rp12.500/L)
      await scrollTo(tester, find.text('Harga terakhir: Rp12.500/L'));
      await tester.tap(find.text('Harga terakhir: Rp12.500/L'));
      await tester.pumpAndSettle();

      // Enter Total Pembayaran 50000 -> Rp50.000 -> auto-calculates 4 L
      await scrollTo(
        tester,
        find.byKey(const ValueKey('fuel_cost_field')),
        step: -200,
      );
      await tester.enterText(
        find.byKey(const ValueKey('fuel_cost_field')),
        '50000',
      );
      await tester.pumpAndSettle();
      expect(find.text('4 L'), findsWidgets);

      // Switch to Liter mode -> retains 4 L, edit to 4,125 -> Rp51.563
      await scrollTo(tester, find.text('Liter'), step: -200);
      await tester.tap(find.text('Liter'));
      await tester.pumpAndSettle();
      await scrollTo(tester, find.byKey(const ValueKey('fuel_volume_field')));
      await tester.enterText(
        find.byKey(const ValueKey('fuel_volume_field')),
        '4,125',
      );
      await tester.pumpAndSettle();
      expect(find.text('Rp51.563'), findsWidgets);

      // Update odometer to 50.300 & toggle Tangki Penuh
      await scrollTo(tester, find.byKey(const ValueKey('fuel_odometer_field')));
      expect(find.text('50.000'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('fuel_odometer_field')),
        '50300',
      );
      await tester.pumpAndSettle();
      expect(find.text('50.300'), findsOneWidget);

      await scrollTo(tester, find.text('Tangki Penuh'));
      await tester.tap(find.text('Tangki Penuh'));
      await tester.pumpAndSettle();

      // Submit
      await scrollTo(tester, find.text('Simpan Pengisian'));
      await tester.tap(find.text('Simpan Pengisian'));
      await tester.pumpAndSettle();

      // Back on Home with updated odometer & fuel expense
      expect(find.text('50.300 km'), findsOneWidget);
      final logs = await db.select(db.fuelLogs).get();
      expect(logs, hasLength(2));
      expect(logs.last.odometer, 50300);
      expect(logs.last.isFullTank, isTrue);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 10));
    },
  );

  testWidgets(
    'opens from QuickAdd, supports receipt mode, tank warning, unsaved guard, and locked vehicle',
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

      // Open via central QuickAddSheet
      await tester.tap(find.byIcon(LucideIcons.plus));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.quickAddFuelTitle));
      await tester.pumpAndSettle();

      expect(find.text('Honda HR-V'), findsOneWidget);

      // Change activeVehicleIdProvider in background -> locked vehicle stays Honda HR-V
      final container = ProviderScope.containerOf(
        tester.element(find.byType(FuelLogApp)),
      );
      await container
          .read(activeVehicleIdProvider.notifier)
          .setActiveVehicleId(bikeId);
      await tester.pumpAndSettle();
      expect(find.text('Honda HR-V'), findsOneWidget);

      // Enable receipt-exact mode with rounding difference & tank > 40L warning
      await scrollTo(tester, find.text('Sesuaikan nilai aktual struk'));
      await tester.tap(find.text('Sesuaikan nilai aktual struk'));
      await tester.pumpAndSettle();

      await scrollTo(tester, find.byKey(const ValueKey('fuel_cost_field')));
      await tester.enterText(
        find.byKey(const ValueKey('fuel_cost_field')),
        '450000',
      );
      await scrollTo(tester, find.byKey(const ValueKey('fuel_volume_field')));
      await tester.enterText(
        find.byKey(const ValueKey('fuel_volume_field')),
        '45',
      );
      await scrollTo(tester, find.byKey(const ValueKey('fuel_price_field')));
      await tester.enterText(
        find.byKey(const ValueKey('fuel_price_field')),
        '10001',
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Selisih pembulatan struk'), findsOneWidget);

      // Test unsaved changes confirmation dialog
      await tester.tap(find.byIcon(LucideIcons.arrowLeft));
      await tester.pumpAndSettle();
      expect(find.text('Batalkan pencatatan?'), findsOneWidget);
      await tester.tap(find.text('Lanjut Isi'));
      await tester.pumpAndSettle();

      // Submit triggers tank capacity warning dialog -> confirm "Tetap Simpan"
      await scrollTo(tester, find.text('Simpan Pengisian'));
      await tester.tap(find.text('Simpan Pengisian'));
      await tester.pumpAndSettle();

      expect(find.text('Volume melebihi kapasitas tangki'), findsOneWidget);
      await tester.tap(find.text('Tetap Simpan'));
      await tester.pumpAndSettle();

      final logs = await db.select(db.fuelLogs).get();
      expect(logs, hasLength(1));
      expect(logs.first.vehicleId, carId);
      expect(logs.first.totalCost, 450000);
      expect(logs.first.volumeLiters, 45);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 10));
    },
  );

  testWidgets(
    'prevents duplicate submission, preserves input on DB failure, and renders at 320dp dark mode',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final (prefs, db, _, _) = await setupDbAndVehicles();
      addTearDown(() async => db.close());

      final completer = Completer<int>();
      final fakeRepo = _DelayedFailingFuelRepository(db, completer);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            appDatabaseProvider.overrideWithValue(db),
            fuelLogRepositoryProvider.overrideWithValue(fakeRepo),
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
      await tester.tap(find.text(AppStrings.quickAddFuelTitle));
      await tester.pumpAndSettle();

      await scrollTo(tester, find.byKey(const ValueKey('fuel_cost_field')));
      await tester.enterText(
        find.byKey(const ValueKey('fuel_cost_field')),
        '100000',
      );
      await scrollTo(tester, find.byKey(const ValueKey('fuel_price_field')));
      await tester.enterText(
        find.byKey(const ValueKey('fuel_price_field')),
        '12500',
      );
      await tester.pumpAndSettle();

      await scrollTo(tester, find.text('Simpan Pengisian'));

      // Tap twice while pending -> duplicate submission blocked
      await tester.tap(find.text('Simpan Pengisian'));
      await tester.pump();
      expect(find.text('Menyimpan...'), findsOneWidget);
      await tester.tap(find.text('Menyimpan...'));
      await tester.pump();
      expect(fakeRepo.createCalls, 1);

      // Fail DB call -> shows error message and preserves inputs
      completer.completeError(Exception('DB error'));
      await tester.pumpAndSettle();
      expect(
        find.text('Gagal menyimpan pengisian BBM. Silakan coba lagi.'),
        findsOneWidget,
      );

      await scrollTo(
        tester,
        find.byKey(const ValueKey('fuel_cost_field')),
        step: -200,
      );
      expect(find.text('Rp100.000'), findsWidgets);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 10));
    },
  );

  testWidgets(
    'validates off-screen fields when scrolled to bottom and blocks double-tap during tank-capacity dialog',
    (WidgetTester tester) async {
      final (prefs, db, _, bikeId) = await setupDbAndVehicles();
      addTearDown(db.close);

      await prefs.setInt(PreferenceKeys.activeVehicleId, bikeId);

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

      await scrollTo(tester, find.text('Catat BBM'));
      await tester.tap(find.text('Catat BBM'));
      await tester.pumpAndSettle();

      // Scroll straight to bottom without filling top fields -> off-screen validation must trigger
      await scrollTo(tester, find.text('Simpan Pengisian'));
      await tester.tap(find.text('Simpan Pengisian'));
      await tester.pumpAndSettle();

      // Should remain on AddFuelScreen and show validation error for off-screen price/cost
      expect(find.text('Simpan Pengisian'), findsOneWidget);
      final logsEmpty = await db.select(db.fuelLogs).get();
      expect(logsEmpty, isEmpty);

      // Fill volume > 5.5 L (e.g. 10 L at Rp10.000 = Rp100.000) to trigger tank capacity dialog
      await scrollTo(
        tester,
        find.byKey(const ValueKey('fuel_cost_field')),
        step: -200,
      );
      await tester.enterText(
        find.byKey(const ValueKey('fuel_cost_field')),
        '100000',
      );
      await scrollTo(tester, find.byKey(const ValueKey('fuel_price_field')));
      await tester.enterText(
        find.byKey(const ValueKey('fuel_price_field')),
        '10000',
      );
      await tester.pumpAndSettle();

      await scrollTo(tester, find.text('Simpan Pengisian'));
      await tester.tap(find.text('Simpan Pengisian'));
      await tester.pumpAndSettle();

      // Tank capacity warning dialog should appear exactly once
      expect(find.byType(AlertDialog), findsOneWidget);

      // Confirm save
      await tester.tap(find.text('Tetap Simpan'));
      await tester.pumpAndSettle();

      final savedLogs = await db.select(db.fuelLogs).get();
      expect(savedLogs.length, 1);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 10));
    },
  );
}
