import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_log/core/database/app_database.dart';
import 'package:fuel_log/core/database/tables/reminders_table.dart';
import 'package:fuel_log/core/database/tables/service_logs_table.dart';
import 'package:fuel_log/core/database/tables/vehicles_table.dart';
import 'package:fuel_log/features/dashboard/domain/dashboard_summary.dart';

Vehicle _makeVehicle({int id = 1, int initialOdometer = 50000}) {
  final now = DateTime(2026, 12, 1);
  return Vehicle(
    id: id,
    name: 'Honda HR-V',
    type: VehicleType.car,
    brand: 'Honda',
    model: 'HR-V SE',
    plateNumber: 'B 1234 ABC',
    fuelType: 'Pertamax',
    initialOdometer: initialOdometer,
    currentOdometer: initialOdometer,
    tankCapacity: 40,
    isArchived: false,
    createdAt: now,
    updatedAt: now,
  );
}

FuelLog _makeFuelLog({
  required int id,
  required DateTime loggedAt,
  required int odometer,
  required double totalCost,
  required double volumeLiters,
  required bool isFullTank,
  int vehicleId = 1,
  String? stationName,
}) {
  return FuelLog(
    id: id,
    vehicleId: vehicleId,
    loggedAt: loggedAt,
    fuelType: null,
    odometer: odometer,
    totalCost: totalCost,
    pricePerLiter: totalCost / volumeLiters,
    volumeLiters: volumeLiters,
    isFullTank: isFullTank,
    stationName: stationName,
    notes: null,
    createdAt: loggedAt,
    updatedAt: loggedAt,
  );
}

ServiceLog _makeServiceLog({
  required int id,
  required DateTime loggedAt,
  required int odometer,
  required double totalCost,
  required String title,
  ServiceCategory category = ServiceCategory.oil,
  int vehicleId = 1,
}) {
  return ServiceLog(
    id: id,
    vehicleId: vehicleId,
    loggedAt: loggedAt,
    odometer: odometer,
    category: category,
    title: title,
    totalCost: totalCost,
    workshopName: 'Bengkel Resmi',
    notes: null,
    createdAt: loggedAt,
    updatedAt: loggedAt,
  );
}

