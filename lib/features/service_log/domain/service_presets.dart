import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/database/tables/service_logs_table.dart';
import '../../../core/database/tables/vehicles_table.dart';

/// UI preset mapping common Indonesian vehicle maintenance items to [ServiceCategory].
class ServicePresetOption {
  const ServicePresetOption({
    required this.id,
    required this.label,
    required this.category,
    required this.icon,
    this.isCustom = false,
  });

  final String id;
  final String label;
  final ServiceCategory category;
  final IconData icon;
  final bool isCustom;
}

/// Vehicle-aware catalog of maintenance presets using existing [ServiceCategory] enum.
abstract final class ServicePresets {
  static const ServicePresetOption customOption = ServicePresetOption(
    id: 'other',
    label: 'Lainnya',
    category: ServiceCategory.other,
    icon: LucideIcons.wrench,
    isCustom: true,
  );

  static const _oliMesin = ServicePresetOption(
    id: 'oli_mesin',
    label: 'Ganti oli mesin',
    category: ServiceCategory.oil,
    icon: LucideIcons.droplet,
  );
  static const _oliGardan = ServicePresetOption(
    id: 'oli_gardan',
    label: 'Ganti oli gardan',
    category: ServiceCategory.oil,
    icon: LucideIcons.droplets,
  );
  static const _servisBerkala = ServicePresetOption(
    id: 'servis_berkala',
    label: 'Servis berkala',
    category: ServiceCategory.engine,
    icon: LucideIcons.cog,
  );
  static const _servisCvt = ServicePresetOption(
    id: 'servis_cvt',
    label: 'Servis CVT',
    category: ServiceCategory.engine,
    icon: LucideIcons.settings,
  );
  static const _vBelt = ServicePresetOption(
    id: 'v_belt',
    label: 'V-belt',
    category: ServiceCategory.engine,
    icon: LucideIcons.refreshCw,
  );
  static const _kampasRem = ServicePresetOption(
    id: 'kampas_rem',
    label: 'Kampas rem',
    category: ServiceCategory.brake,
    icon: LucideIcons.disc,
  );
  static const _minyakRem = ServicePresetOption(
    id: 'minyak_rem',
    label: 'Minyak rem',
    category: ServiceCategory.brake,
    icon: LucideIcons.disc2,
  );
  static const _ban = ServicePresetOption(
    id: 'ban',
    label: 'Ban',
    category: ServiceCategory.tire,
    icon: LucideIcons.circleDot,
  );
  static const _aki = ServicePresetOption(
    id: 'aki',
    label: 'Aki',
    category: ServiceCategory.electrical,
    icon: LucideIcons.batteryCharging,
  );
  static const _busi = ServicePresetOption(
    id: 'busi',
    label: 'Busi',
    category: ServiceCategory.electrical,
    icon: LucideIcons.zap,
  );
  static const _coolant = ServicePresetOption(
    id: 'coolant',
    label: 'Coolant',
    category: ServiceCategory.engine,
    icon: LucideIcons.thermometer,
  );
  static const _filterUdara = ServicePresetOption(
    id: 'filter_udara',
    label: 'Filter udara',
    category: ServiceCategory.engine,
    icon: LucideIcons.wind,
  );
  static const _filterOli = ServicePresetOption(
    id: 'filter_oli',
    label: 'Filter oli',
    category: ServiceCategory.oil,
    icon: LucideIcons.filter,
  );
  static const _rantai = ServicePresetOption(
    id: 'rantai',
    label: 'Rantai',
    category: ServiceCategory.other,
    icon: LucideIcons.link,
  );
  static const _spooring = ServicePresetOption(
    id: 'spooring',
    label: 'Spooring & balancing',
    category: ServiceCategory.tire,
    icon: LucideIcons.compass,
  );

  /// Primary categories prioritized for [vehicleType].
  static List<ServicePresetOption> primaryFor(VehicleType vehicleType) {
    return switch (vehicleType) {
      VehicleType.motorcycle => const [
        _oliMesin,
        _oliGardan,
        _servisBerkala,
        _servisCvt,
        _vBelt,
        _kampasRem,
        _ban,
        customOption,
      ],
      VehicleType.car => const [
        _oliMesin,
        _servisBerkala,
        _kampasRem,
        _ban,
        _spooring,
        _aki,
        _filterOli,
        customOption,
      ],
      VehicleType.other => const [
        _oliMesin,
        _servisBerkala,
        _kampasRem,
        _ban,
        _aki,
        _filterOli,
        _coolant,
        customOption,
      ],
    };
  }

  /// Additional categories shown when expanded for [vehicleType].
  static List<ServicePresetOption> additionalFor(VehicleType vehicleType) {
    return switch (vehicleType) {
      VehicleType.motorcycle => const [
        _rantai,
        _busi,
        _aki,
        _filterUdara,
        _filterOli,
        _minyakRem,
        _coolant,
      ],
      VehicleType.car => const [
        _filterUdara,
        _minyakRem,
        _coolant,
        _busi,
        _oliGardan,
        _servisCvt,
        _vBelt,
        _rantai,
      ],
      VehicleType.other => const [
        _filterUdara,
        _minyakRem,
        _busi,
        _oliGardan,
        _spooring,
        _servisCvt,
        _vBelt,
        _rantai,
      ],
    };
  }
}
