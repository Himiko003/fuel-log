import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/providers/database_provider.dart';
import 'vehicle_repository.dart';

final vehicleRepositoryProvider = Provider<VehicleRepository>((ref) {
  return VehicleRepository(ref.watch(appDatabaseProvider));
});

final vehiclesStreamProvider = StreamProvider<List<Vehicle>>((ref) {
  return ref.watch(vehicleRepositoryProvider).watchActiveVehicles();
});

final archivedVehiclesProvider = StreamProvider.autoDispose<List<Vehicle>>((
  ref,
) {
  return ref.watch(vehicleRepositoryProvider).watchArchivedVehicles();
});

final vehicleDetailProvider = StreamProvider.autoDispose.family<Vehicle?, int>(
  (ref, id) => ref.watch(vehicleRepositoryProvider).watchVehicleById(id),
);
