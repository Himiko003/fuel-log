import 'package:flutter/services.dart';

/// Shared helper to group an integer digit string with Indonesian `.` separators.
String formatIndonesianThousands(String digits) {
  if (digits.isEmpty) return '';
  final normalized = digits.replaceFirst(RegExp(r'^0+(?=\d)'), '');
  final buffer = StringBuffer();
  final len = normalized.length;
  for (var i = 0; i < len; i++) {
    if (i > 0 && (len - i) % 3 == 0) {
      buffer.write('.');
    }
    buffer.write(normalized[i]);
  }
  return buffer.toString();
}

/// Reusable [TextInputFormatter] for Indonesian non-negative integers (e.g., `52.000`)
/// and optional prefix such as `Rp` (e.g., `Rp85.000`).
class IndonesianIntegerInputFormatter extends TextInputFormatter {
  const IndonesianIntegerInputFormatter({this.prefix = ''});

  final String prefix;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final rawText = newValue.text;
    final digits = rawText.replaceAll(RegExp(r'[^0-9]'), '');

    if (digits.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }

    final formattedNumber = formatIndonesianThousands(digits);
    final formattedText = '$prefix$formattedNumber';

    final selectionEnd = newValue.selection.extentOffset;
    if (selectionEnd < 0) {
      return TextEditingValue(
        text: formattedText,
        selection: TextSelection.collapsed(offset: formattedText.length),
      );
    }

    final boundedEnd = selectionEnd.clamp(0, rawText.length);
    final digitsBeforeCursor = rawText
        .substring(0, boundedEnd)
        .replaceAll(RegExp(r'[^0-9]'), '')
        .length;

    // Account for stripped leading zeros when computing cursor target.
    final leadingZerosStripped =
        digits.length - digits.replaceFirst(RegExp(r'^0+(?=\d)'), '').length;
    final targetDigits = (digitsBeforeCursor - leadingZerosStripped).clamp(
      0,
      formattedNumber.replaceAll('.', '').length,
    );

    final cursorOffset = _offsetAfterDigits(
      formattedText: formattedText,
      startIndex: prefix.length,
      digitCount: targetDigits,
    );

    return TextEditingValue(
      text: formattedText,
      selection: TextSelection.collapsed(offset: cursorOffset),
    );
  }

  static int _offsetAfterDigits({
    required String formattedText,
    required int startIndex,
    required int digitCount,
  }) {
    if (digitCount <= 0) return startIndex;
    var seen = 0;
    for (var i = startIndex; i < formattedText.length; i++) {
      final code = formattedText.codeUnitAt(i);
      if (code >= 48 && code <= 57) {
        seen++;
        if (seen == digitCount) {
          return i + 1;
        }
      }
    }
    return formattedText.length;
  }
}

/// Reusable [TextInputFormatter] for Indonesian Rupiah currency inputs (e.g., `Rp85.000`).
class IndonesianCurrencyInputFormatter extends IndonesianIntegerInputFormatter {
  const IndonesianCurrencyInputFormatter({super.prefix = 'Rp'});
}

/// Reusable [TextInputFormatter] for Indonesian decimal inputs (e.g., `7,1` or `1.250,5`).
class IndonesianDecimalInputFormatter extends TextInputFormatter {
  const IndonesianDecimalInputFormatter({this.maxDecimalDigits = 2});

  final int maxDecimalDigits;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final rawText = newValue.text;
    final cleaned = _sanitizeDecimalInput(rawText);

    if (cleaned.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }

    final hasComma = cleaned.contains(',');
    final parts = cleaned.split(',');
    final rawInt = parts[0];
    final formattedInt = rawInt.isEmpty
        ? '0'
        : formatIndonesianThousands(rawInt);

    final rawDec = parts.length > 1 ? parts[1] : '';
    final cappedDec = rawDec.length > maxDecimalDigits
        ? rawDec.substring(0, maxDecimalDigits)
        : rawDec;

    final formattedText = hasComma ? '$formattedInt,$cappedDec' : formattedInt;

    final selectionEnd = newValue.selection.extentOffset;
    if (selectionEnd < 0) {
      return TextEditingValue(
        text: formattedText,
        selection: TextSelection.collapsed(offset: formattedText.length),
      );
    }

    final boundedEnd = selectionEnd.clamp(0, rawText.length);
    final sigBeforeCursor =
        _countSignificantBefore(rawText.substring(0, boundedEnd)) +
        (rawInt.isEmpty ? 1 : 0);

    final cursorOffset = _offsetAfterSignificant(
      formattedText: formattedText,
      count: sigBeforeCursor,
    );

    return TextEditingValue(
      text: formattedText,
      selection: TextSelection.collapsed(offset: cursorOffset),
    );
  }

  String _sanitizeDecimalInput(String input) {
    final buffer = StringBuffer();
    var seenComma = false;
    for (var i = 0; i < input.length; i++) {
      final ch = input[i];
      if (ch.codeUnitAt(0) >= 48 && ch.codeUnitAt(0) <= 57) {
        buffer.write(ch);
      } else if (ch == ',' && !seenComma) {
        buffer.write(',');
        seenComma = true;
      }
    }
    return buffer.toString();
  }

  int _countSignificantBefore(String prefix) {
    var count = 0;
    var seenComma = false;
    for (var i = 0; i < prefix.length; i++) {
      final ch = prefix[i];
      if (ch.codeUnitAt(0) >= 48 && ch.codeUnitAt(0) <= 57) {
        count++;
      } else if (ch == ',' && !seenComma) {
        count++;
        seenComma = true;
      }
    }
    return count;
  }

  int _offsetAfterSignificant({
    required String formattedText,
    required int count,
  }) {
    if (count <= 0) return 0;
    var seen = 0;
    for (var i = 0; i < formattedText.length; i++) {
      final ch = formattedText[i];
      if ((ch.codeUnitAt(0) >= 48 && ch.codeUnitAt(0) <= 57) || ch == ',') {
        seen++;
        if (seen == count) {
          return i + 1;
        }
      }
    }
    return formattedText.length;
  }
}
