import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/database/tables/vehicles_table.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../dashboard/presentation/widgets/vehicle_silhouette.dart';
import '../../garage/presentation/providers/vehicle_providers.dart';
import '../domain/activity_item.dart';
import 'providers/activity_providers.dart';

/// Displays full details of a single [FuelActivityItem] or [ServiceActivityItem]
/// resolved strictly by `(vehicleId, ActivityIdentity)`.
class TransactionDetailScreen extends ConsumerStatefulWidget {
  const TransactionDetailScreen({
    super.key,
    required this.vehicleId,
    required this.identity,
  });

  final int? vehicleId;
  final ActivityIdentity? identity;

  @override
  ConsumerState<TransactionDetailScreen> createState() =>
      _TransactionDetailScreenState();
}

class _TransactionDetailScreenState
    extends ConsumerState<TransactionDetailScreen> {
  bool _isDeleting = false;

  void _leave([bool? deleted]) {
    if (context.canPop()) {
      context.pop(deleted);
    } else {
      context.go(AppRoutes.activity);
    }
  }

  String _vehicleTypeLabel(VehicleType type) {
    return switch (type) {
      VehicleType.motorcycle => 'Motor',
      VehicleType.car => 'Mobil',
      VehicleType.other => 'Lainnya',
    };
  }

  Future<void> _confirmAndDelete({
    required int vehicleId,
    required ActivityItem item,
  }) async {
    if (_isDeleting) return;

    final title = switch (item) {
      FuelActivityItem(:final fuelType) =>
        (fuelType != null && fuelType.trim().isNotEmpty)
            ? 'Isi BBM ${fuelType.trim()}'
            : 'Pengisian BBM',
      ServiceActivityItem(:final title) => title,
    };

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus transaksi?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Transaksi ini akan dihapus secara permanen. Ringkasan pengeluaran, odometer, dan statistik terkait akan dihitung ulang.',
            ),
            const SizedBox(height: AppSpacing.md),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: Theme.of(dialogContext)
                    .colorScheme
                    .surfaceContainerHighest,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(dialogContext).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${AppFormatters.formatCurrencyCompact(item.totalCost)} · ${AppFormatters.formatDate(item.loggedAt)}',
                    style: AppTypography.tabular(
                      Theme.of(dialogContext).textTheme.bodySmall!,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Colors.white,
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted || _isDeleting) return;

    setState(() => _isDeleting = true);
    try {
      final vehicle = await ref
          .read(vehicleRepositoryProvider)
          .getVehicleById(vehicleId);
      if (!mounted) return;
      if (vehicle == null || vehicle.isArchived) {
        setState(() => _isDeleting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Kendaraan tidak tersedia untuk mengubah transaksi.'),
          ),
        );
        return;
      }
      final deleted = await ref
          .read(activityRepositoryProvider)
          .deleteActivityByIdentity(
            vehicleId: vehicleId,
            identity: item.identity,
          );
      if (!mounted) return;
      if (!deleted) {
        setState(() => _isDeleting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Transaksi tidak ditemukan atau sudah dihapus.'),
          ),
        );
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Transaksi berhasil dihapus.')),
      );
      _leave(true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isDeleting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gagal menghapus transaksi. Silakan coba lagi.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final vehicleId = widget.vehicleId;
    final identity = widget.identity;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: _isDeleting ? null : _leave,
          icon: const Icon(LucideIcons.arrowLeft),
          tooltip: 'Kembali',
        ),
        title: const Text('Detail Transaksi'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: (vehicleId == null || vehicleId <= 0 || identity == null)
                ? Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: EmptyStateView(
                      icon: LucideIcons.circleAlert,
                      title: 'Tautan transaksi tidak valid',
                      description: 'Identitas transaksi tidak valid atau tidak dikenali.',
                      actionLabel: 'Kembali',
                      onAction: _leave,
                    ),
                  )
                : _buildContent(context, vehicleId, identity),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    int vehicleId,
    ActivityIdentity identity,
  ) {
    final detailKey = (vehicleId: vehicleId, identity: identity);
    final vehicleAsync = ref.watch(vehicleDetailProvider(vehicleId));
    final detailAsync = ref.watch(activityDetailProvider(detailKey));

    if (vehicleAsync.isLoading || detailAsync.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (vehicleAsync.hasError || detailAsync.hasError) {
      return Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: EmptyStateView(
          icon: LucideIcons.circleAlert,
          title: 'Gagal memuat detail transaksi',
          description: 'Terjadi kesalahan saat membaca data transaksi.',
          actionLabel: 'Coba Lagi',
          onAction: () {
            ref.invalidate(vehicleDetailProvider(vehicleId));
            ref.invalidate(activityDetailProvider(detailKey));
          },
        ),
      );
    }

    final vehicle = vehicleAsync.value;
    if (vehicle == null || vehicle.isArchived) {
      return Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: EmptyStateView(
          icon: LucideIcons.car,
          title: 'Kendaraan tidak ditemukan',
          description: 'Kendaraan untuk transaksi ini sudah dihapus atau tidak tersedia.',
          actionLabel: 'Kembali',
          onAction: _leave,
        ),
      );
    }

    final item = detailAsync.value;
    if (item == null) {
      if (_isDeleting) {
        return const Center(child: CircularProgressIndicator());
      }
      return Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: EmptyStateView(
          icon: LucideIcons.fileX,
          title: 'Transaksi tidak ditemukan',
          description: 'Transaksi ini mungkin sudah dihapus atau bukan milik kendaraan ini.',
          actionLabel: 'Kembali',
          onAction: _leave,
        ),
      );
    }

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isFuel = item is FuelActivityItem;
    final accentColor = isFuel ? AppColors.primary : AppColors.warning;
    final iconBg = isFuel
        ? (isDark
              ? AppColors.primary.withValues(alpha: 0.16)
              : AppColors.mint.withValues(alpha: 0.75))
        : AppColors.warning.withValues(alpha: isDark ? 0.16 : 0.14);

    final heroCategory = switch (item) {
      FuelActivityItem() => 'Pengisian BBM',
      ServiceActivityItem(:final categoryLabel) => categoryLabel,
    };

    final heroTitle = switch (item) {
      FuelActivityItem(:final fuelType) =>
        (fuelType != null && fuelType.trim().isNotEmpty)
            ? fuelType.trim()
            : 'Pengisian BBM',
      ServiceActivityItem(:final title) => title,
    };

    final brandModel = [
      if (vehicle.brand != null && vehicle.brand!.trim().isNotEmpty)
        vehicle.brand!.trim(),
      if (vehicle.model != null && vehicle.model!.trim().isNotEmpty)
        vehicle.model!.trim(),
    ].join(' ');

    final notes = item.notes?.trim();
    final hasNotes = notes != null && notes.isNotEmpty;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: iconBg,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      child: Icon(
                        isFuel ? LucideIcons.fuel : LucideIcons.wrench,
                        size: 20,
                        color: accentColor,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            heroCategory,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: accentColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            heroTitle,
                            style: theme.textTheme.titleMedium,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text(
                        AppFormatters.formatCurrencyCompact(item.totalCost),
                        style: AppTypography.tabular(
                          theme.textTheme.displayLarge!,
                        ),
                      ),
                    ),
                    if (!isFuel && item.totalCost == 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(AppRadius.full),
                        ),
                        child: Text(
                          'Gratis',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '${AppFormatters.formatDate(item.loggedAt)} · ${AppFormatters.formatTime(item.loggedAt)}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  alignment: Alignment.center,
                  child: VehicleSilhouette(
                    type: vehicle.type,
                    size: 26,
                    strokeColor: AppColors.primary,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        vehicle.name,
                        style: theme.textTheme.titleMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        brandModel.isNotEmpty
                            ? '$brandModel · ${_vehicleTypeLabel(vehicle.type)}'
                            : _vehicleTypeLabel(vehicle.type),
                        style: theme.textTheme.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Rincian Transaksi', style: theme.textTheme.titleMedium),
                const SizedBox(height: AppSpacing.md),
                if (item case FuelActivityItem fuel) ...[
                  _DetailRow(
                    label: 'Jenis BBM',
                    value:
                        (fuel.fuelType != null &&
                            fuel.fuelType!.trim().isNotEmpty)
                        ? fuel.fuelType!.trim()
                        : 'Tidak tercatat',
                  ),
                  _DetailRow(
                    label: 'Volume BBM',
                    value: AppFormatters.formatVolumePrecise(fuel.volumeLiters),
                    tabular: true,
                  ),
                  _DetailRow(
                    label: 'Harga per liter',
                    value: AppFormatters.formatCurrencyCompact(
                      fuel.pricePerLiter,
                    ),
                    tabular: true,
                  ),
                  _DetailRow(
                    label: 'Total pembayaran',
                    value: AppFormatters.formatCurrencyCompact(fuel.totalCost),
                    tabular: true,
                  ),
                  _DetailRow(
                    label: 'Odometer',
                    value: AppFormatters.formatOdometer(fuel.odometer),
                    tabular: true,
                  ),
                  _DetailRow(
                    label: 'Status tangki',
                    value: fuel.isFullTank ? 'Tangki penuh' : 'Isi sebagian',
                  ),
                  if (fuel.stationName != null &&
                      fuel.stationName!.trim().isNotEmpty)
                    _DetailRow(label: 'SPBU', value: fuel.stationName!.trim()),
                  _DetailRow(
                    label: 'Tanggal & waktu',
                    value:
                        '${AppFormatters.formatDate(fuel.loggedAt)}, ${AppFormatters.formatTime(fuel.loggedAt)}',
                  ),
                ] else if (item case ServiceActivityItem service) ...[
                  _DetailRow(label: 'Nama perawatan', value: service.title),
                  _DetailRow(label: 'Kategori', value: service.categoryLabel),
                  _DetailRow(
                    label: 'Total biaya',
                    value: AppFormatters.formatCurrencyCompact(
                      service.totalCost,
                    ),
                    tabular: true,
                  ),
                  _DetailRow(
                    label: 'Odometer',
                    value: AppFormatters.formatOdometer(service.odometer),
                    tabular: true,
                  ),
                  if (service.workshopName != null &&
                      service.workshopName!.trim().isNotEmpty)
                    _DetailRow(
                      label: 'Bengkel',
                      value: service.workshopName!.trim(),
                    ),
                  _DetailRow(
                    label: 'Tanggal & waktu',
                    value:
                        '${AppFormatters.formatDate(service.loggedAt)}, ${AppFormatters.formatTime(service.loggedAt)}',
                  ),
                ],
                if (hasNotes) ...[
                  const Divider(height: AppSpacing.lg),
                  Text('Catatan', style: theme.textTheme.bodySmall),
                  const SizedBox(height: AppSpacing.xs),
                  Text(notes, style: theme.textTheme.bodyMedium),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          FilledButton.icon(
            onPressed: _isDeleting
                ? null
                : () => context.push(
                    AppRoutes.activityEdit(vehicleId, identity.key),
                    extra: item,
                  ),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(LucideIcons.pencil, size: 18),
            label: const Text('Edit Transaksi'),
          ),
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton.icon(
            onPressed: _isDeleting
                ? null
                : () => _confirmAndDelete(vehicleId: vehicleId, item: item),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              foregroundColor: theme.colorScheme.error,
              side: BorderSide(
                color: theme.colorScheme.error.withValues(alpha: 0.45),
              ),
            ),
            icon: _isDeleting
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: theme.colorScheme.error,
                    ),
                  )
                : const Icon(LucideIcons.trash2, size: 18),
            label: Text(_isDeleting ? 'Menghapus...' : 'Hapus Transaksi'),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    this.tabular = false,
  });

  final String label;
  final String value;
  final bool tabular;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final valueStyle = tabular
        ? AppTypography.tabular(theme.textTheme.titleSmall!)
        : theme.textTheme.titleSmall!;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: Text(label, style: theme.textTheme.bodySmall),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            flex: 5,
            child: Text(value, style: valueStyle, textAlign: TextAlign.end),
          ),
        ],
      ),
    );
  }
}
