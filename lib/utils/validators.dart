import 'exceptions.dart';

/// Centralized input and business-rule validators used across models,
/// services, console screens, and the REST API server.
class Validators {
  static final RegExp _emailRegex =
      RegExp(r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$');
  static final RegExp _phoneRegex = RegExp(r'^[0-9+\-\s()]{7,20}$');
  static final RegExp _codeRegex = RegExp(r'^[A-Za-z0-9_-]{2,20}$');
  static final RegExp _dateRegex = RegExp(r'^\d{4}-\d{2}-\d{2}$');
  static final RegExp _usernameRegex = RegExp(r'^[A-Za-z0-9_.-]{3,30}$');

  static String requireNonEmpty(String value, String fieldName) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      throw ValidationException('$fieldName cannot be empty.');
    }
    return trimmed;
  }

  static String validateEmail(String value) {
    final trimmed = requireNonEmpty(value, 'Email');
    if (!_emailRegex.hasMatch(trimmed)) {
      throw ValidationException(
        'Invalid email format: "$trimmed". Expected e.g. user@school.edu.',
      );
    }
    return trimmed.toLowerCase();
  }

  static String validatePhone(String value) {
    final trimmed = requireNonEmpty(value, 'Phone number');
    if (!_phoneRegex.hasMatch(trimmed)) {
      throw ValidationException(
        'Invalid phone number: "$trimmed". Use 7-20 digits or +, -, (), spaces.',
      );
    }
    return trimmed;
  }

  static String validateCode(String value, String fieldName) {
    final trimmed = requireNonEmpty(value, fieldName).toUpperCase();
    if (!_codeRegex.hasMatch(trimmed)) {
      throw ValidationException(
        '$fieldName must be 2-20 characters using letters, digits, "-" or "_".',
      );
    }
    return trimmed;
  }

  static String validateUsername(String value) {
    final trimmed = requireNonEmpty(value, 'Username');
    if (!_usernameRegex.hasMatch(trimmed)) {
      throw ValidationException(
        'Username must be 3-30 characters using letters, digits, ".", "_", or "-".',
      );
    }
    return trimmed.toLowerCase();
  }

  static String validateDate(String value, {String fieldName = 'Date'}) {
    final trimmed = requireNonEmpty(value, fieldName);
    if (!_dateRegex.hasMatch(trimmed)) {
      throw ValidationException(
        '$fieldName must be in YYYY-MM-DD format (e.g. 2026-09-15).',
      );
    }
    final parts = trimmed.split('-');
    final year = int.parse(parts[0]);
    final month = int.parse(parts[1]);
    final day = int.parse(parts[2]);
    final parsed = DateTime(year, month, day);
    if (parsed.year != year || parsed.month != month || parsed.day != day) {
      throw ValidationException('$fieldName is not a valid calendar date.');
    }
    return trimmed;
  }

  static int validateCredits(int value) {
    if (value < 1 || value > 6) {
      throw ValidationException('Course credits must be between 1 and 6.');
    }
    return value;
  }

  static int validateYearLevel(int value) {
    if (value < 1 || value > 6) {
      throw ValidationException('Year level must be between 1 and 6.');
    }
    return value;
  }

  static double validateScore(
    double value, {
    String fieldName = 'Score',
    double min = 0.0,
    double max = 100.0,
  }) {
    if (value.isNaN || value.isInfinite || value < min || value > max) {
      throw ValidationException(
        '$fieldName must be a number between $min and $max.',
      );
    }
    return double.parse(value.toStringAsFixed(2));
  }

  static int parseIntInRange(
    String raw, {
    required String fieldName,
    int? min,
    int? max,
  }) {
    final trimmed = requireNonEmpty(raw, fieldName);
    final value = int.tryParse(trimmed);
    if (value == null) {
      throw ValidationException('$fieldName must be a valid whole number.');
    }
    if (min != null && value < min) {
      throw ValidationException('$fieldName must be at least $min.');
    }
    if (max != null && value > max) {
      throw ValidationException('$fieldName must be at most $max.');
    }
    return value;
  }

  static double parseDoubleInRange(
    String raw, {
    required String fieldName,
    double? min,
    double? max,
  }) {
    final trimmed = requireNonEmpty(raw, fieldName);
    final value = double.tryParse(trimmed);
    if (value == null || value.isNaN || value.isInfinite) {
      throw ValidationException('$fieldName must be a valid number.');
    }
    if (min != null && value < min) {
      throw ValidationException('$fieldName must be at least $min.');
    }
    if (max != null && value > max) {
      throw ValidationException('$fieldName must be at most $max.');
    }
    return value;
  }

  static String todayIso() {
    final now = DateTime.now();
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
}
