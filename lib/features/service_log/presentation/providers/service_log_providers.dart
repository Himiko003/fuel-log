import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/providers/database_provider.dart';
import '../../../garage/presentation/providers/vehicle_providers.dart';
import '../../data/service_log_repository.dart';

final serviceLogRepositoryProvider = Provider<ServiceLogRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return ServiceLogRepository(db);
});

final serviceLogsByVehicleProvider =
    StreamProvider.family<List<ServiceLog>, int>((ref, vehicleId) {
      return ref
          .watch(serviceLogRepositoryProvider)
          .watchServiceLogsByVehicle(vehicleId);
    });

final activeVehicleServiceLogsProvider = StreamProvider<List<ServiceLog>>((
  ref,
) {
  final activeVehicle = ref.watch(activeVehicleProvider);
  if (activeVehicle == null) {
    return Stream<List<ServiceLog>>.value(const []);
  }
  return ref
      .watch(serviceLogRepositoryProvider)
      .watchServiceLogsByVehicle(activeVehicle.id);
});
