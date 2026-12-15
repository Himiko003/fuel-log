import 'dart:math' as math;

import '../../../core/database/app_database.dart';
import '../../../core/database/tables/reminders_table.dart';
import '../../../core/database/tables/service_logs_table.dart';
import '../../../core/utils/fuel_efficiency.dart';

/// Unified recent transaction item shown on the Home dashboard.
class RecentActivityItem {
  const RecentActivityItem({
    required this.id,
    required this.isFuel,
    required this.title,
    required this.loggedAt,
    required this.odometer,
    required this.amount,
    this.volumeLiters,
    this.isFullTank,
    this.serviceCategory,
    this.workshopName,
  });

  final int id;
  final bool isFuel;
  final String title;
  final DateTime loggedAt;
  final int odometer;
  final double amount;
  final double? volumeLiters;
  final bool? isFullTank;
  final ServiceCategory? serviceCategory;
  final String? workshopName;
}

enum MaintenanceUrgency { overdue, soon, scheduled }

/// Evaluated nearest active maintenance reminder for the active vehicle.
class UpcomingMaintenanceInfo {
  const UpcomingMaintenanceInfo({
    required this.id,
    required this.title,
    required this.urgency,
    this.remainingKm,
    this.remainingDays,
    this.progress,
  });

  final int id;
  final String title;
  final MaintenanceUrgency urgency;
  final int? remainingKm;
  final int? remainingDays;

  /// Completion ratio `0.0..1.0` when interval metadata is available; otherwise `null`.
  final double? progress;
}

/// Aggregated dashboard data scoped to a single [Vehicle] and [selectedMonth].
class DashboardSummary {
  const DashboardSummary({
    required this.vehicle,
    required this.selectedMonth,
    required this.currentOdometer,
    required this.monthlyFuelExpense,
    required this.monthlyServiceExpense,
    required this.monthlyTotalExpense,
    required this.fuelEfficiencyKmPerLiter,
    required this.recordedDistanceKm,
    required this.monthlyFuelVolumeLiters,
    required this.fuelCostPerKm,
    required this.upcomingMaintenance,
    required this.hasMaintenanceAlert,
    required this.recentActivities,
  });

  final Vehicle vehicle;
  final DateTime selectedMonth;
  final int currentOdometer;
  final double monthlyFuelExpense;
  final double monthlyServiceExpense;
  final double monthlyTotalExpense;
  final double? fuelEfficiencyKmPerLiter;
  final int? recordedDistanceKm;
  final double? monthlyFuelVolumeLiters;
  final double? fuelCostPerKm;
  final UpcomingMaintenanceInfo? upcomingMaintenance;
  final bool hasMaintenanceAlert;
  final List<RecentActivityItem> recentActivities;
}

