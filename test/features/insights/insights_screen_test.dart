import 'package:drift/native.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_log/app/app.dart';
import 'package:fuel_log/core/widgets/app_card.dart';
import 'package:fuel_log/app/theme/app_theme.dart';
import 'package:fuel_log/core/database/app_database.dart';
import 'package:fuel_log/core/database/tables/service_logs_table.dart';
import 'package:fuel_log/core/database/tables/vehicles_table.dart';
import 'package:fuel_log/core/providers/database_provider.dart';
import 'package:fuel_log/core/providers/preferences_provider.dart';
import 'package:fuel_log/features/activity/domain/activity_filter.dart';
import 'package:fuel_log/features/activity/domain/vehicle_history.dart';
import 'package:fuel_log/features/activity/presentation/providers/activity_providers.dart';
import 'package:fuel_log/features/fuel_log/data/fuel_log_repository.dart';
import 'package:fuel_log/features/garage/data/vehicle_repository.dart';
import 'package:fuel_log/features/insights/domain/analytics_period.dart';
import 'package:fuel_log/features/insights/presentation/insights_screen.dart';
import 'package:fuel_log/features/insights/presentation/providers/analytics_providers.dart';
import 'package:fuel_log/features/service_log/data/service_log_repository.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final reference = DateTime(2024, 5, 16);
  late AppDatabase db;
  late ProviderContainer container;
  late FuelLogRepository fuel;
  late ServiceLogRepository service;
  late int vehicle;
  late SharedPreferences prefs;

  setUpAll(() => initializeDateFormatting('id_ID'));
  setUp(() async {
    SharedPreferences.setMockInitialValues({
      PreferenceKeys.hasCompletedOnboarding: true,
    });
    prefs = await SharedPreferences.getInstance();
    db = AppDatabase(NativeDatabase.memory());
    fuel = FuelLogRepository(db);
    service = ServiceLogRepository(db);
    vehicle = await VehicleRepository(db).createVehicle(
      name: 'Vario QA',
      type: VehicleType.motorcycle,
      initialOdometer: 52000,
    );
    await prefs.setInt(PreferenceKeys.activeVehicleId, vehicle);
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        sharedPreferencesProvider.overrideWithValue(prefs),
        analyticsReferenceDateProvider.overrideWithValue(reference),
      ],
    );
  });
  tearDown(() async {
    container.dispose();
    await db.close();
  });
  Future<int> fill(
    int day,
    int km,
    double liters, {
    bool full = true,
    int? id,
  }) => fuel.createFuelLog(
    vehicleId: id ?? vehicle,
    loggedAt: DateTime(2024, 5, day),
    odometer: km,
    volumeLiters: liters,
    pricePerLiter: 12500,
    totalCost: liters * 12500,
    isFullTank: full,
  );
  Future<int> maintain(int day, int km, double cost) =>
      service.createServiceLog(
        vehicleId: vehicle,
        loggedAt: DateTime(2024, 5, day),
        odometer: km,
        category: ServiceCategory.oil,
        title: 'Oli',
        totalCost: cost,
      );
  Future<void> seed() async {
    await fill(1, 52000, 5);
    await fill(5, 52100, 2, full: false);
    await fill(10, 52250, 4);
    await maintain(12, 52300, 150000);
    await maintain(13, 52300, 0);
  }

  Future<void> open(
    WidgetTester t, {
    double width = 390,
    bool dark = false,
    double scale = 1,
    bool shell = false,
  }) async {
    await t.binding.setSurfaceSize(Size(width, 900));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: shell
            ? const FuelLogApp()
            : MaterialApp(
                theme: dark ? AppTheme.dark : AppTheme.light,
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                supportedLocales: const [Locale('en'), Locale('id', 'ID')],
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(scale)),
                  child: child!,
                ),
                home: const InsightsScreen(),
              ),
      ),
    );
    if (shell) {
      await t.pump(const Duration(milliseconds: 700));
      await t.pumpAndSettle();
      await t.tap(find.text('Analitik'));
    }
    await t.pumpAndSettle();
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump();
  }

  String total(WidgetTester t) =>
      t.widget<Text>(find.byKey(const ValueKey('analytics_total'))).data!;
  Future<void> choose(WidgetTester t, String label, {bool apply = true}) async {
    await t.tap(find.byKey(const ValueKey('analytics_period_button')));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(ChoiceChip, label));
    await t.pumpAndSettle();
    await t.tap(find.text(apply ? 'Terapkan' : 'Batal'));
    await t.pumpAndSettle();
  }

  Future<void> revealChart(WidgetTester t) async {
    await t.scrollUntilVisible(
      find.byType(BarChart),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await t.pumpAndSettle();
  }

  testWidgets(
    'reference hero, shares, comparison denominator and stacked chart reconcile',
    (t) async {
      await seed();
      await open(t);
      expect(total(t), 'Rp 287.500');
      expect(find.text('47,83%'), findsOneWidget);
      expect(find.text('52,17%'), findsOneWidget);
      expect(find.text('5 transaksi'), findsOneWidget);
      await t.scrollUntilVisible(
        find.textContaining('pembanding Rp0'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('pembanding Rp0'), findsOneWidget);
      await revealChart(t);
      final chart = t.widget<BarChart>(find.byType(BarChart)).data;
      final rod = chart.barGroups.single.barRods.single;
      expect(rod.toY, 287500);
      expect(rod.rodStackItems.first.toY, 137500);
      expect(rod.rodStackItems.last.fromY, 137500);
      expect(rod.rodStackItems.last.toY, 287500);

      await t.scrollUntilVisible(
        find.text('Rata-rata biaya servis'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Rp 75.000'), findsOneWidget);
      expect(find.text('11 L'), findsOneWidget);
      expect(t.takeException(), isNull);
      await close(t);
    },
  );

  testWidgets(
    'draft cancel, custom range picker, apply and independent Activity filter',
    (t) async {
      await seed();
      await open(t);
      await choose(t, 'Bulan lalu', apply: false);
      expect(total(t), 'Rp 287.500');
      expect(
        container.read(selectedAnalyticsPeriodProvider).preset,
        AnalyticsPreset.currentMonth,
      );
      await t.tap(find.byKey(const ValueKey('analytics_period_button')));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(ChoiceChip, 'Rentang custom'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('analytics_custom_range')));
      await t.pumpAndSettle();
      expect(find.byType(DateRangePickerDialog), findsOneWidget);
      await t.tap(find.text('Simpan'));
      await t.pumpAndSettle();
      await t.tap(find.text('Terapkan'));
      await t.pumpAndSettle();
      expect(
        container.read(selectedAnalyticsPeriodProvider).preset,
        AnalyticsPreset.custom,
      );
      expect(total(t), 'Rp 287.500');
      expect(
        container.read(activityDateRangeProvider).preset,
        ActivityDatePreset.currentMonth,
      );
      await choose(t, 'Bulan lalu');
      expect(find.text('Tidak ada transaksi pada periode ini'), findsOneWidget);
      await close(t);
    },
  );

  testWidgets(
    'zero-cost service is not empty, chart axis valid, reactive create edit delete',
    (t) async {
      final id = await maintain(12, 52300, 0);
      await open(t);
      expect(total(t), 'Rp 0');
      expect(find.text('1 transaksi'), findsOneWidget);
      expect(find.text('Belum ada transaksi'), findsNothing);
      await revealChart(t);
      final chart = t.widget<BarChart>(find.byType(BarChart)).data;
      expect(chart.maxY, greaterThan(0));
      expect(chart.barGroups.single.barRods.single.toY, 0);
      await t.runAsync(
        () => service.updateServiceLog(
          id: id,
          vehicleId: vehicle,
          loggedAt: DateTime(2024, 5, 12),
          odometer: 52300,
          category: ServiceCategory.oil,
          title: 'Oli',
          totalCost: 50000,
        ),
      );
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.byKey(const ValueKey('analytics_total')),
        -250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(total(t), 'Rp 50.000');
      await t.runAsync(
        () => service.deleteServiceLog(id: id, vehicleId: vehicle),
      );
      await t.pumpAndSettle();
      expect(find.text('Belum ada transaksi'), findsOneWidget);
      await t.runAsync(() => fill(1, 52000, 5));
      await t.pumpAndSettle();
      expect(total(t), 'Rp 62.500');
      await close(t);
    },
  );

  testWidgets(
    'vehicle switching isolates records and period survives navigation',
    (t) async {
      await seed();
      final second = await VehicleRepository(db)
          .createVehicle(name: 'Brio QA', type: VehicleType.car);
      await fill(1, 5, 1, id: second);
      await open(t, shell: true);
      await choose(t, '3 bulan terakhir');
      await t.tap(find.text('Vario QA'));
      await t.pumpAndSettle();
      await t.tap(find.text('Brio QA'));
      await t.pump();
      expect(find.text('Rp 287.500'), findsNothing);
      await t.pumpAndSettle();
      expect(total(t), 'Rp 12.500');
      await t.tap(find.text('Aktivitas'));
      await t.pumpAndSettle();
      await t.tap(find.text('Analitik'));
      await t.pumpAndSettle();
      expect(
        container.read(selectedAnalyticsPeriodProvider).preset,
        AnalyticsPreset.last3Months,
      );
      expect(total(t), 'Rp 12.500');
      await close(t);
    },
  );

  testWidgets('performance metrics and monthly reference plots', (t) async {
    await seed();
    await open(t);
    Future<void> reveal(String label) async {
      await t.scrollUntilVisible(
        find.text(label),
        270,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pumpAndSettle();
    }

    await reveal('Performa Kendaraan');
    for (final label in ['41,7 km/L', 'Rp300/km', '300 km', 'Rp12.500/L']) {
      await reveal(label);
    }
    for (final title in [
      'Tren Efisiensi BBM',
      'Tren Harga BBM',
      'Jarak Tempuh',
      'Biaya BBM per Kilometer',
    ]) {
      await reveal(title);
      final plot = find.byKey(ValueKey('plot-$title'));
      await t.ensureVisible(plot);
      if (title == 'Jarak Tempuh') {
        expect(
          t.widget<BarChart>(plot).data.barGroups.single.barRods.single.toY,
          300,
        );
      } else {
        final points = t.widget<LineChart>(plot).data.lineBarsData.single.spots;
        expect(
          points.single.y,
          closeTo(
            {
              'Tren Efisiensi BBM': 250 / 6,
              'Tren Harga BBM': 12500,
              'Biaya BBM per Kilometer': 300,
            }[title]!,
            0.0001,
          ),
        );
      }
    }
    await close(t);
  });

  testWidgets('price chart keeps a gap between March and May purchases', (
    t,
  ) async {
    await fuel.createFuelLog(
      vehicleId: vehicle,
      loggedAt: DateTime(2024, 3, 10),
      odometer: 52000,
      volumeLiters: 1,
      pricePerLiter: 10000,
      totalCost: 10000,
      isFullTank: true,
    );
    await fill(10, 52250, 4);
    await open(t, width: 560);
    await choose(t, '3 bulan terakhir');
    final plot = find.byKey(const ValueKey('plot-Tren Harga BBM'));
    await t.scrollUntilVisible(
      plot,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(t.widget<LineChart>(plot).data.lineBarsData.single.spots, [
      const FlSpot(0, 10000),
      FlSpot.nullSpot,
      const FlSpot(2, 12500),
    ]);
    await close(t);
  });

  testWidgets(
    'service-only history distinguishes zero distance and missing fuel',
    (t) async {
      await maintain(11, 52000, 0);
      await maintain(12, 52000, 0);
      await open(t);
      for (final label in [
        '0 km',
        'Efisiensi BBM belum tersedia.',
        'Harga BBM belum tersedia.',
        'Biaya per kilometer belum tersedia.',
      ]) {
        await t.scrollUntilVisible(
          find.text(label),
          300,
          scrollable: find.byType(Scrollable).first,
        );
      }
      await close(t);
    },
  );

  testWidgets('no vehicles has onboarding CTA', (t) async {
    await db.delete(db.vehicles).go();
    await open(t);
    expect(find.text('Belum ada kendaraan'), findsOneWidget);
    expect(find.text('Tambah Kendaraan'), findsOneWidget);
    expect(find.byType(BarChart), findsNothing);
    await close(t);
  });

  testWidgets('history error retry reloads actual family', (t) async {
    container.dispose();
    var attempts = 0;
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        sharedPreferencesProvider.overrideWithValue(prefs),
        analyticsReferenceDateProvider.overrideWithValue(reference),
        analyticsHistoryProvider.overrideWith((ref, scope) {
          attempts++;
          return attempts == 1
              ? Stream<VehicleHistory>.error(StateError('QA'))
              : Stream.value(VehicleHistory([], scope.initial));
        }),
      ],
    );
    await open(t);
    expect(find.text('Gagal memuat analitik'), findsOneWidget);
    await t.tap(find.text('Coba Lagi'));
    await t.pumpAndSettle();
    expect(attempts, 2);
    expect(find.text('Belum ada transaksi'), findsOneWidget);
    await close(t);
  });

  testWidgets('large expenses fit the axis and retain the nominal tooltip', (
    t,
  ) async {
    await maintain(12, 52300, 987654321);
    await open(t, width: 320, scale: 1.25, dark: true);
    await revealChart(t);
    final data = t.widget<BarChart>(find.byType(BarChart)).data;
    final group = data.barGroups.single;
    final rod = group.barRods.single;
    expect(data.maxY.isFinite, isTrue);
    expect(data.maxY, greaterThanOrEqualTo(987654321));
    expect(rod.toY, 987654321);
    expect(
      data.barTouchData.touchTooltipData.getTooltipItem(group, 0, rod, 0)?.text,
      contains('Rp 987.654.321'),
    );
    expect(t.takeException(), isNull);
    await close(t);
  });

  for (final width in [320.0, 360.0, 390.0, 430.0, 1200.0]) {
    for (final dark in [false, true]) {
      for (final scale in [1.0, 1.25]) {
        testWidgets(
          'responsive ${width.toInt()} scale $scale dark=$dark chart and stats',
          (t) async {
            await seed();
            await open(t, width: width, scale: scale, dark: dark);
            await choose(t, '12 bulan terakhir');
            await revealChart(t);
            final chart = t.widget<BarChart>(find.byType(BarChart)).data;
            expect(chart.barGroups, isNotEmpty);
            expect(chart.barGroups.first.barRods.single.toY, 0);
            expect(find.byTooltip('Bulan berikutnya'), findsOneWidget);
            await t.scrollUntilVisible(
              find.text('Rata-rata biaya servis'),
              250,
              scrollable: find.byType(Scrollable).first,
            );
            await t.scrollUntilVisible(
              find.text('Biaya BBM per Kilometer'),
              400,
              scrollable: find.byType(Scrollable).first,
            );
            final card = find
                .ancestor(
                  of: find.text('Biaya BBM per Kilometer'),
                  matching: find.byType(AppCard),
                )
                .first;
            final next = find.descendant(
              of: card,
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is IconButton &&
                    widget.tooltip == 'Periode berikutnya',
              ),
            );
            await t.ensureVisible(next);
            while (t.widget<IconButton>(next).onPressed != null) {
              await t.ensureVisible(next);
              await t.pumpAndSettle();
              await t.tap(next);
              await t.pump();
              await t.pumpAndSettle();
            }
            final plot = t.widget<LineChart>(
              find.byKey(const ValueKey('plot-Biaya BBM per Kilometer')),
            );
            expect(plot.data.lineBarsData.single.spots.last.y, 300);
            expect(plot.data.lineBarsData.single.spots.first, FlSpot.nullSpot);
            expect(t.takeException(), isNull);
            await close(t);
          },
        );
      }
    }
  }
}
