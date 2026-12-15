/// Domain validation helpers for FuelLog entities.
abstract final class AppValidators {
  static String? validateRequiredText(String? value, String fieldName) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName wajib diisi';
    }
    return null;
  }

  static String? validateNonNegativeInt(int? value, String fieldName) {
    if (value == null || value < 0) {
      return '$fieldName tidak boleh negatif';
    }
    return null;
  }

  static String? validatePositiveDouble(double? value, String fieldName) {
    if (value == null || !value.isFinite || value <= 0) {
      return '$fieldName harus lebih dari 0';
    }
    return null;
  }

  static String? validateNonNegativeDouble(double? value, String fieldName) {
    if (value == null || !value.isFinite || value < 0) {
      return '$fieldName tidak boleh negatif';
    }
    return null;
  }

  static String? validateTransactionDate(DateTime? date, String fieldName) {
    if (date == null) {
      return '$fieldName wajib diisi';
    }
    return null;
  }
}
