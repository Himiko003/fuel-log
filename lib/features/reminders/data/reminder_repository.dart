import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/tables/reminders_table.dart';
import '../../../core/database/tables/service_logs_table.dart';
import '../../garage/data/vehicle_repository.dart';
import '../../service_log/data/service_log_repository.dart';
import '../domain/reminder_schedule.dart';

typedef ReminderWithVehicle = ({Reminder reminder, Vehicle vehicle});

class ReminderRepository {
  ReminderRepository(this._db)
    : _vehicles = VehicleRepository(_db),
      _serviceLogs = ServiceLogRepository(_db);

  final AppDatabase _db;
  final VehicleRepository _vehicles;
  final ServiceLogRepository _serviceLogs;

  Future<Reminder?> getReminderById({
    required int vehicleId,
    required int id,
  }) =>
      (_db.select(_db.reminders)
            ..where((r) => r.vehicleId.equals(vehicleId) & r.id.equals(id)))
          .getSingleOrNull();

  Stream<ReminderWithVehicle?> watchReminderById({
    required int vehicleId,
    required int id,
  }) => _watch(vehicleId, id: id).map((rows) => rows.singleOrNull);

  Stream<List<ReminderWithVehicle>> watchRemindersByVehicle(int vehicleId) =>
      _watch(vehicleId);

  Stream<List<ReminderWithVehicle>> _watch(int vehicleId, {int? id}) {
    final reminders = _db.reminders;
    final vehicles = _db.vehicles;
    return (_db.select(reminders).join([
            innerJoin(vehicles, vehicles.id.equalsExp(reminders.vehicleId)),
          ])
          ..where(
            reminders.vehicleId.equals(vehicleId) &
                (id == null ? const Constant(true) : reminders.id.equals(id)),
          )
          ..orderBy([OrderingTerm.asc(reminders.id)]))
        .watch()
        .map(
          (rows) => [
            for (final row in rows)
              (
                reminder: row.readTable(reminders),
                vehicle: row.readTable(vehicles),
              ),
          ],
        );
  }

  Future<int> createReminder({
    required int vehicleId,
    required String title,
    required ReminderSchedule schedule,
    String? notes,
    bool notificationsEnabled = true,
  }) async {
    final fields = _fields(title, schedule, notes, notificationsEnabled);
    return _db.transaction(() async {
      await _requireAvailableVehicle(vehicleId);
      return _db
          .into(_db.reminders)
          .insert(fields.copyWith(vehicleId: Value(vehicleId)));
    });
  }

  Future<bool> updateReminder({
    required int vehicleId,
    required int id,
    required String title,
    required ReminderSchedule schedule,
    String? notes,
    required bool notificationsEnabled,
    Reminder? expected,
  }) async {
    final fields = _fields(title, schedule, notes, notificationsEnabled);
    return _db.transaction(() async {
      final existing = await getReminderById(vehicleId: vehicleId, id: id);
      if (existing == null || (expected != null && existing != expected)) {
        return false;
      }
      await _requireAvailableVehicle(vehicleId);
      if (existing.status == ReminderStatus.completed) return false;
      return _write(vehicleId, id, fields);
    });
  }

  Future<bool> enableReminder({required int vehicleId, required int id}) =>
      _setStatus(vehicleId, id, ReminderStatus.active);

  Future<bool> disableReminder({required int vehicleId, required int id}) =>
      _setStatus(vehicleId, id, ReminderStatus.snoozed);

  Future<bool> _setStatus(int vehicleId, int id, ReminderStatus status) =>
      _db.transaction(() async {
        final existing = await getReminderById(vehicleId: vehicleId, id: id);
        if (existing == null) return false;
        await _requireAvailableVehicle(vehicleId);
        if (existing.status == ReminderStatus.completed) return false;
        if (existing.status == status) return true;
        if (status == ReminderStatus.active) {
          ReminderSchedule.fromReminder(existing).validate();
        }
        return _write(vehicleId, id, RemindersCompanion(status: Value(status)));
      });

  /// Saves the service and completes its explicit reminder in one transaction.
  Future<void> recordServiceAndComplete({
    required Reminder expected,
    required DateTime loggedAt,
    required int odometer,
    required ServiceCategory category,
    required String title,
    required double totalCost,
    String? workshopName,
    String? notes,
  }) => _db.transaction(() async {
    final serviceId = await _serviceLogs.createServiceLog(
      vehicleId: expected.vehicleId,
      loggedAt: loggedAt,
      odometer: odometer,
      category: category,
      title: title,
      totalCost: totalCost,
      workshopName: workshopName,
      notes: notes,
    );
    if (!await completeReminder(expected: expected, serviceLogId: serviceId)) {
      throw ArgumentError(
        'Pengingat sudah berubah atau selesai. Buka kembali detailnya.',
      );
    }
  });

