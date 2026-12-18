import '../../../core/database/app_database.dart';
import '../../../core/database/tables/reminders_table.dart';

const reminderDueSoonDays = 7;
const reminderDueSoonKilometers = 300;
const _maxExactKilometers = 9007199254740991;

enum ReminderDueStatus {
  upcoming,
  dueSoon,
  due,
  overdue,
  unscheduled,
  completed,
  disabled,
  suspended,
}

extension ReminderPriority on ReminderDueStatus {
  bool get needsAttention => switch (this) {
    ReminderDueStatus.overdue ||
    ReminderDueStatus.due ||
    ReminderDueStatus.dueSoon => true,
    _ => false,
  };

  bool get isScheduled => needsAttention || this == ReminderDueStatus.upcoming;

  int get priority => switch (this) {
    ReminderDueStatus.overdue => 0,
    ReminderDueStatus.due => 1,
    ReminderDueStatus.dueSoon => 2,
    ReminderDueStatus.upcoming => 3,
    _ => 4,
  };
}

/// User-entered schedule. A combined recurring schedule advances both targets.
class ReminderSchedule {
  const ReminderSchedule({
    required this.triggerType,
    this.targetDate,
    this.targetOdometer,
    this.intervalDays,
    this.intervalKm,
  });

  ReminderSchedule.fromReminder(Reminder reminder)
    : this(
        triggerType: reminder.triggerType,
        targetDate: reminder.targetDate,
        targetOdometer: reminder.targetOdometer,
        intervalDays: reminder.intervalDays,
        intervalKm: reminder.intervalKm,
      );

  final ReminderTriggerType triggerType;
  final DateTime? targetDate;
  final int? targetOdometer;
  final int? intervalDays;
  final int? intervalKm;

  bool get _usesDate => triggerType != ReminderTriggerType.odometer;
  bool get _usesOdometer => triggerType != ReminderTriggerType.date;

  bool get _hasValidTargets =>
      (targetDate != null) == _usesDate &&
      (targetOdometer != null) == _usesOdometer &&
      (targetDate == null || _isSupportedDay(_calendarDay(targetDate!))) &&
      (targetOdometer == null || _isSupportedOdometer(targetOdometer!));

  DateTime? get localTargetDate {
    final date = targetDate;
    if (date == null) return null;
    final day = _calendarDay(date);
    return DateTime(day.year, day.month, day.day);
  }

  void validate() {
    if (!_hasValidTargets) {
      throw ArgumentError(
        'Target tanggal dan odometer harus sesuai jenis pengingat.',
      );
    }

    final days = intervalDays;
    final km = intervalKm;
    final latestDay = DateTime.utc(9999, 12, 31);
    final maxDays = latestDay.difference(DateTime.utc(1)).inDays;
    if ((days != null && (!_usesDate || days <= 0 || days > maxDays)) ||
        (km != null &&
            (!_usesOdometer || km <= 0 || !_isSupportedOdometer(km))) ||
        (triggerType == ReminderTriggerType.both &&
            (days == null) != (km == null))) {
      throw ArgumentError(
        'Interval pengulangan harus positif dan sesuai jenis pengingat.',
      );
    }
  }

  /// Returns null after a one-time completion.
  ReminderSchedule? nextAfter(DateTime servicedAt, {int? serviceOdometer}) {
    validate();
    final day = _calendarDay(servicedAt);
    if (!_isSupportedDay(day)) {
      throw ArgumentError.value(
        servicedAt,
        'servicedAt',
        'Tanggal perawatan tidak valid.',
      );
    }
    if (serviceOdometer != null && !_isSupportedOdometer(serviceOdometer)) {
      throw ArgumentError.value(
        serviceOdometer,
        'serviceOdometer',
        'Odometer perawatan tidak valid.',
      );
    }

    final days = intervalDays;
    final km = intervalKm;
    if (days == null && km == null) return null;

    if (km != null &&
        (serviceOdometer == null ||
            serviceOdometer > _maxExactKilometers - km)) {
      throw ArgumentError.value(
        serviceOdometer,
        'serviceOdometer',
        'Odometer perawatan diperlukan dan target berikutnya harus valid.',
      );
    }

    // UTC is used as a calendar coordinate so DST cannot shorten a day.
    final nextDay = days == null ? null : day.add(Duration(days: days));
    final next = ReminderSchedule(
      triggerType: triggerType,
      targetDate: nextDay == null
          ? null
          : DateTime(nextDay.year, nextDay.month, nextDay.day),
      targetOdometer: km == null ? null : serviceOdometer! + km,
      intervalDays: days,
      intervalKm: km,
    );
    next.validate();
    return next;
  }
}

class ReminderEvaluation {
  const ReminderEvaluation._(
    this.reminder,
    this.status,
    this.remainingDays,
    this.remainingKilometers,
  );

  final Reminder reminder;
  final ReminderDueStatus status;
  final int? remainingDays;
  final int? remainingKilometers;

  factory ReminderEvaluation.calculate(
    Reminder reminder,
    Vehicle vehicle, {
    required DateTime today,
  }) {
    if (reminder.vehicleId != vehicle.id) {
      throw ArgumentError(
        'Pengingat dan kendaraan harus memiliki ID kendaraan yang sama.',
      );
    }
    final schedule = ReminderSchedule.fromReminder(reminder);
    final date = schedule.targetDate;
    final odometer = schedule.targetOdometer;
    final days = date == null
        ? null
        : _calendarDay(date).difference(_calendarDay(today)).inDays;
    final km = odometer == null ? null : odometer - vehicle.currentOdometer;

    final status = switch (reminder.status) {
      ReminderStatus.completed => ReminderDueStatus.completed,
      ReminderStatus.snoozed => ReminderDueStatus.disabled,
      ReminderStatus.active when vehicle.isArchived =>
        ReminderDueStatus.suspended,
      ReminderStatus.active when !schedule._hasValidTargets =>
        ReminderDueStatus.unscheduled,
      ReminderStatus.active => _mostUrgent(days, km),
    };
    return ReminderEvaluation._(reminder, status, days, km);
  }

  /// Ranks urgency first and breaks ties by reminder ID across trigger types.
  static int comparePriority(ReminderEvaluation a, ReminderEvaluation b) {
    final priority = a.status.priority.compareTo(b.status.priority);
    return priority != 0 ? priority : a.reminder.id.compareTo(b.reminder.id);
  }

  static ReminderDueStatus _mostUrgent(int? days, int? km) {
    if ((days != null && days < 0) || (km != null && km < 0)) {
      return ReminderDueStatus.overdue;
    }
    if (days == 0 || km == 0) return ReminderDueStatus.due;
    if ((days != null && days <= reminderDueSoonDays) ||
        (km != null && km <= reminderDueSoonKilometers)) {
      return ReminderDueStatus.dueSoon;
    }
    return ReminderDueStatus.upcoming;
  }
}

DateTime _calendarDay(DateTime value) {
  final local = value.toLocal();
  return DateTime.utc(local.year, local.month, local.day);
}

bool _isSupportedDay(DateTime day) => day.year >= 1 && day.year <= 9999;
bool _isSupportedOdometer(int value) =>
    value >= 0 && value <= _maxExactKilometers;
