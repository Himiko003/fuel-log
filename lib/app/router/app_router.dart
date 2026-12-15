import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/main_navigation_shell.dart';
import '../../features/activity/presentation/activity_screen.dart';
import '../../features/dashboard/presentation/home_screen.dart';
import '../../features/fuel_log/presentation/add_fuel_screen.dart';
import '../../features/garage/presentation/garage_screen.dart';
import '../../features/insights/presentation/insights_screen.dart';
import '../../features/onboarding/presentation/onboarding_screen.dart';
import '../../features/onboarding/presentation/splash_screen.dart';
import '../../features/onboarding/presentation/vehicle_setup_screen.dart';
import '../../features/service_log/presentation/add_service_screen.dart';
import 'app_routes.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: AppRoutes.splash,
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        name: 'splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.onboarding,
        name: 'onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: AppRoutes.vehicleSetup,
        name: 'vehicleSetup',
        builder: (context, state) => const VehicleSetupScreen(),
      ),
      GoRoute(
        path: AppRoutes.addFuel,
        name: 'addFuel',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const AddFuelScreen(),
      ),
      GoRoute(
        path: AppRoutes.addService,
        name: 'addService',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const AddServiceScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return MainNavigationShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.home,
                name: 'home',
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.activity,
                name: 'activity',
                builder: (context, state) => const ActivityScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.insights,
                name: 'insights',
                builder: (context, state) => const InsightsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.garage,
                name: 'garage',
                builder: (context, state) => const GarageScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