void main() {
  group('DashboardAggregator', () {
    test('returns safe empty/insufficient state when vehicle has no logs', () {
      final vehicle = _makeVehicle(initialOdometer: 52000);
      final summary = DashboardAggregator.build(
        vehicle: vehicle,
        fuelLogs: const [],
        serviceLogs: const [],
        reminders: const [],
        selectedMonth: DateTime(2026, 12),
      );

      expect(summary.currentOdometer, 52000);
      expect(summary.monthlyFuelExpense, 0);
      expect(summary.monthlyServiceExpense, 0);
      expect(summary.monthlyTotalExpense, 0);
      expect(summary.fuelEfficiencyKmPerLiter, isNull);
      // Must never treat initialOdometer (52000) as traveled distance
      expect(summary.recordedDistanceKm, isNull);
      expect(summary.monthlyFuelVolumeLiters, isNull);
      expect(summary.fuelCostPerKm, isNull);
      expect(summary.upcomingMaintenance, isNull);
      expect(summary.hasMaintenanceAlert, isFalse);
      expect(summary.recentActivities, isEmpty);
    });

    test('aggregates monthly expenses and filters by selected month', () {
      final vehicle = _makeVehicle(initialOdometer: 10000);
      final fuelLogs = [
        _makeFuelLog(
          id: 1,
          loggedAt: DateTime(2026, 11, 20),
          odometer: 10200,
          totalCost: 200000,
          volumeLiters: 16,
          isFullTank: true,
        ),
        _makeFuelLog(
          id: 2,
          loggedAt: DateTime(2026, 12, 3),
          odometer: 10600,
          totalCost: 300000,
          volumeLiters: 25,
          isFullTank: true,
        ),
      ];
      final serviceLogs = [
        _makeServiceLog(
          id: 1,
          loggedAt: DateTime(2026, 12, 4),
          odometer: 10650,
          totalCost: 450000,
          title: 'Ganti Oli Mesin',
        ),
      ];

      final decSummary = DashboardAggregator.build(
        vehicle: vehicle,
        fuelLogs: fuelLogs,
        serviceLogs: serviceLogs,
        reminders: const [],
        selectedMonth: DateTime(2026, 12),
      );

      expect(decSummary.currentOdometer, 10650);
      expect(decSummary.monthlyFuelExpense, 300000);
      expect(decSummary.monthlyServiceExpense, 450000);
      expect(decSummary.monthlyTotalExpense, 750000);
      expect(decSummary.monthlyFuelVolumeLiters, 25);
      // Distance in Dec: maxInMonth (10650) - Nov baseline (10200) = 450
      expect(decSummary.recordedDistanceKm, 450);

      final novSummary = DashboardAggregator.build(
        vehicle: vehicle,
        fuelLogs: fuelLogs,
        serviceLogs: serviceLogs,
        reminders: const [],
        selectedMonth: DateTime(2026, 11),
      );
      expect(novSummary.monthlyFuelExpense, 200000);
      expect(novSummary.monthlyServiceExpense, 0);
      // Only 1 log in Nov with no prior baseline -> insufficient for distance
      expect(novSummary.recordedDistanceKm, isNull);
    });

    test(
      'computes km/L and Rp/km strictly from matched full-to-full intervals',
      () {
        final vehicle = _makeVehicle(initialOdometer: 10000);
        final fuelLogs = [
          _makeFuelLog(
            id: 1,
            loggedAt: DateTime(2026, 12, 1),
            odometer: 10000,
            totalCost: 350000,
            volumeLiters: 28,
            isFullTank: true,
          ),
          // Intermediate partial fill
          _makeFuelLog(
            id: 2,
            loggedAt: DateTime(2026, 12, 3),
            odometer: 10200,
            totalCost: 120000,
            volumeLiters: 10,
            isFullTank: false,
          ),
          // Closing full fill: 500 km, (10 + 15) = 25 L, cost (120000 + 180000) = 300000
          _makeFuelLog(
            id: 3,
            loggedAt: DateTime(2026, 12, 6),
            odometer: 10500,
            totalCost: 180000,
            volumeLiters: 15,
            isFullTank: true,
          ),
        ];

        final summary = DashboardAggregator.build(
          vehicle: vehicle,
          fuelLogs: fuelLogs,
          serviceLogs: const [],
          reminders: const [],
          selectedMonth: DateTime(2026, 12),
        );

        expect(summary.fuelEfficiencyKmPerLiter, closeTo(20.0, 0.001));
        expect(summary.fuelCostPerKm, closeTo(600.0, 0.001));
        expect(summary.monthlyFuelVolumeLiters, closeTo(53.0, 0.001));
        expect(summary.recordedDistanceKm, 500);
      },
    );

    test('returns null efficiency and costPerKm with only partial logs', () {
      final vehicle = _makeVehicle(initialOdometer: 10000);
      final fuelLogs = [
        _makeFuelLog(
          id: 1,
          loggedAt: DateTime(2026, 12, 1),
          odometer: 10000,
          totalCost: 100000,
          volumeLiters: 8,
          isFullTank: false,
        ),
        _makeFuelLog(
          id: 2,
          loggedAt: DateTime(2026, 12, 5),
          odometer: 10200,
          totalCost: 100000,
          volumeLiters: 8,
          isFullTank: false,
        ),
      ];

      final summary = DashboardAggregator.build(
        vehicle: vehicle,
        fuelLogs: fuelLogs,
        serviceLogs: const [],
        reminders: const [],
        selectedMonth: DateTime(2026, 12),
      );

      expect(summary.fuelEfficiencyKmPerLiter, isNull);
      expect(summary.fuelCostPerKm, isNull);
    });

    test('sorts recent activities newest first and limits to 3 items', () {
      final vehicle = _makeVehicle(initialOdometer: 10000);
      final fuelLogs = [
        _makeFuelLog(
          id: 1,
          loggedAt: DateTime(2026, 12, 1),
          odometer: 10000,
          totalCost: 100000,
          volumeLiters: 8,
          isFullTank: true,
          stationName: 'Pertamina',
        ),
        _makeFuelLog(
          id: 2,
          loggedAt: DateTime(2026, 12, 4),
          odometer: 10300,
          totalCost: 150000,
          volumeLiters: 12,
          isFullTank: true,
          stationName: 'Shell',
        ),
      ];
      final serviceLogs = [
        _makeServiceLog(
          id: 1,
          loggedAt: DateTime(2026, 12, 2),
          odometer: 10100,
          totalCost: 250000,
          title: 'Spooring',
        ),
        _makeServiceLog(
          id: 2,
          loggedAt: DateTime(2026, 12, 5),
          odometer: 10400,
          totalCost: 400000,
          title: 'Ganti Oli',
        ),
      ];

      final summary = DashboardAggregator.build(
        vehicle: vehicle,
        fuelLogs: fuelLogs,
        serviceLogs: serviceLogs,
        reminders: const [],
        selectedMonth: DateTime(2026, 12),
      );

      expect(summary.recentActivities, hasLength(3));
      expect(summary.recentActivities[0].title, 'Ganti Oli');
      expect(summary.recentActivities[1].title, 'BBM · Shell');
      expect(summary.recentActivities[2].title, 'Spooring');
    });

    test(
      'ranks overdue reminder first and omits progress without interval',
      () {
        final vehicle = _makeVehicle(initialOdometer: 15200);
        final now = DateTime(2026, 12, 4);
        final reminders = [
          Reminder(
            id: 1,
            vehicleId: 1,
            title: 'Pajak STNK',
            triggerType: ReminderTriggerType.date,
            targetDate: DateTime(2026, 12, 20),
            intervalDays: null,
            targetOdometer: null,
            intervalKm: null,
            status: ReminderStatus.active,
            notificationsEnabled: true,
            completedAt: null,
            notes: null,
            createdAt: now,
            updatedAt: now,
          ),
          Reminder(
            id: 2,
            vehicleId: 1,
            title: 'Ganti Oli',
            triggerType: ReminderTriggerType.odometer,
            targetDate: null,
            intervalDays: null,
            targetOdometer: 15000,
            intervalKm: 5000,
            status: ReminderStatus.active,
            notificationsEnabled: true,
            completedAt: null,
            notes: null,
            createdAt: now,
            updatedAt: now,
          ),
        ];

        final summary = DashboardAggregator.build(
          vehicle: vehicle,
          fuelLogs: const [],
          serviceLogs: const [],
          reminders: reminders,
          selectedMonth: DateTime(2026, 12),
          now: now,
        );

        expect(summary.hasMaintenanceAlert, isTrue);
        expect(summary.upcomingMaintenance, isNotNull);
        expect(summary.upcomingMaintenance!.title, 'Ganti Oli');
        expect(
          summary.upcomingMaintenance!.urgency,
          MaintenanceUrgency.overdue,
        );
        expect(summary.upcomingMaintenance!.progress, 1.0);
      },
    );
  });
}
