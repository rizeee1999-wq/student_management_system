import '../utils/exceptions.dart';
import '../utils/validators.dart';
import 'entity.dart';

/// Allowed attendance statuses for a course session.
enum AttendanceStatus {
  present('present', 'Present'),
  late('late', 'Late'),
  absent('absent', 'Absent'),
  excused('excused', 'Excused');

  final String value;
  final String displayName;

  const AttendanceStatus(this.value, this.displayName);

  /// Whether this status counts as attended when computing attendance %.
  bool get countsAsAttended => this == present || this == late;

  static AttendanceStatus fromString(String raw) {
    final normalized = raw.trim().toLowerCase();
    for (final status in AttendanceStatus.values) {
      if (status.value == normalized ||
          status.displayName.toLowerCase() == normalized) {
        return status;
      }
    }
    throw ValidationException(
      'Invalid attendance status "$raw". Expected: present, late, absent, or excused.',
    );
  }
}

/// Represents a single attendance entry for a student in a course on a date.
class AttendanceRecord extends Entity {
  String _studentId;
  String _courseId;
  String _date;
  AttendanceStatus _status;
  String _remarks;

  AttendanceRecord({
    required super.id,
    required String studentId,
    required String courseId,
    required String date,
    required AttendanceStatus status,
    String remarks = '',
  })  : _studentId = Validators.requireNonEmpty(studentId, 'Student ID'),
        _courseId = Validators.requireNonEmpty(courseId, 'Course ID'),
        _date = Validators.validateDate(date, fieldName: 'Attendance date'),
        _status = status,
        _remarks = remarks.trim();

  String get studentId => _studentId;
  set studentId(String value) =>
      _studentId = Validators.requireNonEmpty(value, 'Student ID');

  String get courseId => _courseId;
  set courseId(String value) =>
      _courseId = Validators.requireNonEmpty(value, 'Course ID');

  String get date => _date;
  set date(String value) =>
      _date = Validators.validateDate(value, fieldName: 'Attendance date');

  AttendanceStatus get status => _status;
  set status(AttendanceStatus value) => _status = value;

  String get remarks => _remarks;
  set remarks(String value) => _remarks = value.trim();

  @override
  String get entityType => 'AttendanceRecord';

  @override
  String getSummary() =>
      '[$date] Student $studentId | Course $courseId | ${status.displayName}'
      '${remarks.isNotEmpty ? ' ($remarks)' : ''}';

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'studentId': studentId,
        'courseId': courseId,
        'date': date,
        'status': status.value,
        'remarks': remarks,
      };

  factory AttendanceRecord.fromJson(Map<String, dynamic> json) {
    try {
      return AttendanceRecord(
        id: Entity.readRequiredString(json, 'id'),
        studentId: Entity.readRequiredString(json, 'studentId'),
        courseId: Entity.readRequiredString(json, 'courseId'),
        date: Entity.readRequiredString(json, 'date'),
        status:
            AttendanceStatus.fromString(Entity.readRequiredString(json, 'status')),
        remarks: Entity.readOptionalString(json, 'remarks') ?? '',
      );
    } on AppException {
      rethrow;
    } catch (e) {
      throw JsonParsingException(
        'Failed to parse AttendanceRecord JSON.',
        details: '$e',
      );
    }
  }
}
