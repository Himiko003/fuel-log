import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/tables/reminders_table.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/status_badge.dart';
import '../../garage/presentation/providers/vehicle_providers.dart';
import '../domain/reminder_schedule.dart';

extension ReminderTriggerLabel on ReminderTriggerType {
  String get label => switch (this) {
    ReminderTriggerType.date => 'Tanggal',
    ReminderTriggerType.odometer => 'Kilometer',
    ReminderTriggerType.both => 'Tanggal dan kilometer',
  };
}

class ReminderScope extends ConsumerWidget {
  const ReminderScope({
    super.key,
    required this.vehicleId,
    required this.builder,
  });
  final int? vehicleId;
  final Widget Function(Vehicle) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = vehicleId;
    if (id == null || id <= 0) {
      return const Center(child: Text('Alamat pengingat tidak valid.'));
    }
    return reminderState(
      ref.watch(vehicleDetailProvider(id)),
      retry: () => ref.invalidate(vehicleDetailProvider(id)),
      data: (vehicle) => vehicle == null
          ? const Center(child: Text('Kendaraan tidak ditemukan.'))
          : builder(vehicle),
    );
  }
}

Widget reminderState<T>(
  AsyncValue<T> value, {
  required VoidCallback retry,
  required Widget Function(T) data,
}) => value.when(
  loading: () => const Center(child: CircularProgressIndicator()),
  error: (_, _) => Center(
    child: TextButton(
      onPressed: retry,
      child: const Text('Gagal memuat. Coba lagi'),
    ),
  ),
  data: data,
);

class ReminderBody extends StatelessWidget {
  const ReminderBody({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 680),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(AppSpacing.lg),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          for (final child in children)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: child,
            ),
        ],
      ),
    ),
  );
}

class ReminderVehicleCard extends StatelessWidget {
  const ReminderVehicleCard({super.key, required this.vehicle});
  final Vehicle vehicle;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(vehicle.name, style: Theme.of(context).textTheme.titleLarge),
        Text(
          'Odometer saat ini · ${AppFormatters.formatOdometer(vehicle.currentOdometer)}',
          style: AppTypography.tabular(Theme.of(context).textTheme.bodyMedium!),
        ),
        if (vehicle.isArchived)
          const Text(
            'Kendaraan diarsipkan. Pulihkan kendaraan untuk mengelola pengingat.',
          ),
      ],
    ),
  );
}

class ReminderCard extends StatelessWidget {
  const ReminderCard({super.key, required this.entry, this.onOpen});
  final ReminderEvaluation entry;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final record = entry.reminder;
    final (label, tone) = switch (entry.status) {
      ReminderDueStatus.upcoming => ('Mendatang', StatusBadgeTone.success),
      ReminderDueStatus.dueSoon => (
        'Mendekati jatuh tempo',
        StatusBadgeTone.warning,
      ),
      ReminderDueStatus.due => ('Jatuh tempo', StatusBadgeTone.warning),
      ReminderDueStatus.overdue => ('Terlambat', StatusBadgeTone.error),
      ReminderDueStatus.unscheduled => (
        'Jadwal belum lengkap',
        StatusBadgeTone.neutral,
      ),
      ReminderDueStatus.completed => ('Selesai', StatusBadgeTone.neutral),
      ReminderDueStatus.disabled => ('Nonaktif', StatusBadgeTone.neutral),
      ReminderDueStatus.suspended => ('Ditangguhkan', StatusBadgeTone.neutral),
    };
    final day = record.targetDate;
    final km = record.targetOdometer;
    final daysLeft = entry.remainingDays;
    final kmLeft = entry.remainingKilometers;
    final showRemaining = entry.status.isScheduled;
    final metricsStyle = AppTypography.tabular(
      Theme.of(context).textTheme.bodyMedium!,
    );
    return AppCard(
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.wrench, size: 20),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  record.title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (onOpen != null)
                const Icon(LucideIcons.chevronRight, size: 20),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          StatusBadge(label: label, tone: tone),
          const SizedBox(height: AppSpacing.sm),
          Text(record.triggerType.label),
          if (day != null)
            Text(
              '${AppFormatters.formatDate(day)}${showRemaining && daysLeft != null ? ' · ${_remaining(daysLeft, (value) => '${AppFormatters.formatInteger(value)} hari', 'Hari ini')}' : ''}',
              style: metricsStyle,
            ),
          if (km != null)
            Text(
              '${AppFormatters.formatOdometer(km)}${showRemaining && kmLeft != null ? ' · ${_remaining(kmLeft, AppFormatters.formatOdometer, 'Target tercapai')}' : ''}',
              style: metricsStyle,
            ),
        ],
      ),
    );
  }

  String _remaining(int value, String Function(int) format, String zero) =>
      value == 0
      ? zero
      : value < 0
      ? 'Lewat ${format(-value)}'
      : 'Sisa ${format(value)}';
}
