import '../utils/exceptions.dart';
import '../utils/validators.dart';

/// Abstract base class for all identifiable domain entities in the system.
///
/// Demonstrates abstraction, encapsulation (private `_id` with validating
/// getter/setter), and polymorphism via [toJson] and [getSummary].
abstract class Entity {
  String _id;

  Entity({required String id}) : _id = id.trim() {
    if (_id.isEmpty) {
      throw ValidationException('Entity ID cannot be empty.');
    }
  }

  String get id => _id;

  set id(String value) {
    _id = Validators.requireNonEmpty(value, 'ID');
  }

  /// Human-readable type name (e.g., "Student", "Course").
  String get entityType;

  /// Converts this domain object into a JSON-serializable map.
  Map<String, dynamic> toJson();

  /// Returns a concise, polymorphic one-line description of this entity.
  String getSummary();

  /// Helper to safely read a required string field from a JSON map.
  static String readRequiredString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value == null || value.toString().trim().isEmpty) {
      throw JsonParsingException('Missing or empty required field "$key".');
    }
    return value.toString().trim();
  }

  /// Helper to safely read an optional string field from a JSON map.
  static String? readOptionalString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value == null) return null;
    final str = value.toString().trim();
    return str.isEmpty ? null : str;
  }

  /// Helper to safely read an integer field from a JSON map.
  static int readInt(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) {
      final parsed = int.tryParse(value.trim());
      if (parsed != null) return parsed;
    }
    throw JsonParsingException('Invalid integer value for field "$key".');
  }

  /// Helper to safely read an optional double field from a JSON map.
  static double? readOptionalDouble(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value == null) return null;
    if (value is num) return value.toDouble();
    if (value is String) {
      final trimmed = value.trim();
      if (trimmed.isEmpty) return null;
      final parsed = double.tryParse(trimmed);
      if (parsed != null) return parsed;
    }
    throw JsonParsingException('Invalid numeric value for field "$key".');
  }

  @override
  String toString() => getSummary();
}
