import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_log/app/app.dart';
import 'package:fuel_log/app/theme/app_theme.dart';
import 'package:fuel_log/core/constants/app_strings.dart';
import 'package:fuel_log/core/database/app_database.dart';
import 'package:fuel_log/core/database/tables/vehicles_table.dart';
import 'package:fuel_log/core/providers/database_provider.dart';
import 'package:fuel_log/core/providers/preferences_provider.dart';
import 'package:fuel_log/features/garage/data/vehicle_repository.dart';
import 'package:fuel_log/features/garage/presentation/garage_screen.dart';
import 'package:fuel_log/features/garage/presentation/providers/vehicle_providers.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _DelayedSelection extends ActiveVehicleIdNotifier {
  final firstWrite = Completer<void>();
  final requests = <int?>[];

  @override
  Future<void> setActiveVehicleId(int? id) async {
    requests.add(id);
    if (requests.length == 1) await firstWrite.future;
    await super.setActiveVehicleId(id);
  }
}

void main() {
  late AppDatabase db;
  late VehicleRepository repo;
  late SharedPreferences prefs;
  late int first;
  late int second;
  late int archived;

  setUpAll(() => initializeDateFormatting('id_ID'));
  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    repo = VehicleRepository(db);
    first = await repo.createVehicle(
      name: 'Mobil Utama',
      type: VehicleType.car,
      brand: 'Honda',
      model: 'Jazz',
      initialOdometer: 52000,
      tankCapacity: 42,
    );
    second = await repo.createVehicle(
      name: 'Motor Harian',
      type: VehicleType.motorcycle,
      initialOdometer: 312,
    );
    archived = await repo.createVehicle(
      name: 'Mobil Lama',
      type: VehicleType.other,
    );
    await repo.archiveVehicle(archived);
    SharedPreferences.setMockInitialValues({
      PreferenceKeys.activeVehicleId: first,
      PreferenceKeys.hasCompletedOnboarding: true,
    });
    prefs = await SharedPreferences.getInstance();
  });
  tearDown(() => db.close());

  Future<void> open(
    WidgetTester t, {
    double width = 390,
    double scale = 1,
    bool dark = false,
    bool shell = false,
    ActiveVehicleIdNotifier? notifier,
  }) async {
    await t.binding.setSurfaceSize(Size(width, 900));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          sharedPreferencesProvider.overrideWithValue(prefs),
          if (notifier != null)
            activeVehicleIdProvider.overrideWith(() => notifier),
        ],
        child: shell
            ? const FuelLogApp()
            : MaterialApp(
                theme: dark ? AppTheme.dark : AppTheme.light,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(scale)),
                  child: child!,
                ),
                home: const GarageScreen(),
              ),
      ),
    );
    if (shell) {
      await t.pump(const Duration(milliseconds: 700));
      await t.pumpAndSettle();
      await t.tap(find.text(AppStrings.navGarage));
    }
    await t.pumpAndSettle();
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(milliseconds: 10));
  }

  Finder select(int id) => find.byKey(ValueKey('garage-select-$id'));
  Finder hero(int id) => find.byKey(ValueKey('garage-active-$id'));

  Future<void> revealArchive(WidgetTester t) async {
    await t.scrollUntilVisible(find.text('Kendaraan diarsipkan'), 220);
    await t.tap(find.text('Kendaraan diarsipkan'));
    await t.pumpAndSettle();
  }

  testWidgets(
    'switching updates Garage, the three tabs, Quick Add and preference',
    (t) async {
      await open(t, shell: true);
      expect(hero(first), findsOneWidget);
      expect(find.text('Mobil Utama'), findsOneWidget);
      expect(find.text('2 kendaraan tersedia'), findsOneWidget);
      expect(find.text('Honda Jazz'), findsOneWidget);
      expect(find.text('52.000 km'), findsOneWidget);
      expect(find.text('Tangki 42 L'), findsOneWidget);
      expect(find.text('Mobil Lama'), findsNothing);

      await t.ensureVisible(select(second));
      await t.tap(select(second));
      await t.pumpAndSettle();
      expect(hero(second), findsOneWidget);
      expect(select(first), findsOneWidget);
      expect(select(second), findsNothing);
      expect(prefs.getInt(PreferenceKeys.activeVehicleId), second);

      for (final tab in [
        AppStrings.navHome,
        AppStrings.navActivity,
        AppStrings.navInsights,
      ]) {
        await t.tap(find.text(tab));
        await t.pumpAndSettle();
        expect(find.text('Motor Harian'), findsOneWidget);
      }
      await t.tap(find.byIcon(LucideIcons.plus));
      await t.pumpAndSettle();
      await t.tap(find.text(AppStrings.quickAddFuelTitle));
      await t.pumpAndSettle();
      expect(find.text('Motor Harian'), findsOneWidget);
      expect((await repo.getVehicleById(first))?.currentOdometer, 52000);
      expect((await repo.getVehicleById(archived))?.isArchived, isTrue);
      await close(t);
    },
  );

  testWidgets('archive entry shows its count and a reactive read-only list', (
    t,
  ) async {
    await open(t);
    await t.scrollUntilVisible(find.text('Kendaraan diarsipkan'), 220);
    expect(find.text('1'), findsOneWidget);
    await revealArchive(t);
    expect(find.text('Mobil Lama'), findsOneWidget);
    expect(find.text('Diarsipkan'), findsOneWidget);
    expect(select(archived), findsNothing);
    await t.runAsync(() => repo.restoreVehicle(archived));
    await t.pumpAndSettle();
    expect(find.text('Belum ada kendaraan diarsipkan'), findsOneWidget);
    await close(t);
  });

  testWidgets('all archived resolves no active vehicle', (t) async {
    await repo.archiveVehicle(first);
    await repo.archiveVehicle(second);
    await open(t);
    expect(find.text('0 kendaraan tersedia'), findsOneWidget);
    expect(find.text('Tidak ada kendaraan aktif'), findsOneWidget);
    expect(find.text('Kendaraan lainnya'), findsNothing);
    expect(find.text('Jadikan aktif'), findsNothing);
    await revealArchive(t);
    expect(find.text('Diarsipkan'), findsNWidgets(3));
    await close(t);
  });

  testWidgets('theme control preserves the theme preference', (t) async {
    await open(t);
    await t.tap(find.byTooltip('Mode tema'));
    await t.pumpAndSettle();
    await t.tap(find.text('Gelap'));
    await t.pumpAndSettle();
    expect(prefs.getString(PreferenceKeys.themeMode), 'dark');
    await close(t);
  });

  testWidgets(
    'registration from Garage adds a second vehicle via existing setup',
    (t) async {
      await open(t, shell: true);
      await t.tap(find.text(AppStrings.vehicleSetupTitle));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextFormField).first, 'Kendaraan Baru');
      final save = find.text(AppStrings.vehicleSaveButton);
      await t.ensureVisible(save);
      await t.tap(save);
      await t.pumpAndSettle();
      expect(find.text('Kendaraan Baru'), findsOneWidget);
      expect(prefs.getBool(PreferenceKeys.hasCompletedOnboarding), isTrue);
      expect((await repo.getActiveVehicles()).map((v) => v.name), [
        'Mobil Utama',
        'Motor Harian',
        'Kendaraan Baru',
      ]);
      await close(t);
    },
  );

  testWidgets('rapid taps submit once, then failed selection can be retried', (
    t,
  ) async {
    final notifier = _DelayedSelection();
    await open(t, notifier: notifier);
    await t.ensureVisible(select(second));
    await t.tap(select(second));
    await t.tap(select(second));
    await t.pump();
    expect(notifier.requests, [second]);
    expect(find.text('Menjadikan aktif…'), findsOneWidget);
    expect(t.widget<OutlinedButton>(select(second)).onPressed, isNull);
    notifier.firstWrite.completeError(StateError('Write failed'));
    await t.pumpAndSettle();
    expect(
      find.text('Gagal memilih kendaraan. Silakan coba lagi.'),
      findsOneWidget,
    );
    expect(hero(first), findsOneWidget);
    await t.ensureVisible(select(second));
    await t.tap(select(second));
    await t.pumpAndSettle();
    expect(notifier.requests, [second, second]);
    expect(hero(second), findsOneWidget);
    await close(t);
  });

  testWidgets('initial loading and repository error offer a working retry', (
    t,
  ) async {
    final firstAttempt = StreamController<List<Vehicle>>();
    addTearDown(firstAttempt.close);
    var attempts = 0;
    await t.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          sharedPreferencesProvider.overrideWithValue(prefs),
          vehiclesStreamProvider.overrideWith((_) {
            attempts++;
            return attempts == 1
                ? firstAttempt.stream
                : repo.watchActiveVehicles();
          }),
        ],
        child: const MaterialApp(home: GarageScreen()),
      ),
    );
    await t.pump();
    expect(
      t
          .widget<CircularProgressIndicator>(
            find.byType(CircularProgressIndicator),
          )
          .semanticsLabel,
      'Memuat kendaraan',
    );
    firstAttempt.addError(StateError('DB unavailable'));
    await t.pumpAndSettle();
    expect(find.text('Gagal memuat kendaraan'), findsOneWidget);
    await t.tap(find.text('Coba lagi'));
    await t.pumpAndSettle();
    expect(attempts, 2);
    expect(hero(first), findsOneWidget);
    await close(t);
  });

  testWidgets('shows a registration entry with no vehicles', (t) async {
    await db.delete(db.vehicles).go();
    await open(t);
    expect(find.text('Belum ada kendaraan'), findsOneWidget);
    expect(find.text('0 kendaraan tersedia'), findsOneWidget);
    expect(find.text(AppStrings.vehicleSetupTitle), findsOneWidget);
    expect(find.text('Jadikan aktif'), findsNothing);
    await close(t);
  });

  testWidgets('scroll reaches the end of a long vehicle list', (t) async {
    for (var i = 1; i <= 25; i++) {
      await repo.createVehicle(
        name: 'Kendaraan armada $i',
        type: VehicleType.car,
      );
    }
    await open(t, width: 320, scale: 1.25);
    expect(find.text('27 kendaraan tersedia'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Kendaraan armada 25'), 500);
    expect(find.text('Kendaraan armada 25'), findsOneWidget);
    expect(t.takeException(), isNull);
    await close(t);
  });

  for (final width in [320.0, 360.0, 390.0, 430.0, 1200.0]) {
    for (final scale in [1.0, 1.25]) {
      for (final dark in [false, true]) {
        testWidgets('layout $width at $scale with dark mode $dark', (t) async {
          const name =
              'Mobil dengan nama panjang untuk memeriksa keterbacaan pada layar sempit';
          final longId = await repo.createVehicle(
            name: name,
            type: VehicleType.car,
            initialOdometer: 9876543210,
          );
          await prefs.setInt(PreferenceKeys.activeVehicleId, longId);
          await open(t, width: width, scale: scale, dark: dark);
          expect(find.text(name), findsOneWidget);
          expect(find.text('9.876.543.210 km'), findsOneWidget);
          await t.scrollUntilVisible(select(second), 200);
          final actionSize = t.getSize(select(second));
          expect(actionSize.height, greaterThanOrEqualTo(48));
          expect(actionSize.width, greaterThanOrEqualTo(48));
          await revealArchive(t);
          expect(find.text('Mobil Lama'), findsOneWidget);
          expect(t.takeException(), isNull);
          await close(t);
        });
      }
    }
  }
}
