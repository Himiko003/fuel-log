import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_log/core/utils/numeric_input_formatters.dart';

TextEditingValue _apply(
  TextInputFormatter formatter,
  String oldText,
  String newText, {
  int? oldCursor,
  int? newCursor,
}) {
  return formatter.formatEditUpdate(
    TextEditingValue(
      text: oldText,
      selection: TextSelection.collapsed(offset: oldCursor ?? oldText.length),
    ),
    TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: newCursor ?? newText.length),
    ),
  );
}

void main() {
  group('IndonesianIntegerInputFormatter', () {
    const formatter = IndonesianIntegerInputFormatter();

    test('formats thousands separators while typing', () {
      final result = _apply(formatter, '5200', '52000');
      expect(result.text, '52.000');
      expect(result.selection.baseOffset, 6);
    });

    test('strips leading zeros except single zero', () {
      expect(_apply(formatter, '', '0').text, '0');
      expect(_apply(formatter, '0', '05').text, '5');
      expect(_apply(formatter, '', '0052000').text, '52.000');
    });

    test('handles empty input cleanly', () {
      final result = _apply(formatter, '5', '');
      expect(result.text, '');
      expect(result.selection.baseOffset, 0);
    });

    test('preserves cursor when editing in the middle', () {
      // '52.000' -> insert '3' after '2' -> '523.000' with cursor after '3' (index 3)
      final result = _apply(
        formatter,
        '52.000',
        '523.000',
        oldCursor: 2,
        newCursor: 3,
      );
      expect(result.text, '523.000');
      expect(result.selection.baseOffset, 3);
    });

    test('preserves cursor when deleting a digit in the middle', () {
      // '1.234.567' -> delete '3' -> '1.24.567' (cursor at index 3 -> 2 digits before)
      final result = _apply(
        formatter,
        '1.234.567',
        '1.24.567',
        oldCursor: 4,
        newCursor: 3,
      );
      expect(result.text, '124.567');
      expect(result.selection.baseOffset, 2);
    });

    test('handles pasting formatted or raw numbers and rejects non-digits', () {
      final pasted = _apply(formatter, '', 'Rp 125.000 km');
      expect(pasted.text, '125.000');
      expect(pasted.selection.baseOffset, 7);

      final negative = _apply(formatter, '', '-500');
      expect(negative.text, '500');
    });
  });

  group('IndonesianCurrencyInputFormatter', () {
    const formatter = IndonesianCurrencyInputFormatter();

    test('formats currency with Rp prefix and preserves cursor', () {
      final result = _apply(formatter, 'Rp8.500', 'Rp8.5000');
      expect(result.text, 'Rp85.000');
      expect(result.selection.baseOffset, 8);
    });

    test('returns empty string when all digits deleted', () {
      final result = _apply(formatter, 'Rp8', 'Rp', oldCursor: 3, newCursor: 2);
      expect(result.text, '');
      expect(result.selection.baseOffset, 0);
    });
  });

  group('IndonesianDecimalInputFormatter', () {
    const formatter = IndonesianDecimalInputFormatter();

    test('formats Indonesian decimal with comma and thousands separator', () {
      expect(_apply(formatter, '7', '7,').text, '7,');
      expect(_apply(formatter, '7,', '7,1').text, '7,1');
      expect(_apply(formatter, '7,1', '7,125').text, '7,12');
      expect(_apply(formatter, '', '1250,5').text, '1.250,5');
    });

    test('prefixes 0 when starting with comma and ignores extra commas', () {
      final leadingComma = _apply(formatter, '', ',5');
      expect(leadingComma.text, '0,5');
      expect(leadingComma.selection.baseOffset, 3);

      final extraComma = _apply(formatter, '7,1', '7,1,2');
      expect(extraComma.text, '7,12');
    });

    test('preserves cursor when editing integer part before comma', () {
      // '1.250,5' -> delete '2' -> '1.50,5' (cursor at index 2 -> 1 digit before)
      final result = _apply(
        formatter,
        '1.250,5',
        '1.50,5',
        oldCursor: 3,
        newCursor: 2,
      );
      expect(result.text, '150,5');
      expect(result.selection.baseOffset, 1);
    });
  });
}
