import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/database_provider.dart';
import '../../../garage/presentation/providers/vehicle_providers.dart';
import '../../data/dashboard_repository.dart';
import '../../domain/dashboard_summary.dart';

final dashboardRepositoryProvider = Provider<DashboardRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return DashboardRepository(db);
});

/// Manages the calendar month currently inspected on the Home dashboard.
class SelectedDashboardMonthNotifier extends Notifier<DateTime> {
  @override
  DateTime build() {
    final now = DateTime.now();
    return DateTime(now.year, now.month);
  }

  void previousMonth() {
    state = DateTime(state.year, state.month - 1);
  }

  void nextMonth() {
    state = DateTime(state.year, state.month + 1);
  }

  void setMonth(DateTime month) {
    state = DateTime(month.year, month.month);
  }
}

final selectedDashboardMonthProvider =
    NotifierProvider<SelectedDashboardMonthNotifier, DateTime>(
      SelectedDashboardMonthNotifier.new,
    );

/// Reactive dashboard summary scoped to [activeVehicleProvider] and [selectedDashboardMonthProvider].
final dashboardSummaryProvider = StreamProvider<DashboardSummary?>((ref) {
  final activeVehicle = ref.watch(activeVehicleProvider);
  if (activeVehicle == null) {
    return Stream<DashboardSummary?>.value(null);
  }

  final selectedMonth = ref.watch(selectedDashboardMonthProvider);
  final repository = ref.watch(dashboardRepositoryProvider);

  return repository.watchDashboardSummary(
    vehicle: activeVehicle,
    selectedMonth: selectedMonth,
  );
});
