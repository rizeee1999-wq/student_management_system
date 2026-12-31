import 'dart:io';

import 'exceptions.dart';
import 'validators.dart';

/// Encapsulates all console input/output formatting, menu rendering,
/// validated prompts, tables, and delete confirmations.
class ConsoleIO {
  final String? Function() _readLineFn;
  final void Function(String) _writeFn;
  final void Function(String) _writelnFn;
  final bool _interactive;

  ConsoleIO({
    String? Function()? readLineFn,
    void Function(String)? writeFn,
    void Function(String)? writelnFn,
    bool? interactive,
  })  : _readLineFn = readLineFn ?? stdin.readLineSync,
        _writeFn = writeFn ?? stdout.write,
        _writelnFn = writelnFn ?? stdout.writeln,
        _interactive = interactive ?? stdin.hasTerminal;

  bool get isInteractive => _interactive;

  void writeln([String line = '']) => _writelnFn(line);

  void write(String text) => _writeFn(text);

  void printDivider([int width = 76, String char = '-']) {
    _writelnFn(char * width);
  }

  void printBanner(String title, {String? subtitle}) {
    const width = 76;
    _writelnFn('');
    _writelnFn('=' * width);
    _writelnFn('  $title');
    if (subtitle != null && subtitle.isNotEmpty) {
      _writelnFn('  $subtitle');
    }
    _writelnFn('=' * width);
  }

  void printSection(String title) {
    _writelnFn('');
    _writelnFn('--- $title ---');
  }

  void printSuccess(String message) => _writelnFn('[OK] $message');

  void printError(String message) => _writelnFn('[ERROR] $message');

  void printWarning(String message) => _writelnFn('[WARN] $message');

  void printInfo(String message) => _writelnFn('[INFO] $message');

  void printMenu(String title, List<String> options, {String? subtitle}) {
    printBanner(title, subtitle: subtitle);
    for (var i = 0; i < options.length; i++) {
      _writelnFn('  ${i + 1}. ${options[i]}');
    }
    _writelnFn('  0. Back / Exit');
    printDivider();
  }

  /// Renders a clean, dynamically sized ASCII table.
  void printTable(
    List<String> headers,
    List<List<String>> rows, {
    String emptyMessage = 'No records found.',
  }) {
    if (rows.isEmpty) {
      printInfo(emptyMessage);
      return;
    }

    final colCount = headers.length;
    final widths = List<int>.generate(colCount, (i) => headers[i].length);

    for (final row in rows) {
      for (var i = 0; i < colCount && i < row.length; i++) {
        final len = row[i].length;
        if (len > widths[i]) {
          widths[i] = len > 42 ? 42 : len;
        }
      }
    }

    String formatRow(List<String> cells) {
      final buffer = StringBuffer('|');
      for (var i = 0; i < colCount; i++) {
        final raw = i < cells.length ? cells[i] : '';
        final truncated = raw.length > widths[i]
            ? '${raw.substring(0, widths[i] - 3)}...'
            : raw;
        buffer.write(' ${truncated.padRight(widths[i])} |');
      }
      return buffer.toString();
    }

    final separator = StringBuffer('+');
    for (final w in widths) {
      separator.write('${'-' * (w + 2)}+');
    }

    _writelnFn(separator.toString());
    _writelnFn(formatRow(headers));
    _writelnFn(separator.toString());
    for (final row in rows) {
      _writelnFn(formatRow(row));
    }
    _writelnFn(separator.toString());
  }

  /// Renders a formatted key-value card for individual profiles and summaries.
  void printKeyValueBox(String title, Map<String, String> fields) {
    final maxKeyLen = fields.keys.fold<int>(
      0,
      (prev, k) => k.length > prev ? k.length : prev,
    );
    _writelnFn('');
    _writelnFn('┌─ $title');
    for (final entry in fields.entries) {
      _writelnFn('│  ${entry.key.padRight(maxKeyLen)} : ${entry.value}');
    }
    _writelnFn('└${'─' * 74}');
  }

  /// Reads a raw line from input. Returns null if EOF is reached.
  String? readRawLine(String prompt) {
    _writeFn('$prompt: ');
    return _readLineFn();
  }

  /// Reads a menu choice between [min] and [max] (inclusive).
  /// Returns [min] (typically 0 for Back/Exit) if EOF is reached.
  int readMenuChoice(int min, int max, {String prompt = 'Select an option'}) {
    while (true) {
      final raw = readRawLine('$prompt ($min-$max)');
      if (raw == null) {
        _writelnFn('');
        return min;
      }
      try {
        return Validators.parseIntInRange(
          raw,
          fieldName: 'Menu selection',
          min: min,
          max: max,
        );
      } on ValidationException catch (e) {
        printError(e.message);
      }
    }
  }

