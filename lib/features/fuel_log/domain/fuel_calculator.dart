/// Input mode used when calculating fuel transaction values.
enum FuelCalculationMode { costBased, volumeBased, receiptExact }

/// Immutable numeric result of a fuel calculation.
class FuelCalculationResult {
  const FuelCalculationResult({
    required this.totalCost,
    required this.pricePerLiter,
    required this.volumeLiters,
    required this.mode,
  });

  final double totalCost;
  final double pricePerLiter;
  final double volumeLiters;
  final FuelCalculationMode mode;
}

/// Pure business logic for fuel transaction calculations.
///
/// Rounding policy:
/// - Monetary totals (`totalCost`, `pricePerLiter`) are rounded to whole IDR
///   (0 decimal places) in calculated mode.
/// - Calculated `volumeLiters` is rounded to 3 decimal places (`0.001 L`) to
///   preserve precision and minimize cumulative rounding error across intervals.
/// - Receipt-exact mode preserves finite positive user-supplied values as-is.
abstract final class FuelCalculator {
  static double _roundVolume(double value) =>
      (value * 1000).roundToDouble() / 1000;

  static void _assertPositiveFinite(double value, String fieldName) {
    if (!value.isFinite || value <= 0) {
      throw ArgumentError.value(
        value,
        fieldName,
        '$fieldName harus berupa angka positif yang valid',
      );
    }
  }

  /// Cost-based mode: `volumeLiters = totalCost / pricePerLiter`.
  static FuelCalculationResult calculateFromCost({
    required double totalCost,
    required double pricePerLiter,
  }) {
    _assertPositiveFinite(totalCost, 'totalCost');
    _assertPositiveFinite(pricePerLiter, 'pricePerLiter');

    final rawVolume = totalCost / pricePerLiter;
    final roundedVolume = _roundVolume(rawVolume);
    if (!roundedVolume.isFinite || roundedVolume <= 0) {
      throw ArgumentError('Hasil perhitungan volume tidak valid ($rawVolume)');
    }

    return FuelCalculationResult(
      totalCost: totalCost.roundToDouble(),
      pricePerLiter: pricePerLiter.roundToDouble(),
      volumeLiters: roundedVolume,
      mode: FuelCalculationMode.costBased,
    );
  }

  /// Volume-based mode: `totalCost = volumeLiters * pricePerLiter`.
  static FuelCalculationResult calculateFromVolume({
    required double volumeLiters,
    required double pricePerLiter,
  }) {
    _assertPositiveFinite(volumeLiters, 'volumeLiters');
    _assertPositiveFinite(pricePerLiter, 'pricePerLiter');

    final rawTotal = volumeLiters * pricePerLiter;
    final roundedTotal = rawTotal.roundToDouble();
    if (!roundedTotal.isFinite || roundedTotal <= 0) {
      throw ArgumentError(
        'Hasil perhitungan total biaya tidak valid ($rawTotal)',
      );
    }

    return FuelCalculationResult(
      totalCost: roundedTotal,
      pricePerLiter: pricePerLiter.roundToDouble(),
      volumeLiters: _roundVolume(volumeLiters),
      mode: FuelCalculationMode.volumeBased,
    );
  }

  /// Receipt-exact mode: preserves actual receipt values after validation.
  static FuelCalculationResult fromReceipt({
    required double totalCost,
    required double pricePerLiter,
    required double volumeLiters,
  }) {
    _assertPositiveFinite(totalCost, 'totalCost');
    _assertPositiveFinite(pricePerLiter, 'pricePerLiter');
    _assertPositiveFinite(volumeLiters, 'volumeLiters');

    return FuelCalculationResult(
      totalCost: totalCost,
      pricePerLiter: pricePerLiter,
      volumeLiters: volumeLiters,
      mode: FuelCalculationMode.receiptExact,
    );
  }
}
