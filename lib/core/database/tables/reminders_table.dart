import 'package:drift/drift.dart';

import 'vehicles_table.dart';

/// Trigger strategy for maintenance reminders.
enum ReminderTriggerType { date, odometer, both }

/// Lifecycle status of a maintenance reminder.
enum ReminderStatus { active, completed, snoozed }

/// Drift table definition for `reminders`.
class Reminders extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get vehicleId =>
      integer().references(Vehicles, #id, onDelete: KeyAction.cascade)();
  TextColumn get title => text().withLength(min: 1, max: 120)();
  TextColumn get triggerType => textEnum<ReminderTriggerType>()();
  DateTimeColumn get targetDate => dateTime().nullable()();
  IntColumn get intervalDays => integer().nullable()();
  IntColumn get targetOdometer => integer().nullable()();
  IntColumn get intervalKm => integer().nullable()();
  TextColumn get status => textEnum<ReminderStatus>().withDefault(
    Constant(ReminderStatus.active.name),
  )();
  BoolColumn get notificationsEnabled =>
      boolean().withDefault(const Constant(true))();
  DateTimeColumn get completedAt => dateTime().nullable()();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}