/// Pure aggregation logic for [DashboardSummary].
///
/// Period assignment rule for full-to-full intervals:
/// A valid full-to-full measurement interval is assigned to the calendar month
/// of its closing full-tank log (`interval.endDate`), because efficiency and
/// interval cost per km are only known once the closing full fill is recorded.
abstract final class DashboardAggregator {
  static DashboardSummary build({
    required Vehicle vehicle,
    required List<FuelLog> fuelLogs,
    required List<ServiceLog> serviceLogs,
    required List<Reminder> reminders,
    required DateTime selectedMonth,
    DateTime? now,
  }) {
    final referenceNow = now ?? DateTime.now();
    final monthStart = DateTime(selectedMonth.year, selectedMonth.month);
    final monthEnd = DateTime(selectedMonth.year, selectedMonth.month + 1);

    final currentOdometer = _computeCurrentOdometer(
      initialOdometer: vehicle.initialOdometer,
      fuelLogs: fuelLogs,
      serviceLogs: serviceLogs,
    );

    final monthFuelLogs = fuelLogs
        .where(
          (log) =>
              !log.loggedAt.isBefore(monthStart) &&
              log.loggedAt.isBefore(monthEnd),
        )
        .toList();

    final monthServiceLogs = serviceLogs
        .where(
          (log) =>
              !log.loggedAt.isBefore(monthStart) &&
              log.loggedAt.isBefore(monthEnd),
        )
        .toList();

    final monthlyFuelExpense = monthFuelLogs.fold<double>(
      0,
      (sum, log) => sum + log.totalCost,
    );
    final monthlyServiceExpense = monthServiceLogs.fold<double>(
      0,
      (sum, log) => sum + log.totalCost,
    );
    final monthlyTotalExpense = monthlyFuelExpense + monthlyServiceExpense;

    final monthlyFuelVolumeLiters = monthFuelLogs.isEmpty
        ? null
        : monthFuelLogs.fold<double>(0, (sum, log) => sum + log.volumeLiters);

    final allIntervals = FuelEfficiencyCalculator.calculateIntervals(
      fuelLogs
          .map(
            (e) => FuelLogSample(
              loggedAt: e.loggedAt,
              odometer: e.odometer,
              volumeLiters: e.volumeLiters,
              isFullTank: e.isFullTank,
              totalCost: e.totalCost,
            ),
          )
          .toList(),
    );

    final monthIntervals = allIntervals
        .where(
          (interval) =>
              !interval.endDate.isBefore(monthStart) &&
              interval.endDate.isBefore(monthEnd),
        )
        .toList();

    double? fuelEfficiencyKmPerLiter;
    double? fuelCostPerKm;
    if (monthIntervals.isNotEmpty) {
      final totalDistance = monthIntervals.fold<int>(
        0,
        (sum, item) => sum + item.distanceKm,
      );
      final totalLiters = monthIntervals.fold<double>(
        0,
        (sum, item) => sum + item.totalFuelLiters,
      );
      final totalCost = monthIntervals.fold<double>(
        0,
        (sum, item) => sum + item.totalCost,
      );

      if (totalDistance > 0 && totalLiters > 0) {
        fuelEfficiencyKmPerLiter = totalDistance / totalLiters;
      }
      if (totalDistance > 0 && totalCost > 0) {
        fuelCostPerKm = totalCost / totalDistance;
      }
    }

    final recordedDistanceKm = _computeRecordedDistance(
      fuelLogs: fuelLogs,
      serviceLogs: serviceLogs,
      monthStart: monthStart,
      monthEnd: monthEnd,
    );

    final activeReminders = reminders
        .where((r) => r.status == ReminderStatus.active)
        .toList();

    final upcomingMaintenance = _pickNearestReminder(
      reminders: activeReminders,
      currentOdometer: currentOdometer,
      now: referenceNow,
    );

    final recentActivities = _buildRecentActivities(
      fuelLogs: fuelLogs,
      serviceLogs: serviceLogs,
    );

    return DashboardSummary(
      vehicle: vehicle,
      selectedMonth: monthStart,
      currentOdometer: currentOdometer,
      monthlyFuelExpense: monthlyFuelExpense,
      monthlyServiceExpense: monthlyServiceExpense,
      monthlyTotalExpense: monthlyTotalExpense,
      fuelEfficiencyKmPerLiter: fuelEfficiencyKmPerLiter,
      recordedDistanceKm: recordedDistanceKm,
      monthlyFuelVolumeLiters: monthlyFuelVolumeLiters,
      fuelCostPerKm: fuelCostPerKm,
      upcomingMaintenance: upcomingMaintenance,
      hasMaintenanceAlert: activeReminders.isNotEmpty,
      recentActivities: recentActivities,
    );
  }

  static int _computeCurrentOdometer({
    required int initialOdometer,
    required List<FuelLog> fuelLogs,
    required List<ServiceLog> serviceLogs,
  }) {
    var maxOdo = initialOdometer;
    for (final log in fuelLogs) {
      if (log.odometer > maxOdo) maxOdo = log.odometer;
    }
    for (final log in serviceLogs) {
      if (log.odometer > maxOdo) maxOdo = log.odometer;
    }
    return maxOdo;
  }

  /// Computes recorded travel distance for `[monthStart, monthEnd)` without
  /// ever treating `vehicle.initialOdometer` as traveled distance.
  static int? _computeRecordedDistance({
    required List<FuelLog> fuelLogs,
    required List<ServiceLog> serviceLogs,
    required DateTime monthStart,
    required DateTime monthEnd,
  }) {
    final allPoints = <({DateTime loggedAt, int odometer})>[
      for (final f in fuelLogs) (loggedAt: f.loggedAt, odometer: f.odometer),
      for (final s in serviceLogs) (loggedAt: s.loggedAt, odometer: s.odometer),
    ];

    if (allPoints.isEmpty) return null;

    final inMonth = allPoints
        .where(
          (p) =>
              !p.loggedAt.isBefore(monthStart) && p.loggedAt.isBefore(monthEnd),
        )
        .toList();

    if (inMonth.isEmpty) return null;

    final beforeMonth = allPoints
        .where((p) => p.loggedAt.isBefore(monthStart))
        .toList();

    var maxInMonth = inMonth.first.odometer;
    var minInMonth = inMonth.first.odometer;
    for (final p in inMonth) {
      if (p.odometer > maxInMonth) maxInMonth = p.odometer;
      if (p.odometer < minInMonth) minInMonth = p.odometer;
    }

    if (beforeMonth.isNotEmpty) {
      beforeMonth.sort((a, b) {
        final dateCmp = a.loggedAt.compareTo(b.loggedAt);
        if (dateCmp != 0) return dateCmp;
        return a.odometer.compareTo(b.odometer);
      });
      final baseline = beforeMonth.last.odometer;
      return math.max(0, maxInMonth - baseline);
    }

    if (inMonth.length >= 2) {
      return math.max(0, maxInMonth - minInMonth);
    }

    return null;
  }