  /// Completes the current schedule represented by [expected]. Use a fresh row
  /// from the repository when intentionally completing a later cycle.
  /// An existing service log may supply the actual date and odometer.
  Future<bool> completeReminder({
    required Reminder expected,
    DateTime? servicedAt,
    int? serviceOdometer,
    int? serviceLogId,
  }) => _db.transaction(() async {
    final vehicleId = expected.vehicleId;
    final id = expected.id;
    final existing = await getReminderById(vehicleId: vehicleId, id: id);
    if (existing == null ||
        existing != expected ||
        existing.status != ReminderStatus.active) {
      return false;
    }
    await _requireAvailableVehicle(vehicleId);

    if (serviceLogId != null) {
      if (servicedAt != null || serviceOdometer != null) {
        throw ArgumentError(
          'Pilih catatan servis atau masukkan data perawatan manual.',
        );
      }
      final service = await _serviceLogs.getServiceLogById(
        id: serviceLogId,
        vehicleId: vehicleId,
      );
      if (service == null) return false;
      servicedAt = service.loggedAt;
      serviceOdometer = service.odometer;
    }
    final actualDate = servicedAt;
    if (actualDate == null) {
      throw ArgumentError('Tanggal perawatan diperlukan.');
    }
    // The v2 date-time mapper persists whole epoch seconds.
    final completion = DateTime.fromMillisecondsSinceEpoch(
      (actualDate.millisecondsSinceEpoch ~/ 1000) * 1000,
    );
    final previous = existing.completedAt;
    if (previous != null && !completion.isAfter(previous)) return false;

    final next = ReminderSchedule.fromReminder(existing)
        .nextAfter(actualDate, serviceOdometer: serviceOdometer);
    return _write(
      vehicleId,
      id,
      RemindersCompanion(
        completedAt: Value(completion),
        status: Value(
          next == null ? ReminderStatus.completed : ReminderStatus.active,
        ),
        targetDate: next == null
            ? const Value.absent()
            : Value(next.localTargetDate),
        targetOdometer: next == null
            ? const Value.absent()
            : Value(next.targetOdometer),
      ),
    );
  });

  /// Removes only the owned reminder. Archived vehicle history stays read-only.
  Future<bool> deleteReminder({required int vehicleId, required int id}) =>
      _db.transaction(() async {
        if (await getReminderById(vehicleId: vehicleId, id: id) == null) {
          return false;
        }
        await _requireAvailableVehicle(vehicleId);
        return await (_db.delete(_db.reminders)..where(
                  (r) => r.vehicleId.equals(vehicleId) & r.id.equals(id),
                ))
                .go() >
            0;
      });

  Future<void> _requireAvailableVehicle(int vehicleId) async {
    final vehicle = vehicleId > 0
        ? await _vehicles.getVehicleById(vehicleId)
        : null;
    if (vehicle == null || vehicle.isArchived) {
      throw ArgumentError.value(
        vehicleId,
        'vehicleId',
        'Kendaraan tidak tersedia.',
      );
    }
  }

  Future<bool> _write(int vehicleId, int id, RemindersCompanion fields) async =>
      await (_db.update(_db.reminders)
            ..where((r) => r.vehicleId.equals(vehicleId) & r.id.equals(id)))
          .write(fields.copyWith(updatedAt: Value(DateTime.now()))) >
      0;

  RemindersCompanion _fields(
    String title,
    ReminderSchedule schedule,
    String? notes,
    bool notificationsEnabled,
  ) {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty || cleanTitle.runes.length > 120) {
      throw ArgumentError.value(
        title,
        'title',
        'Nama pengingat harus berisi 1–120 karakter.',
      );
    }
    schedule.validate();
    final cleanNotes = notes?.trim();
    return RemindersCompanion(
      title: Value(cleanTitle),
      triggerType: Value(schedule.triggerType),
      targetDate: Value(schedule.localTargetDate),
      targetOdometer: Value(schedule.targetOdometer),
      intervalDays: Value(schedule.intervalDays),
      intervalKm: Value(schedule.intervalKm),
      notes: Value(cleanNotes == '' ? null : cleanNotes),
      notificationsEnabled: Value(notificationsEnabled),
    );
  }
}
