import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_log/core/utils/formatters.dart';
import 'package:fuel_log/core/utils/validators.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  group('AppFormatters', () {
    test('formats IDR, odometer, volume, efficiency, and date in id_ID', () {
      expect(AppFormatters.formatIdr(150000), 'Rp 150.000');
      expect(AppFormatters.formatInteger(52000), '52.000');
      expect(AppFormatters.formatOdometer(12450), '12.450 km');
      expect(AppFormatters.formatVolume(35.5), '35,5 L');
      expect(AppFormatters.formatEfficiency(14.2), '14,2 km/L');
      expect(AppFormatters.formatDate(DateTime(2026, 12, 4)), '4 Des 2026');
    });

    test('parses Indonesian formatted integers, currency, and decimals', () {
      expect(AppFormatters.parseInteger('52.000'), 52000);
      expect(AppFormatters.parseInteger('0'), 0);
      expect(AppFormatters.parseInteger(''), isNull);

      expect(AppFormatters.parseCurrency('Rp85.000'), 85000);
      expect(AppFormatters.parseCurrency('Rp 1.250.000'), 1250000);
      expect(AppFormatters.parseCurrency(''), isNull);

      expect(AppFormatters.parseDecimal('7,1'), closeTo(7.1, 0.0001));
      expect(AppFormatters.parseDecimal('1.250,5'), closeTo(1250.5, 0.0001));
      expect(AppFormatters.parseDecimal(''), isNull);
    });
  });

  group('AppValidators', () {
    test('validates required text and numeric bounds', () {
      expect(AppValidators.validateRequiredText('', 'Nama'), isNotNull);
      expect(AppValidators.validateRequiredText('Avanza', 'Nama'), isNull);

      expect(AppValidators.validateNonNegativeInt(-1, 'Odometer'), isNotNull);
      expect(AppValidators.validateNonNegativeInt(0, 'Odometer'), isNull);

      expect(AppValidators.validatePositiveDouble(0, 'Total'), isNotNull);
      expect(AppValidators.validatePositiveDouble(50000, 'Total'), isNull);

      expect(AppValidators.validateNonNegativeDouble(-5, 'Biaya'), isNotNull);
      expect(AppValidators.validateNonNegativeDouble(0, 'Biaya'), isNull);
    });
  });
}
