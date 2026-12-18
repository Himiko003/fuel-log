import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_log/core/database/app_database.dart';
import 'package:fuel_log/core/database/tables/reminders_table.dart';
import 'package:fuel_log/core/database/tables/vehicles_table.dart';
import 'package:fuel_log/features/reminders/domain/reminder_schedule.dart';

void main() {
  final today = DateTime(2028, 2, 29, 21);
  final vehicle = Vehicle(
    id: 1,
    name: 'Uji',
    type: VehicleType.car,
    fuelType: 'Pertamax',
    initialOdometer: 0,
    currentOdometer: 1000,
    isArchived: false,
    createdAt: today,
    updatedAt: today,
  );

  for (final (dateDelta, kmDelta, expected) in [
    (8, null, ReminderDueStatus.upcoming),
    (7, null, ReminderDueStatus.dueSoon),
    (0, null, ReminderDueStatus.due),
    (-1, null, ReminderDueStatus.overdue),
    (null, 301, ReminderDueStatus.upcoming),
    (null, 300, ReminderDueStatus.dueSoon),
    (null, 0, ReminderDueStatus.due),
    (null, -1, ReminderDueStatus.overdue),
    (30, 0, ReminderDueStatus.due),
    (0, 400, ReminderDueStatus.due),
    (-1, 0, ReminderDueStatus.overdue),
  ]) {
    test('calendar-day delta $dateDelta and odometer delta $kmDelta', () {
      final reminder = Reminder(
        id: 1,
        vehicleId: 1,
        title: 'Servis',
        triggerType: dateDelta == null
            ? ReminderTriggerType.odometer
            : kmDelta == null
            ? ReminderTriggerType.date
            : ReminderTriggerType.both,
        targetDate: dateDelta == null
            ? null
            : DateTime(2028, 2, 29 + dateDelta, 8),
        targetOdometer: kmDelta == null ? null : 1000 + kmDelta,
        status: ReminderStatus.active,
        notificationsEnabled: true,
        createdAt: today,
        updatedAt: today,
      );
      final evaluation = ReminderEvaluation.calculate(
        reminder,
        vehicle,
        today: today,
      );
      expect(evaluation.status, expected);
      expect(evaluation.remainingDays, dateDelta);
      expect(evaluation.remainingKilometers, kmDelta);
    });
  }
}
