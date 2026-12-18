import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/database/app_database.dart';
import '../../core/widgets/main_navigation_shell.dart';
import '../../features/reminders/presentation/reminder_form_screen.dart';
import '../../features/reminders/presentation/reminder_screen.dart';
import '../../features/activity/domain/activity_item.dart';
import '../../features/activity/presentation/activity_screen.dart';
import '../../features/activity/presentation/providers/activity_providers.dart';
import '../../features/activity/presentation/transaction_detail_screen.dart';
import '../../features/dashboard/presentation/home_screen.dart';
import '../../features/fuel_log/presentation/add_fuel_screen.dart';
import '../../features/garage/presentation/garage_screen.dart';
import '../../features/garage/presentation/providers/vehicle_providers.dart';
import '../../features/garage/presentation/vehicle_detail_screen.dart';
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
      GoRoute(
        path: '/activity/:vehicleId/:identity',
        name: 'activityDetail',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final vehicleId = int.tryParse(
            state.pathParameters['vehicleId'] ?? '',
          );
          final identity = ActivityIdentity.tryParse(
            state.pathParameters['identity'] ?? '',
          );
          return TransactionDetailScreen(
            vehicleId: vehicleId,
            identity: identity,
          );
        },
      ),
      GoRoute(
        path: '/activity/:vehicleId/:identity/edit',
        name: 'activityEdit',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final vehicleId = int.tryParse(
            state.pathParameters['vehicleId'] ?? '',
          );
          final identity = ActivityIdentity.tryParse(
            state.pathParameters['identity'] ?? '',
          );
          final extra = state.extra;
          return _EditTransactionRouteScreen(
            vehicleId: vehicleId,
            identity: identity,
            initialItem: extra is ActivityItem ? extra : null,
          );
        },
      ),
      GoRoute(
        path: '/reminders/:vehicleId',
        builder: (_, state) => ReminderScreen(vehicleId: _vehicleId(state)),
        routes: [
          GoRoute(
            path: 'add',
            builder: (_, state) =>
                ReminderFormScreen(vehicleId: _vehicleId(state)),
          ),
          GoRoute(
            path: ':reminderId',
            builder: (_, state) => ReminderDetailScreen(
              vehicleId: _vehicleId(state),
              reminderId: _reminderId(state),
            ),
            routes: [
              GoRoute(
                path: 'edit',
                builder: (_, state) => ReminderFormScreen(
                  vehicleId: _vehicleId(state),
                  reminderId: _reminderId(state),
                  editing: true,
                ),
              ),
              GoRoute(
                path: 'complete',
                builder: (_, state) {
                  final vehicleId = _vehicleId(state);
                  final reminderId = _reminderId(state);
                  final snapshot = state.extra;
                  if (snapshot is Reminder &&
                      snapshot.id == reminderId &&
                      snapshot.vehicleId == vehicleId) {
                    return AddServiceScreen(completingReminder: snapshot);
                  }
                  return ReminderDetailScreen(
                    vehicleId: vehicleId,
                    reminderId: reminderId,
                  );
                },
              ),
            ],
          ),
        ],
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
                routes: [
                  GoRoute(
                    path: 'add',
                    builder: (_, _) =>
                        const VehicleSetupScreen(fromGarage: true),
                  ),
                  GoRoute(
                    path: ':vehicleId',
                    builder: (_, state) => VehicleDetailScreen(
                      vehicleId: int.tryParse(
                        state.pathParameters['vehicleId'] ?? '',
                      ),
                    ),
                    routes: [
                      GoRoute(
                        path: 'edit',
                        builder: (_, state) => VehicleEditScreen(
                          vehicleId: int.tryParse(
                            state.pathParameters['vehicleId'] ?? '',
                          ),
                        ),
                      ),
                      GoRoute(
                        path: 'history',
                        builder: (_, state) => VehicleHistoryScreen(
                          vehicleId: int.tryParse(
                            state.pathParameters['vehicleId'] ?? '',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
});

int? _vehicleId(GoRouterState state) =>
    int.tryParse(state.pathParameters['vehicleId'] ?? '');
int? _reminderId(GoRouterState state) =>
    int.tryParse(state.pathParameters['reminderId'] ?? '');

class _EditTransactionRouteScreen extends ConsumerWidget {
  const _EditTransactionRouteScreen({
    required this.vehicleId,
    required this.identity,
    this.initialItem,
  });

  final int? vehicleId;
  final ActivityIdentity? identity;
  final ActivityItem? initialItem;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vId = vehicleId;
    final id = identity;
    if (vId == null || vId <= 0 || id == null) {
      return TransactionDetailScreen(vehicleId: vId, identity: id);
    }

    final vehicle = ref.watch(vehicleDetailProvider(vId));
    if (vehicle.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (vehicle.asData?.value?.isArchived != false) {
      return TransactionDetailScreen(vehicleId: vId, identity: identity);
    }
    final seeded = initialItem;
    if (seeded != null && seeded.vehicleId == vId && seeded.identity == id) {
      return switch (seeded) {
        FuelActivityItem(:final log) => AddFuelScreen(initialLog: log),
        ServiceActivityItem(:final log) => AddServiceScreen(initialLog: log),
      };
    }

    final detailAsync = ref.watch(
      activityDetailProvider((vehicleId: vId, identity: id)),
    );

    return detailAsync.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (_, _) => TransactionDetailScreen(vehicleId: vId, identity: id),
      data: (item) {
        if (item == null) {
          return TransactionDetailScreen(vehicleId: vId, identity: id);
        }
        return switch (item) {
          FuelActivityItem(:final log) => AddFuelScreen(initialLog: log),
          ServiceActivityItem(:final log) => AddServiceScreen(initialLog: log),
        };
      },
    );
  }
}
