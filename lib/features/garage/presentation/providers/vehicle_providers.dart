import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/providers/preferences_provider.dart';
import '../../data/vehicle_data_providers.dart';

export '../../data/vehicle_data_providers.dart';

/// Resolves immediately against the available list, including while a preference
/// write is pending or has failed.
final activeVehicleProvider = Provider<Vehicle?>((ref) {
  final vehicles = ref.watch(vehiclesStreamProvider).value ?? const <Vehicle>[];
  final activeId = ref.watch(activeVehicleIdProvider);
  return resolveActiveVehicle(vehicles, activeId);
});
