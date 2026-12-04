import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_log/core/utils/fuel_efficiency.dart';

void main() {
  group('FuelEfficiencyCalculator', () {
    test('returns empty when fewer than 2 full-tank logs exist', () {
      final logs = [
        FuelLogSample(
          loggedAt: DateTime(2026, 12, 1),
          odometer: 1000,
          volumeLiters: 20,
          isFullTank: true,
        ),
        FuelLogSample(
          loggedAt: DateTime(2026, 12, 2),
          odometer: 1150,
          volumeLiters: 10,
          isFullTank: false,
        ),
      ];

      expect(FuelEfficiencyCalculator.calculateIntervals(logs), isEmpty);
      expect(FuelEfficiencyCalculator.latestKmPerLiter(logs), isNull);
    });

    test('calculates valid full-to-full interval accurately', () {
      final logs = [
        FuelLogSample(
          loggedAt: DateTime(2026, 12, 1),
          odometer: 10000,
          volumeLiters: 35,
          isFullTank: true,
        ),
        FuelLogSample(
          loggedAt: DateTime(2026, 12, 5),
          odometer: 10420,
          volumeLiters: 30,
          isFullTank: true,
        ),
      ];

      final intervals = FuelEfficiencyCalculator.calculateIntervals(logs);
      expect(intervals, hasLength(1));
      expect(intervals.first.distanceKm, 420);
      expect(intervals.first.totalFuelLiters, 30);
      expect(intervals.first.kmPerLiter, closeTo(14.0, 0.001));
    });

    test(
      'accumulates intermediate partial fills into closing full-tank interval',
      () {
        final logs = [
          FuelLogSample(
            loggedAt: DateTime(2026, 12, 1),
            odometer: 10000,
            volumeLiters: 40,
            isFullTank: true,
          ),
          FuelLogSample(
            loggedAt: DateTime(2026, 12, 3),
            odometer: 10200,
            volumeLiters: 10,
            isFullTank: false,
          ),
          FuelLogSample(
            loggedAt: DateTime(2026, 12, 6),
            odometer: 10560,
            volumeLiters: 30,
            isFullTank: true,
          ),
        ];

        final intervals = FuelEfficiencyCalculator.calculateIntervals(logs);
        expect(intervals, hasLength(1));
        expect(intervals.first.distanceKm, 560);
        expect(intervals.first.totalFuelLiters, 40);
        expect(intervals.first.kmPerLiter, closeTo(14.0, 0.001));
      },
    );

    test('ignores invalid non-increasing odometer interval', () {
      final logs = [
        FuelLogSample(
          loggedAt: DateTime(2026, 12, 1),
          odometer: 10000,
          volumeLiters: 30,
          isFullTank: true,
        ),
        FuelLogSample(
          loggedAt: DateTime(2026, 12, 2),
          odometer: 10000,
          volumeLiters: 20,
          isFullTank: true,
        ),
      ];

      expect(FuelEfficiencyCalculator.calculateIntervals(logs), isEmpty);
    });
  });
}
