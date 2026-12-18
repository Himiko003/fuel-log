import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/database_provider.dart';
import '../../../garage/presentation/providers/vehicle_providers.dart';
import '../../data/reminder_repository.dart';
import '../../domain/reminder_schedule.dart';

final reminderRepositoryProvider = Provider<ReminderRepository>((ref) {
  return ReminderRepository(ref.watch(appDatabaseProvider));
});

/// Reads the current local date on every evaluation. On app resume or a
/// calendar-day change without a database update, invalidate the evaluation
/// families [remindersByVehicleProvider] and [reminderDetailProvider].
final reminderClockProvider = Provider<DateTime Function()>((ref) {
  return DateTime.now;
});

final reminderRowsProvider = StreamProvider.autoDispose
    .family<List<ReminderWithVehicle>, int>((ref, vehicleId) {
      return ref
          .watch(reminderRepositoryProvider)
          .watchRemindersByVehicle(vehicleId);
    });

final remindersByVehicleProvider = Provider.autoDispose
    .family<AsyncValue<List<ReminderEvaluation>>, int>((ref, vehicleId) {
      final today = ref.watch(reminderClockProvider)();
      return ref
          .watch(reminderRowsProvider(vehicleId))
          .whenData(
            (rows) => [
              for (final row in rows)
                ReminderEvaluation.calculate(
                  row.reminder,
                  row.vehicle,
                  today: today,
                ),
            ],
          );
    });

typedef ReminderIdentity = ({int vehicleId, int id});

final reminderRowProvider = StreamProvider.autoDispose
    .family<ReminderWithVehicle?, ReminderIdentity>((ref, identity) {
      return ref
          .watch(reminderRepositoryProvider)
          .watchReminderById(vehicleId: identity.vehicleId, id: identity.id);
    });

final reminderDetailProvider = Provider.autoDispose
    .family<AsyncValue<ReminderEvaluation?>, ReminderIdentity>((ref, identity) {
      final today = ref.watch(reminderClockProvider)();
      return ref
          .watch(reminderRowProvider(identity))
          .whenData(
            (row) => row == null
                ? null
                : ReminderEvaluation.calculate(
                    row.reminder,
                    row.vehicle,
                    today: today,
                  ),
          );
    });

final activeVehicleRemindersProvider =
    Provider.autoDispose<AsyncValue<List<ReminderEvaluation>>>((ref) {
      final vehicles = ref.watch(vehiclesStreamProvider);
      if (vehicles.hasError) {
        return AsyncError(vehicles.error!, vehicles.stackTrace!);
      }
      final active = ref.watch(activeVehicleProvider);
      if (active != null) {
        return ref.watch(remindersByVehicleProvider(active.id));
      }
      if (vehicles.isLoading) return const AsyncLoading();
      return const AsyncData([]);
    });

final upcomingRemindersProvider =
    Provider.autoDispose<AsyncValue<List<ReminderEvaluation>>>((ref) {
      return ref
          .watch(activeVehicleRemindersProvider)
          .whenData(
            (reminders) => [
              for (final entry in reminders)
                if (entry.status == ReminderDueStatus.upcoming ||
                    entry.status == ReminderDueStatus.dueSoon)
                  entry,
            ],
          );
    });

final dueRemindersProvider =
    Provider.autoDispose<AsyncValue<List<ReminderEvaluation>>>((ref) {
      return ref
          .watch(activeVehicleRemindersProvider)
          .whenData(
            (reminders) => [
              for (final entry in reminders)
                if (entry.status == ReminderDueStatus.due ||
                    entry.status == ReminderDueStatus.overdue)
                  entry,
            ],
          );
    });
