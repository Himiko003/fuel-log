import '../../activity/data/activity_repository.dart';
import '../../activity/domain/vehicle_history.dart';
import '../domain/analytics_aggregator.dart';
import '../domain/analytics_period.dart';

class AnalyticsRepository {
  const AnalyticsRepository(this._activity);
  final ActivityRepository _activity;

  /// Both underlying Drift watches filter by vehicleId. Preserve earlier
  /// observations for the first distance and the closing full-tank interval.
  Stream<VehicleHistory> watchHistory({
    required int vehicleId,
    required int initialOdometer,
  }) => _activity
      .watchActivitiesByVehicle(vehicleId)
      .map((rows) => VehicleHistory(rows, initialOdometer));

  Stream<AnalyticsReport> watchAnalytics({
    required int vehicleId,
    required int initialOdometer,
    required AnalyticsPeriod period,
    required DateTime reference,
  }) => watchHistory(
    vehicleId: vehicleId,
    initialOdometer: initialOdometer,
  ).map((h) => AnalyticsAggregator.build(h, period, reference));
}
