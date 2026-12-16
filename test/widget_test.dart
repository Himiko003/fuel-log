import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_log/app/app.dart';
import 'package:fuel_log/core/constants/app_strings.dart';
import 'package:fuel_log/core/database/app_database.dart';
import 'package:fuel_log/core/database/tables/vehicles_table.dart';
import 'package:fuel_log/core/providers/database_provider.dart';
import 'package:fuel_log/core/providers/preferences_provider.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });
  testWidgets('renders 4 navigation tabs and opens Quick Add sheet', (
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
          VehiclesCompanion.insert(name: 'Honda HR-V', type: VehicleType.car),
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
    expect(find.text(AppStrings.navActivity), findsOneWidget);
    expect(find.text(AppStrings.navInsights), findsOneWidget);
    expect(find.text(AppStrings.navGarage), findsOneWidget);

    await tester.tap(find.text(AppStrings.navActivity));
    await tester.pumpAndSettle();
    expect(find.text('Riwayat pengeluaran kendaraanmu'), findsOneWidget);

    await tester.tap(find.text(AppStrings.navInsights));
    await tester.pumpAndSettle();
    expect(find.text('Belum ada transaksi'), findsOneWidget);

    await tester.tap(find.text(AppStrings.navGarage));
    await tester.pumpAndSettle();
    expect(find.text('Kendaraan aktif'), findsOneWidget);
    expect(find.text('Honda HR-V'), findsOneWidget);
    expect(find.text('1 kendaraan tersedia'), findsOneWidget);

    await tester.tap(find.byIcon(LucideIcons.plus));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.quickAddFuelTitle), findsOneWidget);
    expect(find.text(AppStrings.quickAddServiceTitle), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  });
}
