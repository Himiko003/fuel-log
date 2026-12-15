import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_log/app/app.dart';
import 'package:fuel_log/core/database/app_database.dart';
import 'package:fuel_log/core/database/tables/vehicles_table.dart';
import 'package:fuel_log/core/providers/database_provider.dart';
import 'package:fuel_log/core/providers/preferences_provider.dart';
import 'package:fuel_log/core/providers/theme_provider.dart';
import 'package:fuel_log/features/onboarding/presentation/onboarding_screen.dart';
import 'package:fuel_log/features/onboarding/presentation/splash_screen.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  test('loads approved FuelLog branding assets from asset bundle', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final logoBytes = await rootBundle.load('assets/branding/fuellog_logo.png');
    final iconBytes = await rootBundle.load(
      'assets/branding/fuellog_app_icon.png',
    );
    expect(logoBytes.lengthInBytes, greaterThan(0));
    expect(iconBytes.lengthInBytes, greaterThan(0));
  });

  testWidgets(
    'renders FuelLog logo on SplashScreen, OnboardingScreen, and HomeScreen brand header in 320dp dark mode',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({
        PreferenceKeys.hasCompletedOnboarding: false,
      });
      final prefs = await SharedPreferences.getInstance();
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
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

      // SplashScreen shows approved logo
      expect(find.byType(SplashScreen), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);

      // Transitions to OnboardingScreen with approved logo
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();
      expect(find.byType(OnboardingScreen), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);

      // Seed vehicle & navigate to HomeScreen in dark mode
      await db
          .into(db.vehicles)
          .insert(
            VehiclesCompanion.insert(
              name: 'Vario 160',
              type: VehicleType.motorcycle,
            ),
          );
      await prefs.setBool(PreferenceKeys.hasCompletedOnboarding, true);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(FuelLogApp)),
      );
      await container
          .read(themeModeProvider.notifier)
          .setThemeMode(ThemeMode.dark);
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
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

      expect(find.byType(Image), findsOneWidget);
      expect(find.text('Fuel'), findsOneWidget);
      expect(find.text('Log'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 10));
    },
  );
}
