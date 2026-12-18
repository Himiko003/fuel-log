import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/database/tables/reminders_table.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_card.dart';
import '../domain/reminder_schedule.dart';
import 'providers/reminder_providers.dart';
import 'reminder_widgets.dart';

class ReminderScreen extends ConsumerWidget {
  const ReminderScreen({super.key, required this.vehicleId});
  final int? vehicleId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Pengingat Perawatan')),
    body: ReminderScope(
      vehicleId: vehicleId,
      builder: (vehicle) {
        final provider = remindersByVehicleProvider(vehicle.id);
        return reminderState(
          ref.watch(provider),
          retry: () => ref.invalidate(reminderRowsProvider(vehicle.id)),
          data: (items) {
            final sorted = items.toList()
              ..sort(ReminderEvaluation.comparePriority);
            final attention = sorted
                .where((entry) => entry.status.needsAttention)
                .toList();
            final upcoming = sorted.where(
              (entry) => entry.status == ReminderDueStatus.upcoming,
            );
            final other = sorted.where((entry) => !entry.status.isScheduled);
            final overdue = attention
                .where((entry) => entry.status == ReminderDueStatus.overdue)
                .length;
            return ReminderBody(
              children: [
                ReminderVehicleCard(vehicle: vehicle),
                if (!vehicle.isArchived)
                  FilledButton.icon(
                    onPressed: () =>
                        context.push(AppRoutes.reminderAdd(vehicle.id)),
                    icon: const Icon(LucideIcons.plus),
                    label: const Text('Tambah pengingat'),
                  ),
                if (items.isEmpty)
                  const AppCard(
                    child: Text('Belum ada pengingat untuk kendaraan ini.'),
                  )
                else ...[
                  AppCard(
                    child: Wrap(
                      spacing: AppSpacing.lg,
                      runSpacing: AppSpacing.sm,
                      children: [
                        Text('${upcoming.length} mendatang'),
                        Text(
                          '${attention.length - overdue} dekat atau jatuh tempo',
                        ),
                        Text('$overdue terlambat'),
                      ],
                    ),
                  ),
                  for (final (title, entries) in [
                    ('Perlu perhatian', attention),
                    ('Mendatang', upcoming),
                    ('Pengingat lainnya', other),
                  ])
                    if (entries.isNotEmpty) ...[
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      for (final entry in entries)
                        ReminderCard(
                          key: ValueKey(entry.reminder.id),
                          entry: entry,
                          onOpen: () => context.push(
                            AppRoutes.reminderDetail(
                              vehicle.id,
                              entry.reminder.id,
                            ),
                          ),
                        ),
                    ],
                ],
              ],
            );
          },
        );
      },
    ),
  );
}

class ReminderDetailScreen extends ConsumerStatefulWidget {
  const ReminderDetailScreen({
    super.key,
    required this.vehicleId,
    required this.reminderId,
  });
  final int? vehicleId;
  final int? reminderId;

  @override
  ConsumerState<ReminderDetailScreen> createState() =>
      _ReminderDetailScreenState();
}

class _ReminderDetailScreenState extends ConsumerState<ReminderDetailScreen> {
  bool _busy = false;
  String? _error;

  Future<void> _run(
    Future<bool> Function() action, {
    bool close = false,
  }) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (!await action()) {
        if (mounted) {
          setState(
            () => _error = 'Pengingat berubah atau sudah tidak tersedia.',
          );
        }
      } else if (close && mounted) {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(AppRoutes.reminders(widget.vehicleId!));
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Perubahan gagal disimpan. Coba lagi.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Detail Pengingat')),
    body: ReminderScope(
      vehicleId: widget.vehicleId,
      builder: (vehicle) {
        final id = widget.reminderId;
        if (id == null || id <= 0) {
          return const Center(child: Text('Alamat pengingat tidak valid.'));
        }
        final provider = reminderDetailProvider((
          vehicleId: vehicle.id,
          id: id,
        ));
        return reminderState(
          ref.watch(provider),
          retry: () => ref.invalidate(
            reminderRowProvider((vehicleId: vehicle.id, id: id)),
          ),
          data: (entry) {
            if (entry == null) {
              return const Center(child: Text('Pengingat tidak ditemukan.'));
            }
            final record = entry.reminder;
            final complete = record.status == ReminderStatus.completed;
            final active = record.status == ReminderStatus.active;
            final repo = ref.read(reminderRepositoryProvider);
            return ReminderBody(
              children: [
                ReminderVehicleCard(vehicle: vehicle),
                ReminderCard(entry: entry),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pengulangan',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if (record.intervalDays == null &&
                          record.intervalKm == null)
                        const Text('Sekali saja'),
                      if (record.intervalDays case final days?)
                        Text(
                          'Setiap ${AppFormatters.formatInteger(days)} hari',
                        ),
                      if (record.intervalKm case final km?)
                        Text('Setiap ${AppFormatters.formatOdometer(km)}'),
                      if (record.completedAt case final date?)
                        Text(
                          'Terakhir selesai · ${AppFormatters.formatDate(date)}',
                        ),
                      if (record.notes case final notes?) Text(notes),
                    ],
                  ),
                ),
                if (_error case final error?)
                  Semantics(liveRegion: true, child: Text(error)),
                if (_busy) const LinearProgressIndicator(),
                if (!vehicle.isArchived) ...[
                  if (!complete) ...[
                    if (active && entry.status.isScheduled)
                      FilledButton(
                        onPressed: _busy
                            ? null
                            : () => context.push(
                                AppRoutes.reminderComplete(vehicle.id, id),
                                extra: record,
                              ),
                        child: const Text('Catat perawatan'),
                      ),
                    OutlinedButton(
                      onPressed: _busy
                          ? null
                          : () => context.push(
                              AppRoutes.reminderEdit(vehicle.id, id),
                            ),
                      child: const Text('Edit pengingat'),
                    ),
                    OutlinedButton(
                      onPressed: _busy
                          ? null
                          : () => _run(
                              () => active
                                  ? repo.disableReminder(
                                      vehicleId: vehicle.id,
                                      id: id,
                                    )
                                  : repo.enableReminder(
                                      vehicleId: vehicle.id,
                                      id: id,
                                    ),
                            ),
                      child: Text(active ? 'Nonaktifkan' : 'Aktifkan'),
                    ),
                  ],
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.error,
                    ),
                    onPressed: _busy
                        ? null
                        : () async {
                            final confirmed = await showDialog<bool>(
                              context: context,
                              builder: (dialog) => AlertDialog(
                                title: const Text('Hapus pengingat?'),
                                content: Text(
                                  'Pengingat ${record.title} akan dihapus. Catatan servis tetap tersimpan.',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(dialog, false),
                                    child: const Text('Batal'),
                                  ),
                                  FilledButton(
                                    onPressed: () =>
                                        Navigator.pop(dialog, true),
                                    child: const Text('Hapus'),
                                  ),
                                ],
                              ),
                            );
                            if (confirmed == true && mounted) {
                              await _run(
                                () => repo.deleteReminder(
                                  vehicleId: vehicle.id,
                                  id: id,
                                ),
                                close: true,
                              );
                            }
                          },
                    child: const Text('Hapus pengingat'),
                  ),
                ],
              ],
            );
          },
        );
      },
    ),
  );
}
