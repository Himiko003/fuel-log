import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/providers/database_provider.dart';
import '../../../garage/presentation/providers/vehicle_providers.dart';
import '../../data/fuel_log_repository.dart';

final fuelLogRepositoryProvider = Provider<FuelLogRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return FuelLogRepository(db);
});

final fuelLogsByVehicleProvider = StreamProvider.family<List<FuelLog>, int>((
  ref,
  vehicleId,
) {
  return ref.watch(fuelLogRepositoryProvider).watchFuelLogsByVehicle(vehicleId);
});

final activeVehicleFuelLogsProvider = StreamProvider<List<FuelLog>>((ref) {
  final activeVehicle = ref.watch(activeVehicleProvider);
  if (activeVehicle == null) {
    return Stream<List<FuelLog>>.value(const []);
  }
  return ref
      .watch(fuelLogRepositoryProvider)
      .watchFuelLogsByVehicle(activeVehicle.id);
});
