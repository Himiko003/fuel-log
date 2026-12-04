import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/providers/database_provider.dart';
import '../../../../core/providers/preferences_provider.dart';
import '../../data/vehicle_repository.dart';

final vehicleRepositoryProvider = Provider<VehicleRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return VehicleRepository(db);
});

final vehiclesStreamProvider = StreamProvider<List<Vehicle>>((ref) {
  return ref.watch(vehicleRepositoryProvider).watchActiveVehicles();
});

/// Resolves the active vehicle from [vehiclesStreamProvider] and [activeVehicleIdProvider].
final activeVehicleProvider = Provider<Vehicle?>((ref) {
  final vehicles = ref.watch(vehiclesStreamProvider).value ?? const [];
  if (vehicles.isEmpty) return null;

  final activeId = ref.watch(activeVehicleIdProvider);
  if (activeId == null) return vehicles.first;

  for (final vehicle in vehicles) {
    if (vehicle.id == activeId) return vehicle;
  }
  return vehicles.first;
});
