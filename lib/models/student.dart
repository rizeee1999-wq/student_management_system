import '../utils/exceptions.dart';
import '../utils/validators.dart';
import 'entity.dart';
import 'person.dart';

/// Represents a student enrolled at the educational institution.
class Student extends Person {
  String _studentCode;
  String _major;
  int _yearLevel;
  String _enrollmentDate;

  Student({
    required super.id,
    required String studentCode,
    required super.name,
    required super.email,
    required super.phone,
    required String major,
    required int yearLevel,
    String? enrollmentDate,
  })  : _studentCode = Validators.validateCode(studentCode, 'Student code'),
        _major = Validators.requireNonEmpty(major, 'Major'),
        _yearLevel = Validators.validateYearLevel(yearLevel),
        _enrollmentDate = enrollmentDate != null && enrollmentDate.trim().isNotEmpty
            ? Validators.validateDate(enrollmentDate, fieldName: 'Enrollment date')
            : Validators.todayIso();

  String get studentCode => _studentCode;
  set studentCode(String value) =>
      _studentCode = Validators.validateCode(value, 'Student code');

  String get major => _major;
  set major(String value) => _major = Validators.requireNonEmpty(value, 'Major');

  int get yearLevel => _yearLevel;
  set yearLevel(int value) => _yearLevel = Validators.validateYearLevel(value);

  String get enrollmentDate => _enrollmentDate;
  set enrollmentDate(String value) => _enrollmentDate =
      Validators.validateDate(value, fieldName: 'Enrollment date');

  @override
  String get entityType => 'Student';

  @override
  String get role => 'Student';

  @override
  String getSummary() =>
      '[$studentCode] $name | $major (Year $yearLevel) | $email';

  @override
  Map<String, String> getDisplayProfile() => {
        ...super.getDisplayProfile(),
        'Student Code': studentCode,
        'Major': major,
        'Year Level': 'Year $yearLevel',
        'Enrolled Since': enrollmentDate,
      };

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'studentCode': studentCode,
        'name': name,
        'email': email,
        'phone': phone,
        'major': major,
        'yearLevel': yearLevel,
        'enrollmentDate': enrollmentDate,
      };

  factory Student.fromJson(Map<String, dynamic> json) {
    try {
      return Student(
        id: Entity.readRequiredString(json, 'id'),
        studentCode: Entity.readRequiredString(json, 'studentCode'),
        name: Entity.readRequiredString(json, 'name'),
        email: Entity.readRequiredString(json, 'email'),
        phone: Entity.readRequiredString(json, 'phone'),
        major: Entity.readRequiredString(json, 'major'),
        yearLevel: Entity.readInt(json, 'yearLevel'),
        enrollmentDate: Entity.readOptionalString(json, 'enrollmentDate'),
      );
    } on AppException {
      rethrow;
    } catch (e) {
      throw JsonParsingException('Failed to parse Student JSON.', details: '$e');
    }
  }
}
