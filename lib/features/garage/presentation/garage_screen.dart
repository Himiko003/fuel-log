import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/database/app_database.dart';
import '../../../core/providers/preferences_provider.dart';
import '../../../core/providers/theme_provider.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/section_header.dart';
import '../../dashboard/presentation/widgets/vehicle_silhouette.dart';
import 'providers/vehicle_providers.dart';
import 'vehicle_detail_screen.dart';

const _pagePadding = EdgeInsets.fromLTRB(
  AppSpacing.lg,
  AppSpacing.md,
  AppSpacing.lg,
  AppSpacing.xxl,
);

class GarageScreen extends ConsumerStatefulWidget {
  const GarageScreen({super.key});

  @override
  ConsumerState<GarageScreen> createState() => _GarageScreenState();
}

class _GarageScreenState extends ConsumerState<GarageScreen> {
  int? _pendingId;
  bool _selectionFailed = false;

  Future<void> _select(int id) async {
    if (_pendingId != null) return;
    setState(() {
      _pendingId = id;
      _selectionFailed = false;
    });
    try {
      await ref.read(activeVehicleIdProvider.notifier).setActiveVehicleId(id);
    } catch (_) {
      if (mounted) setState(() => _selectionFailed = true);
    } finally {
      if (mounted) setState(() => _pendingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vehicles = ref.watch(vehiclesStreamProvider);
    final active = ref.watch(activeVehicleProvider);
    final archivedCount = ref
        .watch(archivedVehiclesProvider)
        .asData
        ?.value
        .length;
    final available = vehicles.asData?.value;
    final others =
        available?.where((v) => v.id != active?.id).toList() ?? <Vehicle>[];
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.navGarage),
        actions: [
          IconButton(
            tooltip: 'Mode tema',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: const Icon(LucideIcons.palette),
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => const _ThemeDialog(),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: _pagePadding.copyWith(bottom: AppSpacing.lg),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (available != null) ...[
                          Text(
                            '${AppFormatters.formatInteger(available.length)} kendaraan tersedia',
                            style: AppTypography.tabular(
                              theme.textTheme.bodyMedium!,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(48, 48),
                              ),
                              onPressed: () =>
                                  context.push(AppRoutes.garageAdd),
                              child: const Text(AppStrings.vehicleSetupTitle),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                        ],
                        if (_selectionFailed)
                          Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.md,
                            ),
                            child: Semantics(
                              liveRegion: true,
                              child: Text(
                                'Gagal memilih kendaraan. Silakan coba lagi.',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onSurface,
                                ),
                              ),
                            ),
                          ),
                        vehicles.when(
                          loading: () => const _GarageLoading(),
                          error: (_, _) => _GarageError(
                            title: 'Gagal memuat kendaraan',
                            onRetry: () =>
                                ref.invalidate(vehiclesStreamProvider),
                          ),
                          data: (_) => active == null
                              ? EmptyStateView(
                                  icon: LucideIcons.car,
                                  title:
                                      archivedCount != null && archivedCount > 0
                                      ? 'Tidak ada kendaraan aktif'
                                      : 'Belum ada kendaraan',
                                  description:
                                      archivedCount != null && archivedCount > 0
                                      ? 'Kendaraan lama dapat dilihat di daftar arsip.'
                                      : 'Tambahkan kendaraan untuk mulai mencatat BBM dan servis.',
                                )
                              : _GarageVehicleCard(
                                  key: ValueKey('garage-active-${active.id}'),
                                  vehicle: active,
                                  active: true,
                                  onTap: () => context.push(
                                    AppRoutes.vehicleDetail(active.id),
                                  ),
                                ),
                        ),
                        if (others.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.xl),
                          const SectionHeader(title: 'Kendaraan lainnya'),
                        ],
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                  ),
                  sliver: SliverList.builder(
                    itemCount: others.length,
                    itemBuilder: (_, index) {
                      final vehicle = others[index];
                      final pending = _pendingId == vehicle.id;
                      return Padding(
                        key: ValueKey(vehicle.id),
                        padding: const EdgeInsets.only(bottom: AppSpacing.md),
                        child: _GarageVehicleCard(
                          vehicle: vehicle,
                          onTap: () =>
                              context.push(AppRoutes.vehicleDetail(vehicle.id)),
                          action: OutlinedButton(
                            key: ValueKey('garage-select-${vehicle.id}'),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(48, 48),
                            ),
                            onPressed: _pendingId == null
                                ? () => _select(vehicle.id)
                                : null,
                            child: Semantics(
                              liveRegion: pending,
                              child: Text(
                                pending ? 'Menjadikan aktif…' : 'Jadikan aktif',
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                SliverPadding(
                  padding: _pagePadding.copyWith(top: 0),
                  sliver: SliverToBoxAdapter(
                    child: AppCard(
                      onTap: () async {
                        final id = await showModalBottomSheet<int>(
                          context: context,
                          isScrollControlled: true,
                          useSafeArea: true,
                          constraints: const BoxConstraints(maxWidth: 600),
                          builder: (_) => const _ArchivedVehiclesSheet(),
                        );
                        if (id != null && context.mounted) {
                          context.push(AppRoutes.vehicleDetail(id));
                        }
                      },
                      child: Row(
                        children: [
                          const Icon(LucideIcons.archive, size: 20),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Text(
                              'Kendaraan diarsipkan',
                              style: theme.textTheme.titleMedium,
                            ),
                          ),
                          if (archivedCount != null)
                            Semantics(
                              label: '$archivedCount kendaraan',
                              child: ExcludeSemantics(
                                child: Text(
                                  AppFormatters.formatInteger(archivedCount),
                                  style: AppTypography.tabular(
                                    theme.textTheme.titleMedium!,
                                  ),
                                ),
                              ),
                            ),
                          const SizedBox(width: AppSpacing.sm),
                          const Icon(LucideIcons.chevronRight, size: 20),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GarageVehicleCard extends StatelessWidget {
  const _GarageVehicleCard({
    super.key,
    required this.vehicle,
    this.active = false,
    this.action,
    this.onTap,
  });

  final Vehicle vehicle;
  final bool active;
  final Widget? action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final identity = [vehicle.brand, vehicle.model]
        .whereType<String>()
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .join(' ');
    final primary = active
        ? AppColors.darkTextPrimary
        : theme.colorScheme.onSurface;
    final secondary = active
        ? AppColors.mint
        : theme.colorScheme.onSurfaceVariant;

    return AppCard(
      onTap: onTap,
      backgroundColor: active ? AppColors.deepForest : null,
      borderColor: active ? AppColors.primary.withValues(alpha: 0.4) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (active || vehicle.isArchived) ...[
            Text(
              active ? 'Kendaraan aktif' : 'Diarsipkan',
              style: theme.textTheme.labelLarge?.copyWith(color: secondary),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      vehicle.name,
                      style:
                          (active
                                  ? theme.textTheme.headlineSmall
                                  : theme.textTheme.titleMedium)
                              ?.copyWith(color: primary),
                    ),
                    if (identity.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        identity,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: secondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              VehicleSilhouette(
                type: vehicle.type,
                size: active ? 76 : 52,
                strokeColor: secondary,
              ),
            ],
          ),
          if (!vehicle.isArchived) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              'Odometer saat ini',
              style: theme.textTheme.labelMedium?.copyWith(color: secondary),
            ),
            Text(
              AppFormatters.formatOdometer(vehicle.currentOdometer),
              style: AppTypography.tabular(
                theme.textTheme.titleLarge!.copyWith(color: primary),
              ),
            ),
          ],
          if (active &&
              (vehicle.fuelType.trim().isNotEmpty ||
                  vehicle.tankCapacity != null)) ...[
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.lg,
              runSpacing: AppSpacing.xs,
              children: [
                if (vehicle.fuelType.trim().isNotEmpty)
                  Text(
                    'BBM ${vehicle.fuelType}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: secondary,
                    ),
                  ),
                if (vehicle.tankCapacity case final capacity?)
                  Text(
                    'Tangki ${AppFormatters.formatVolume(capacity)}',
                    style: AppTypography.tabular(
                      theme.textTheme.bodyMedium!.copyWith(color: secondary),
                    ),
                  ),
              ],
            ),
          ],
          if (action case final button?) ...[
            const SizedBox(height: AppSpacing.md),
            button,
          ],
        ],
      ),
    );
  }
}

class _ArchivedVehiclesSheet extends ConsumerWidget {
  const _ArchivedVehiclesSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final archived = ref.watch(archivedVehiclesProvider);
    return FractionallySizedBox(
      heightFactor: 0.8,
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.sm,
                AppSpacing.sm,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        'Kendaraan diarsipkan',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tutup',
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(LucideIcons.x),
                  ),
                ],
              ),
            ),
            Expanded(
              child: archived.when(
                loading: () => const Center(child: _GarageLoading()),
                error: (_, _) => ListView(
                  padding: _pagePadding,
                  children: [
                    _GarageError(
                      title: 'Gagal memuat arsip',
                      onRetry: () => ref.invalidate(archivedVehiclesProvider),
                    ),
                  ],
                ),
                data: (vehicles) => vehicles.isEmpty
                    ? ListView(
                        padding: _pagePadding,
                        children: const [
                          EmptyStateView(
                            icon: LucideIcons.archive,
                            title: 'Belum ada kendaraan diarsipkan',
                            description: 'Kendaraan yang diarsipkan akan muncul di sini.',
                          ),
                        ],
                      )
                    : ListView.separated(
                        padding: _pagePadding,
                        itemCount: vehicles.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.md),
                        itemBuilder: (_, index) => _GarageVehicleCard(
                          key: ValueKey(vehicles[index].id),
                          vehicle: vehicles[index],
                          onTap: () =>
                              Navigator.of(context).pop(vehicles[index].id),
                          action: VehicleLifecycleButton(
                            vehicle: vehicles[index],
                          ),
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ThemeDialog extends ConsumerWidget {
  const _ThemeDialog();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(themeModeProvider);
    return SimpleDialog(
      title: const Text('Mode Tema'),
      children: [
        for (final (mode, label) in [
          (ThemeMode.system, 'Sistem'),
          (ThemeMode.light, 'Terang'),
          (ThemeMode.dark, 'Gelap'),
        ])
          ListTile(
            title: Text(label),
            selected: selected == mode,
            trailing: selected == mode ? const Icon(LucideIcons.check) : null,
            onTap: () {
              ref.read(themeModeProvider.notifier).setThemeMode(mode);
              Navigator.of(context).pop();
            },
          ),
      ],
    );
  }
}

class _GarageLoading extends StatelessWidget {
  const _GarageLoading();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(AppSpacing.xl),
    child: Center(
      child: CircularProgressIndicator(semanticsLabel: 'Memuat kendaraan'),
    ),
  );
}

class _GarageError extends StatelessWidget {
  const _GarageError({required this.title, required this.onRetry});

  final String title;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: EmptyStateView(
      icon: LucideIcons.circleAlert,
      title: title,
      description: 'Coba muat ulang daftar kendaraan.',
      actionLabel: 'Coba lagi',
      onAction: onRetry,
    ),
  );
}