  static UpcomingMaintenanceInfo? _pickNearestReminder({
    required List<Reminder> reminders,
    required int currentOdometer,
    required DateTime now,
  }) {
    if (reminders.isEmpty) return null;

    final today = DateTime(now.year, now.month, now.day);

    final evaluated = reminders.map((reminder) {
      int? remainingKm;
      if (reminder.triggerType != ReminderTriggerType.date &&
          reminder.targetOdometer != null) {
        remainingKm = reminder.targetOdometer! - currentOdometer;
      }

      int? remainingDays;
      if (reminder.triggerType != ReminderTriggerType.odometer &&
          reminder.targetDate != null) {
        final targetDay = DateTime(
          reminder.targetDate!.year,
          reminder.targetDate!.month,
          reminder.targetDate!.day,
        );
        remainingDays = targetDay.difference(today).inDays;
      }

      final isOverdue =
          (remainingKm != null && remainingKm <= 0) ||
          (remainingDays != null && remainingDays < 0);

      final isSoon =
          !isOverdue &&
          ((remainingKm != null && remainingKm <= 500) ||
              (remainingDays != null && remainingDays <= 7));

      final urgency = isOverdue
          ? MaintenanceUrgency.overdue
          : isSoon
          ? MaintenanceUrgency.soon
          : MaintenanceUrgency.scheduled;

      double? progress;
      if (reminder.intervalKm != null &&
          reminder.intervalKm! > 0 &&
          reminder.targetOdometer != null) {
        final startOdo = reminder.targetOdometer! - reminder.intervalKm!;
        progress = ((currentOdometer - startOdo) / reminder.intervalKm!).clamp(
          0.0,
          1.0,
        );
      } else if (reminder.intervalDays != null &&
          reminder.intervalDays! > 0 &&
          reminder.targetDate != null) {
        final startDate = reminder.targetDate!.subtract(
          Duration(days: reminder.intervalDays!),
        );
        final elapsedHours = now.difference(startDate).inHours;
        final totalHours = reminder.intervalDays! * 24;
        if (totalHours > 0) {
          progress = (elapsedHours / totalHours).clamp(0.0, 1.0);
        }
      }

      // Rank score: overdue first, then smallest normalized remaining distance/days
      final rankScore = _computeRankScore(
        urgency: urgency,
        remainingKm: remainingKm,
        remainingDays: remainingDays,
      );

      return (
        info: UpcomingMaintenanceInfo(
          id: reminder.id,
          title: reminder.title,
          urgency: urgency,
          remainingKm: remainingKm,
          remainingDays: remainingDays,
          progress: progress,
        ),
        rank: rankScore,
      );
    }).toList();

    evaluated.sort((a, b) => a.rank.compareTo(b.rank));
    return evaluated.first.info;
  }

  static double _computeRankScore({
    required MaintenanceUrgency urgency,
    required int? remainingKm,
    required int? remainingDays,
  }) {
    final base = switch (urgency) {
      MaintenanceUrgency.overdue => 0.0,
      MaintenanceUrgency.soon => 100000.0,
      MaintenanceUrgency.scheduled => 200000.0,
    };

    final kmScore = remainingKm != null
        ? remainingKm.toDouble()
        : double.infinity;
    final dayScore = remainingDays != null
        ? remainingDays * 50.0
        : double.infinity;

    final metric = math.min(kmScore, dayScore);
    return base + (metric.isFinite ? metric : 50000.0);
  }

  static List<RecentActivityItem> _buildRecentActivities({
    required List<FuelLog> fuelLogs,
    required List<ServiceLog> serviceLogs,
  }) {
    final items = <RecentActivityItem>[
      for (final fuel in fuelLogs)
        RecentActivityItem(
          id: fuel.id,
          isFuel: true,
          title: fuel.stationName != null && fuel.stationName!.trim().isNotEmpty
              ? 'BBM · ${fuel.stationName!.trim()}'
              : 'Pengisian BBM',
          loggedAt: fuel.loggedAt,
          odometer: fuel.odometer,
          amount: fuel.totalCost,
          volumeLiters: fuel.volumeLiters,
          isFullTank: fuel.isFullTank,
        ),
      for (final service in serviceLogs)
        RecentActivityItem(
          id: service.id,
          isFuel: false,
          title: service.title,
          loggedAt: service.loggedAt,
          odometer: service.odometer,
          amount: service.totalCost,
          serviceCategory: service.category,
          workshopName: service.workshopName,
        ),
    ];

    items.sort((a, b) {
      final dateCmp = b.loggedAt.compareTo(a.loggedAt);
      if (dateCmp != 0) return dateCmp;
      final odoCmp = b.odometer.compareTo(a.odometer);
      if (odoCmp != 0) return odoCmp;
      final idCmp = b.id.compareTo(a.id);
      if (idCmp != 0) return idCmp;
      // Deterministic tie-breaker when FuelLog and ServiceLog share timestamp, odometer, and ID.
      if (a.isFuel != b.isFuel) return a.isFuel ? 1 : -1;
      return 0;
    });

    return items.take(3).toList();
  }
}
