import '../utils/exceptions.dart';
import '../utils/validators.dart';
import 'entity.dart';

/// Represents an enrollment linking a [Student] to a [Course].
class Enrollment extends Entity {
  String _studentId;
  String _courseId;
  String _enrolledDate;
  String _status;

  static const Set<String> allowedStatuses = {'active', 'completed', 'dropped'};

  Enrollment({
    required super.id,
    required String studentId,
    required String courseId,
    String? enrolledDate,
    String status = 'active',
  })  : _studentId = Validators.requireNonEmpty(studentId, 'Student ID'),
        _courseId = Validators.requireNonEmpty(courseId, 'Course ID'),
        _enrolledDate = enrolledDate != null && enrolledDate.trim().isNotEmpty
            ? Validators.validateDate(enrolledDate, fieldName: 'Enrolled date')
            : Validators.todayIso(),
        _status = _validateStatus(status);

  static String _validateStatus(String value) {
    final normalized = value.trim().toLowerCase();
    if (!allowedStatuses.contains(normalized)) {
      throw ValidationException(
        'Invalid enrollment status "$value". Allowed: ${allowedStatuses.join(', ')}.',
      );
    }
    return normalized;
  }

  String get studentId => _studentId;
  set studentId(String value) =>
      _studentId = Validators.requireNonEmpty(value, 'Student ID');

  String get courseId => _courseId;
  set courseId(String value) =>
      _courseId = Validators.requireNonEmpty(value, 'Course ID');

  String get enrolledDate => _enrolledDate;
  set enrolledDate(String value) => _enrolledDate =
      Validators.validateDate(value, fieldName: 'Enrolled date');

  String get status => _status;
  set status(String value) => _status = _validateStatus(value);

  @override
  String get entityType => 'Enrollment';

  @override
  String getSummary() =>
      'Enrollment $id: Student $studentId -> Course $courseId ($status, $enrolledDate)';

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'studentId': studentId,
        'courseId': courseId,
        'enrolledDate': enrolledDate,
        'status': status,
      };

  factory Enrollment.fromJson(Map<String, dynamic> json) {
    try {
      return Enrollment(
        id: Entity.readRequiredString(json, 'id'),
        studentId: Entity.readRequiredString(json, 'studentId'),
        courseId: Entity.readRequiredString(json, 'courseId'),
        enrolledDate: Entity.readOptionalString(json, 'enrolledDate'),
        status: Entity.readOptionalString(json, 'status') ?? 'active',
      );
    } on AppException {
      rethrow;
    } catch (e) {
      throw JsonParsingException(
        'Failed to parse Enrollment JSON.',
        details: '$e',
      );
    }
  }
}
