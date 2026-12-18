import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../reminders/domain/reminder_schedule.dart';
import '../../../reminders/presentation/providers/reminder_providers.dart';
import '../../../reminders/presentation/reminder_widgets.dart';

class UpcomingMaintenanceCard extends ConsumerWidget {
  const UpcomingMaintenanceCard({super.key, required this.vehicleId});
  final int vehicleId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = remindersByVehicleProvider(vehicleId);
    return reminderState(
      ref.watch(provider),
      retry: () => ref.invalidate(reminderRowsProvider(vehicleId)),
      data: (items) {
        final scheduled =
            items.where((entry) => entry.status.isScheduled).toList()
              ..sort(ReminderEvaluation.comparePriority);
        final next = scheduled.firstOrNull;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (next == null)
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Belum ada pengingat perawatan aktif'),
                    TextButton.icon(
                      onPressed: () =>
                          context.push(AppRoutes.reminderAdd(vehicleId)),
                      icon: const Icon(LucideIcons.plus),
                      label: const Text('Tambah pengingat'),
                    ),
                  ],
                ),
              )
            else
              ReminderCard(
                entry: next,
                onOpen: () => context.push(
                  AppRoutes.reminderDetail(vehicleId, next.reminder.id),
                ),
              ),
            TextButton(
              onPressed: () => context.push(AppRoutes.reminders(vehicleId)),
              child: const Text('Lihat semua pengingat'),
            ),
          ],
        );
      },
    );
  }
}
