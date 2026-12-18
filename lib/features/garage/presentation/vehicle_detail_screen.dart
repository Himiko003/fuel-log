import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/tables/vehicles_table.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/section_header.dart';
import '../../activity/domain/activity_item.dart';
import '../../activity/presentation/providers/activity_providers.dart';
import '../../activity/presentation/widgets/activity_transaction_card.dart';
import '../../dashboard/presentation/widgets/vehicle_silhouette.dart';
import '../../insights/domain/analytics_aggregator.dart';
import '../../insights/domain/analytics_period.dart';
import '../../insights/presentation/providers/analytics_providers.dart';
import '../../onboarding/presentation/vehicle_setup_screen.dart';
import 'providers/vehicle_providers.dart';

final _history = StreamProvider.autoDispose.family<List<ActivityItem>, int>(
  (ref, id) =>
      ref.watch(activityRepositoryProvider).watchActivitiesByVehicle(id),
);

final _statistics = StreamProvider.autoDispose
    .family<AnalyticsReport, ({int id, int initial})>(
      (ref, vehicle) => ref
          .watch(analyticsRepositoryProvider)
          .watchAnalytics(
            vehicleId: vehicle.id,
            initialOdometer: vehicle.initial,
            period: const AnalyticsPeriod(AnalyticsPreset.allDates),
            reference: ref.watch(analyticsReferenceDateProvider),
          ),
    );

