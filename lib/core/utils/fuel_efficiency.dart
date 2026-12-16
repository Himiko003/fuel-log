/// Minimal fuel log record required to calculate full-to-full fuel efficiency.
class FuelLogSample {
  const FuelLogSample({
    this.id = 0,
    required this.loggedAt,
    required this.odometer,
    required this.volumeLiters,
    required this.isFullTank,
    this.totalCost = 0,
  });

  final int id;
  final DateTime loggedAt;
  final int odometer;
  final double volumeLiters;
  final bool isFullTank;
  final double totalCost;
}

/// Result of a single valid full-to-full fuel efficiency interval.
class FuelEfficiencyInterval {
  const FuelEfficiencyInterval({
    required this.startOdometer,
    required this.endOdometer,
    required this.distanceKm,
    required this.totalFuelLiters,
    required this.totalCost,
    required this.kmPerLiter,
    required this.endDate,
  });

  final int startOdometer;
  final int endOdometer;
  final int distanceKm;
  final double totalFuelLiters;
  final double totalCost;
  final double kmPerLiter;
  final DateTime endDate;

  double? get costPerKm =>
      distanceKm > 0 && totalCost > 0 ? totalCost / distanceKm : null;
}

/// Calculates valid full-to-full fuel efficiency intervals.
///
/// Rules:
/// - Never estimates efficiency from partial-only logs.
/// - Requires at least 2 `isFullTank == true` entries with strictly increasing
///   odometer (`endOdometer > startOdometer`) and positive fuel volume.
/// - Intermediate `isFullTank == false` entries are accumulated into the next
///   closing full-tank interval (both volume and cost).
abstract final class FuelEfficiencyCalculator {
  static List<FuelEfficiencyInterval> calculateIntervals(
    List<FuelLogSample> logs,
  ) {
    if (logs.length < 2) return const [];

    final sorted = List<FuelLogSample>.from(logs)
      ..sort((a, b) {
        final odoCmp = a.odometer.compareTo(b.odometer);
        if (odoCmp != 0) return odoCmp;
        final time = a.loggedAt.compareTo(b.loggedAt);
        return time != 0 ? time : a.id.compareTo(b.id);
      });

    final intervals = <FuelEfficiencyInterval>[];
    FuelLogSample? lastFull;
    double accumulatedVolume = 0;
    double accumulatedCost = 0;

    for (final log in sorted) {
      if (log.volumeLiters <= 0 || log.odometer < 0) {
        continue;
      }

      if (lastFull == null) {
        if (log.isFullTank) {
          lastFull = log;
          accumulatedVolume = 0;
          accumulatedCost = 0;
        }
        continue;
      }

      accumulatedVolume += log.volumeLiters;
      if (log.totalCost > 0) {
        accumulatedCost += log.totalCost;
      }

      if (log.isFullTank) {
        final distance = log.odometer - lastFull.odometer;
        if (distance > 0 && accumulatedVolume > 0) {
          intervals.add(
            FuelEfficiencyInterval(
              startOdometer: lastFull.odometer,
              endOdometer: log.odometer,
              distanceKm: distance,
              totalFuelLiters: accumulatedVolume,
              totalCost: accumulatedCost,
              kmPerLiter: distance / accumulatedVolume,
              endDate: log.loggedAt,
            ),
          );
        }
        // Reset anchor to this full tank even if distance == 0
        lastFull = log;
        accumulatedVolume = 0;
        accumulatedCost = 0;
      }
    }

    return intervals;
  }

  /// Returns the latest valid `km/L` interval value, or `null` if insufficient data.
  static double? latestKmPerLiter(List<FuelLogSample> logs) {
    final intervals = calculateIntervals(logs);
    if (intervals.isEmpty) return null;
    return intervals.last.kmPerLiter;
  }
}
