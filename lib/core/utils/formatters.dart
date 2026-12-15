import 'package:intl/intl.dart';

/// Locale-aware formatters and parsers for Indonesian Rupiah, distance, volume, and dates.
abstract final class AppFormatters {
  static final NumberFormat _idrFormat = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  static final NumberFormat _integerFormat = NumberFormat.decimalPattern(
    'id_ID',
  );

  static final NumberFormat _decimalFormat = NumberFormat('#,##0.##', 'id_ID');

  static final NumberFormat _volumePrecisionFormat = NumberFormat(
    '#,##0.###',
    'id_ID',
  );

  static final NumberFormat _efficiencyFormat = NumberFormat(
    '#,##0.0',
    'id_ID',
  );

  /// Formats whole or decimal currency into Indonesian Rupiah (e.g., `Rp 150.000`).
  static String formatIdr(num amount) => _idrFormat.format(amount.round());

  /// Formats compact Indonesian Rupiah without space (e.g., `Rp85.000`).
  static String formatCurrencyCompact(num amount) =>
      'Rp${_integerFormat.format(amount.round())}';

  /// Formats fuel cost per kilometer (e.g., `Rp400/km`).
  static String formatCostPerKm(double costPerKm) =>
      'Rp${_integerFormat.format(costPerKm.round())}/km';

  /// Formats a plain Indonesian integer with `.` thousands separators (e.g., `52.000`).
  static String formatInteger(int value) => _integerFormat.format(value);

  /// Formats month and year in Indonesian (e.g., `Desember 2026`).
  static String formatMonthYear(DateTime date) =>
      DateFormat('MMMM yyyy', 'id_ID').format(date);

  /// Formats odometer reading in kilometers (e.g., `12.450 km`).
  static String formatOdometer(int km) => '${_integerFormat.format(km)} km';

  /// Formats fuel volume in liters (e.g., `35,5 L`).
  static String formatVolume(double liters) =>
      '${_decimalFormat.format(liters)} L';

  /// Formats fuel volume up to 3 decimals without trailing zeros (e.g., `4,125 L`).
  static String formatVolumePrecise(double liters) =>
      '${_volumePrecisionFormat.format(liters)} L';

  /// Formats a decimal number for pre-filling Indonesian input fields (e.g., `4,125`).
  static String formatDecimalInput(double value) =>
      _volumePrecisionFormat.format(value);

  /// Formats time in `HH:mm` (e.g., `09:45`).
  static String formatTime(DateTime date) =>
      DateFormat('HH:mm', 'id_ID').format(date);

  /// Formats fuel efficiency in km/L (e.g., `14,2 km/L`).
  static String formatEfficiency(double kmPerLiter) =>
      '${_efficiencyFormat.format(kmPerLiter)} km/L';

  /// Formats date using `id_ID` pattern (e.g., `4 Des 2026`).
  /// Note: Requires `initializeDateFormatting('id_ID')` if localized month names are used.
  static String formatDate(DateTime date) =>
      DateFormat('d MMM yyyy', 'id_ID').format(date);

  /// Parses an Indonesian formatted integer string (e.g., `52.000` -> `52000`).
  static int? parseInteger(String? input) {
    if (input == null) return null;
    final normalized = input.trim().replaceAll('.', '');
    if (normalized.isEmpty) return null;
    return int.tryParse(normalized);
  }

  /// Parses an Indonesian currency string (e.g., `Rp85.000` or `Rp 85.000` -> `85000`).
  static int? parseCurrency(String? input) {
    if (input == null) return null;
    final normalized = input
        .trim()
        .replaceAll(RegExp(r'rp', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s+'), '')
        .replaceAll('.', '');
    if (normalized.isEmpty) return null;
    return int.tryParse(normalized);
  }

  /// Parses an Indonesian decimal string (e.g., `7,1` or `1.250,5` -> `7.1` / `1250.5`).
  static double? parseDecimal(String? input) {
    if (input == null) return null;
    final normalized = input
        .trim()
        .replaceAll(RegExp(r'\s+'), '')
        .replaceAll('.', '')
        .replaceAll(',', '.');
    if (normalized.isEmpty) return null;
    return double.tryParse(normalized);
  }
}