  /// Reads a required string validated by [validator] (or non-empty by default).
  String readRequiredString(
    String prompt, {
    String? fieldName,
    String Function(String)? validator,
  }) {
    final effectiveName = fieldName ?? prompt;
    while (true) {
      final raw = readRawLine(prompt);
      if (raw == null) {
        throw ValidationException('Input cancelled (end of input).');
      }
      try {
        final trimmed = Validators.requireNonEmpty(raw, effectiveName);
        return validator != null ? validator(trimmed) : trimmed;
      } on ValidationException catch (e) {
        printError(e.message);
      }
    }
  }

  /// Reads an optional string; pressing Enter returns [currentValue] (or '').
  String readOptionalString(
    String prompt, {
    String currentValue = '',
    String Function(String)? validator,
  }) {
    final hint = currentValue.isNotEmpty ? ' [$currentValue]' : ' (optional)';
    while (true) {
      final raw = readRawLine('$prompt$hint');
      if (raw == null) {
        return currentValue;
      }
      final trimmed = raw.trim();
      if (trimmed.isEmpty) {
        return currentValue;
      }
      try {
        return validator != null ? validator(trimmed) : trimmed;
      } on ValidationException catch (e) {
        printError(e.message);
      }
    }
  }

  /// Reads a password. Disables echo when running in an interactive TTY.
  String readPassword(String prompt) {
    while (true) {
      _writeFn('$prompt: ');
      String? raw;
      if (_interactive && identical(_readLineFn, stdin.readLineSync)) {
        try {
          stdin.echoMode = false;
          raw = stdin.readLineSync();
        } finally {
          stdin.echoMode = true;
          _writelnFn('');
        }
      } else {
        raw = _readLineFn();
      }
      if (raw == null) {
        throw ValidationException('Input cancelled (end of input).');
      }
      if (raw.trim().isEmpty) {
        printError('Password cannot be empty.');
        continue;
      }
      return raw.trim();
    }
  }

  int readInt(
    String prompt, {
    int? min,
    int? max,
    int? defaultValue,
  }) {
    final hint = defaultValue != null ? ' [$defaultValue]' : '';
    while (true) {
      final raw = readRawLine('$prompt$hint');
      if (raw == null) {
        if (defaultValue != null) return defaultValue;
        throw ValidationException('Input cancelled (end of input).');
      }
      if (raw.trim().isEmpty && defaultValue != null) {
        return defaultValue;
      }
      try {
        return Validators.parseIntInRange(
          raw,
          fieldName: prompt,
          min: min,
          max: max,
        );
      } on ValidationException catch (e) {
        printError(e.message);
      }
    }
  }

  double readDouble(
    String prompt, {
    double? min,
    double? max,
    double? defaultValue,
  }) {
    final hint = defaultValue != null ? ' [$defaultValue]' : '';
    while (true) {
      final raw = readRawLine('$prompt$hint');
      if (raw == null) {
        if (defaultValue != null) return defaultValue;
        throw ValidationException('Input cancelled (end of input).');
      }
      if (raw.trim().isEmpty && defaultValue != null) {
        return defaultValue;
      }
      try {
        return Validators.parseDoubleInRange(
          raw,
          fieldName: prompt,
          min: min,
          max: max,
        );
      } on ValidationException catch (e) {
        printError(e.message);
      }
    }
  }

  String readDate(String prompt, {String? defaultValue}) {
    final effectiveDefault = defaultValue ?? Validators.todayIso();
    while (true) {
      final raw = readRawLine('$prompt (YYYY-MM-DD) [$effectiveDefault]');
      if (raw == null) {
        return effectiveDefault;
      }
      final trimmed = raw.trim();
      if (trimmed.isEmpty) {
        return effectiveDefault;
      }
      try {
        return Validators.validateDate(trimmed, fieldName: prompt);
      } on ValidationException catch (e) {
        printError(e.message);
      }
    }
  }

  /// Confirmation dialog before important operations such as delete.
  bool confirm(String prompt, {bool defaultYes = false}) {
    final suffix = defaultYes ? '(Y/n)' : '(y/N)';
    while (true) {
      final raw = readRawLine('$prompt $suffix');
      if (raw == null) return false;
      final normalized = raw.trim().toLowerCase();
      if (normalized.isEmpty) return defaultYes;
      if (normalized == 'y' || normalized == 'yes') return true;
      if (normalized == 'n' || normalized == 'no') return false;
      printError('Please answer "y" (yes) or "n" (no).');
    }
  }

  void pause([String message = 'Press Enter to continue...']) {
    if (!_interactive) return;
    _writeFn('\n$message');
    _readLineFn();
  }
}
