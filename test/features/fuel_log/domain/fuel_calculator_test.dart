import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_log/features/fuel_log/domain/fuel_calculator.dart';

void main() {
  group('FuelCalculator', () {
    test('calculates volume from cost and rounds to 3 decimal places', () {
      final result = FuelCalculator.calculateFromCost(
        totalCost: 100000,
        pricePerLiter: 12950,
      );

      expect(result.mode, FuelCalculationMode.costBased);
      expect(result.totalCost, 100000);
      expect(result.pricePerLiter, 12950);
      expect(result.volumeLiters, closeTo(7.722, 0.0001));
    });

    test('calculates total cost from volume and rounds to whole IDR', () {
      final result = FuelCalculator.calculateFromVolume(
        volumeLiters: 6.85,
        pricePerLiter: 12950,
      );

      expect(result.mode, FuelCalculationMode.volumeBased);
      expect(result.volumeLiters, 6.85);
      expect(result.pricePerLiter, 12950);
      expect(result.totalCost, 88708);
    });

    test('preserves exact receipt values in receiptExact mode', () {
      final result = FuelCalculator.fromReceipt(
        totalCost: 85000,
        pricePerLiter: 12950,
        volumeLiters: 6.564,
      );

      expect(result.mode, FuelCalculationMode.receiptExact);
      expect(result.totalCost, 85000);
      expect(result.pricePerLiter, 12950);
      expect(result.volumeLiters, 6.564);
    });

    test('rejects non-positive, NaN, and infinite numeric inputs', () {
      expect(
        () => FuelCalculator.calculateFromCost(
          totalCost: 0,
          pricePerLiter: 10000,
        ),
        throwsArgumentError,
      );
      expect(
        () => FuelCalculator.calculateFromCost(
          totalCost: 50000,
          pricePerLiter: 0,
        ),
        throwsArgumentError,
      );
      expect(
        () => FuelCalculator.calculateFromCost(
          totalCost: double.nan,
          pricePerLiter: 10000,
        ),
        throwsArgumentError,
      );
      expect(
        () => FuelCalculator.calculateFromVolume(
          volumeLiters: double.infinity,
          pricePerLiter: 10000,
        ),
        throwsArgumentError,
      );
      expect(
        () => FuelCalculator.fromReceipt(
          totalCost: -100,
          pricePerLiter: 10000,
          volumeLiters: 5,
        ),
        throwsArgumentError,
      );
    });
  });
}
