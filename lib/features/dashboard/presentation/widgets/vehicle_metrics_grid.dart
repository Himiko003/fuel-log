import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/metric_tile.dart';

/// Responsive 2x2 KPI grid for the selected vehicle and month.
class VehicleMetricsGrid extends StatelessWidget {
  const VehicleMetricsGrid({
    super.key,
    required this.fuelEfficiencyKmPerLiter,
    required this.recordedDistanceKm,
    required this.monthlyFuelVolumeLiters,
    required this.fuelCostPerKm,
  });

  final double? fuelEfficiencyKmPerLiter;
  final int? recordedDistanceKm;
  final double? monthlyFuelVolumeLiters;
  final double? fuelCostPerKm;

  @override
  Widget build(BuildContext context) {
    final efficiencyTile = MetricTile(
      label: 'Efisiensi BBM',
      value: fuelEfficiencyKmPerLiter != null
          ? AppFormatters.formatEfficiency(fuelEfficiencyKmPerLiter!)
          : '-',
      subtitle: fuelEfficiencyKmPerLiter != null
          ? 'Interval penuh'
          : 'Butuh 2 isi penuh',
      icon: LucideIcons.gauge,
    );

    final distanceTile = MetricTile(
      label: 'Jarak Tercatat',
      value: recordedDistanceKm != null
          ? AppFormatters.formatOdometer(recordedDistanceKm!)
          : '-',
      subtitle: recordedDistanceKm != null
          ? 'Dari catatan bulan ini'
          : 'Butuh min. 2 catatan',
      icon: LucideIcons.route,
    );

    final volumeTile = MetricTile(
      label: 'Volume BBM',
      value: monthlyFuelVolumeLiters != null
          ? AppFormatters.formatVolume(monthlyFuelVolumeLiters!)
          : '-',
      subtitle: monthlyFuelVolumeLiters != null
          ? 'Total bulan ini'
          : 'Belum ada isi BBM',
      icon: LucideIcons.droplets,
    );

    final costPerKmTile = MetricTile(
      label: 'Biaya BBM / km',
      value: fuelCostPerKm != null
          ? AppFormatters.formatCostPerKm(fuelCostPerKm!)
          : '-',
      subtitle: fuelCostPerKm != null
          ? 'Dari interval penuh'
          : 'Butuh interval penuh',
      icon: LucideIcons.banknote,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 300) {
          return Column(
            children: [
              efficiencyTile,
              const SizedBox(height: AppSpacing.md),
              distanceTile,
              const SizedBox(height: AppSpacing.md),
              volumeTile,
              const SizedBox(height: AppSpacing.md),
              costPerKmTile,
            ],
          );
        }

        return Column(
          children: [
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: efficiencyTile),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(child: distanceTile),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: volumeTile),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(child: costPerKmTile),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