class VehicleDetailScreen extends ConsumerWidget {
  const VehicleDetailScreen({super.key, required this.vehicleId});
  final int? vehicleId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeId = ref.watch(activeVehicleProvider)?.id;
    return _VehicleRoute(
      vehicleId: vehicleId,
      title: 'Detail kendaraan',
      builder: (vehicle) {
        final active = activeId == vehicle.id;
        final metadata = [vehicle.brand, vehicle.model]
            .whereType<String>()
            .map((part) => part.trim())
            .where((part) => part.isNotEmpty)
            .join(' ');
        final type = switch (vehicle.type) {
          VehicleType.car => 'Mobil',
          VehicleType.motorcycle => 'Motor',
          VehicleType.other => 'Lainnya',
        };

        return _VehicleScaffold(
          title: 'Detail kendaraan',
          children: [
            AppCard(
              backgroundColor: AppColors.deepForest,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          vehicle.isArchived
                              ? 'Diarsipkan'
                              : active
                              ? 'Kendaraan aktif'
                              : 'Tersedia',
                          style: const TextStyle(color: AppColors.mint),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          vehicle.name,
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(color: AppColors.darkTextPrimary),
                        ),
                        if (metadata.isNotEmpty)
                          Text(
                            metadata,
                            style: const TextStyle(color: AppColors.mint),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  VehicleSilhouette(type: vehicle.type, size: 64),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            AppCard(
              child: _Facts(
                facts: [
                  ('Jenis kendaraan', type),
                  if (vehicle.plateNumber case final plate?
                      when plate.trim().isNotEmpty)
                    ('Nomor polisi', plate),
                  if (vehicle.fuelType.trim().isNotEmpty)
                    ('Jenis BBM', vehicle.fuelType),
                  if (vehicle.tankCapacity case final capacity?)
                    ('Kapasitas tangki', AppFormatters.formatVolume(capacity)),
                  (
                    'Odometer awal',
                    AppFormatters.formatOdometer(vehicle.initialOdometer),
                  ),
                  (
                    'Odometer saat ini',
                    AppFormatters.formatOdometer(vehicle.currentOdometer),
                  ),
                  (
                    'Tanggal registrasi',
                    AppFormatters.formatDate(vehicle.createdAt),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            const SectionHeader(title: 'Sepanjang riwayat'),
            const SizedBox(height: AppSpacing.sm),
            _VehicleStatistics(vehicle: vehicle),
            const SizedBox(height: AppSpacing.lg),
            OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: () =>
                  context.push(AppRoutes.vehicleHistory(vehicle.id)),
              child: const Text('Riwayat transaksi'),
            ),
            if (!vehicle.isArchived) ...[
              const SizedBox(height: AppSpacing.sm),
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: () =>
                    context.push(AppRoutes.vehicleEdit(vehicle.id)),
                child: const Text('Edit kendaraan'),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            VehicleLifecycleButton(vehicle: vehicle),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: () => context.push(AppRoutes.reminders(vehicle.id)),
              child: const Text('Pengingat Perawatan'),
            ),
          ],
        );
      },
    );
  }
}

class VehicleEditScreen extends StatelessWidget {
  const VehicleEditScreen({super.key, required this.vehicleId});
  final int? vehicleId;

  @override
  Widget build(BuildContext context) => _VehicleRoute(
    vehicleId: vehicleId,
    title: 'Edit kendaraan',
    builder: (vehicle) => vehicle.isArchived
        ? const _VehicleScaffold(
            title: 'Edit kendaraan',
            children: [
              _Unavailable(
                title: 'Kendaraan diarsipkan',
                description: 'Pulihkan kendaraan sebelum mengeditnya.',
              ),
            ],
          )
        : VehicleSetupScreen(key: ValueKey(vehicle.id), editing: vehicle),
  );
}

class VehicleHistoryScreen extends StatelessWidget {
  const VehicleHistoryScreen({super.key, required this.vehicleId});
  final int? vehicleId;

  @override
  Widget build(BuildContext context) => _VehicleRoute(
    vehicleId: vehicleId,
    title: 'Riwayat transaksi',
    builder: (vehicle) => Consumer(
      builder: (context, ref, _) {
        final history = ref.watch(_history(vehicle.id));
        return Scaffold(
          appBar: AppBar(title: const Text('Riwayat transaksi')),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: history.when(
                  loading: () => const Center(
                    child: CircularProgressIndicator(
                      semanticsLabel: 'Memuat riwayat',
                    ),
                  ),
                  error: (_, _) => ListView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    children: [
                      _Unavailable(
                        title: 'Gagal memuat riwayat',
                        onRetry: () => ref.invalidate(_history(vehicle.id)),
                      ),
                    ],
                  ),
                  data: (items) => ListView.builder(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    itemCount: items.isEmpty ? 2 : items.length + 1,
                    itemBuilder: (_, index) {
                      if (index == 0) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.md),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                vehicle.name,
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              if (vehicle.isArchived)
                                const Text('Diarsipkan · Hanya baca'),
                            ],
                          ),
                        );
                      }
                      if (items.isEmpty) {
                        return const _Unavailable(title: 'Belum ada transaksi');
                      }
                      final item = items[index - 1];
                      return Padding(
                        key: ValueKey(item.identity.key),
                        padding: const EdgeInsets.only(bottom: AppSpacing.md),
                        child: ActivityTransactionCard(
                          item: item,
                          showDate: true,
                          onTap: vehicle.isArchived
                              ? null
                              : (identity) => context.push(
                                  AppRoutes.activityDetail(
                                    vehicle.id,
                                    identity.key,
                                  ),
                                ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

class VehicleLifecycleButton extends ConsumerStatefulWidget {
  const VehicleLifecycleButton({super.key, required this.vehicle});
  final Vehicle vehicle;

  @override
  ConsumerState<VehicleLifecycleButton> createState() =>
      _VehicleLifecycleButtonState();
}

class _VehicleLifecycleButtonState
    extends ConsumerState<VehicleLifecycleButton> {
  bool _busy = false;

  Future<void> _confirm() async {
    if (_busy) return;
    final vehicle = widget.vehicle;
    final archive = !vehicle.isArchived;
    setState(() => _busy = true);
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          icon: Icon(
            archive ? LucideIcons.archive : LucideIcons.archiveRestore,
            color: archive ? AppColors.warning : null,
          ),
          title: Text(archive ? 'Arsipkan kendaraan?' : 'Pulihkan kendaraan?'),
          content: Text(
            archive
                ? '${vehicle.name} akan keluar dari daftar kendaraan tersedia. Semua transaksi dan riwayat tetap tersimpan. Kendaraan dapat dipulihkan kapan saja.'
                : '${vehicle.name} akan kembali ke daftar kendaraan tersedia beserta riwayatnya.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(archive ? 'Arsipkan' : 'Pulihkan'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      final repository = ref.read(vehicleRepositoryProvider);
      if (archive) {
        await repository.archiveVehicle(vehicle.id);
      } else {
        await repository.restoreVehicle(vehicle.id);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              archive
                  ? 'Gagal mengarsipkan kendaraan.'
                  : 'Gagal memulihkan kendaraan.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => OutlinedButton(
    style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
    onPressed: _busy ? null : _confirm,
    child: Semantics(
      liveRegion: _busy,
      child: Text(
        widget.vehicle.isArchived
            ? (_busy ? 'Memproses pemulihan…' : 'Pulihkan kendaraan')
            : (_busy ? 'Memproses arsip…' : 'Arsipkan kendaraan'),
      ),
    ),
  );
}

class _VehicleRoute extends ConsumerWidget {
  const _VehicleRoute({
    required this.vehicleId,
    required this.title,
    required this.builder,
  });
  final int? vehicleId;
  final String title;
  final Widget Function(Vehicle) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = vehicleId;
    if (id == null || id < 1) {
      return _VehicleScaffold(
        title: title,
        children: const [_Unavailable(title: 'ID kendaraan tidak valid')],
      );
    }
    return ref
        .watch(vehicleDetailProvider(id))
        .when(
          loading: () => Scaffold(
            appBar: AppBar(title: Text(title)),
            body: const Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Memuat kendaraan',
              ),
            ),
          ),
          error: (_, _) => _VehicleScaffold(
            title: title,
            children: [
              _Unavailable(
                title: 'Gagal memuat kendaraan',
                onRetry: () => ref.invalidate(vehicleDetailProvider(id)),
              ),
            ],
          ),
          data: (vehicle) => vehicle == null
              ? _VehicleScaffold(
                  title: title,
                  children: const [
                    _Unavailable(title: 'Kendaraan tidak ditemukan'),
                  ],
                )
              : builder(vehicle),
        );
  }
}

class _VehicleScaffold extends StatelessWidget {
  const _VehicleScaffold({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: children,
          ),
        ),
      ),
    ),
  );
}

class _Unavailable extends StatelessWidget {
  const _Unavailable({
    required this.title,
    this.description = '',
    this.onRetry,
  });
  final String title;
  final String description;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => description.isEmpty && onRetry == null
      ? AppCard(child: Text(title))
      : EmptyStateView(
          icon: LucideIcons.info,
          title: title,
          description: onRetry == null ? description : 'Coba muat ulang data.',
          actionLabel: onRetry == null ? null : 'Coba lagi',
          onAction: onRetry,
        );
}

class _VehicleStatistics extends ConsumerWidget {
  const _VehicleStatistics({required this.vehicle});
  final Vehicle vehicle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = _statistics((
      id: vehicle.id,
      initial: vehicle.initialOdometer,
    ));
    return ref
        .watch(query)
        .when(
          loading: () => const Center(
            child: CircularProgressIndicator(
              semanticsLabel: 'Memuat ringkasan riwayat',
            ),
          ),
          error: (_, _) => _Unavailable(
            title: 'Gagal memuat ringkasan',
            onRetry: () => ref.invalidate(query),
          ),
          data: (report) {
            final metrics = report.summary.metrics;
            final efficiency = metrics.kmPerLiter;
            final distance = metrics.recordedDistanceKm;
            return AppCard(
              child: _Facts(
                facts: [
                  (
                    'Total pengeluaran',
                    AppFormatters.formatIdr(metrics.expenses.combinedExpense),
                  ),
                  (
                    'Jumlah transaksi',
                    AppFormatters.formatInteger(metrics.expenses.totalCount),
                  ),
                  (
                    'Efisiensi BBM',
                    efficiency == null
                        ? 'Belum tersedia'
                        : AppFormatters.formatEfficiency(efficiency),
                  ),
                  (
                    'Jarak tercatat',
                    distance == null
                        ? 'Belum tersedia'
                        : AppFormatters.formatOdometer(distance),
                  ),
                ],
              ),
            );
          },
        );
  }
}

class _Facts extends StatelessWidget {
  const _Facts({required this.facts});
  final List<(String, String)> facts;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final (index, (label, value)) in facts.indexed) ...[
        if (index > 0) const Divider(height: AppSpacing.xl),
        Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.xs,
          children: [
            Text(label, style: Theme.of(context).textTheme.bodyMedium),
            Text(
              value,
              style: AppTypography.tabular(
                Theme.of(context).textTheme.titleSmall!,
              ),
            ),
          ],
        ),
      ],
    ],
  );
}
