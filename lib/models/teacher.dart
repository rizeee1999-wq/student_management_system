import '../utils/exceptions.dart';
import '../utils/validators.dart';
import 'entity.dart';
import 'person.dart';

/// Represents a faculty member / teacher who can be assigned to courses.
class Teacher extends Person {
  String _employeeCode;
  String _department;
  String _specialization;

  Teacher({
    required super.id,
    required String employeeCode,
    required super.name,
    required super.email,
    required super.phone,
    required String department,
    required String specialization,
  })  : _employeeCode = Validators.validateCode(employeeCode, 'Employee code'),
        _department = Validators.requireNonEmpty(department, 'Department'),
        _specialization =
            Validators.requireNonEmpty(specialization, 'Specialization');

  String get employeeCode => _employeeCode;
  set employeeCode(String value) =>
      _employeeCode = Validators.validateCode(value, 'Employee code');

  String get department => _department;
  set department(String value) =>
      _department = Validators.requireNonEmpty(value, 'Department');

  String get specialization => _specialization;
  set specialization(String value) =>
      _specialization = Validators.requireNonEmpty(value, 'Specialization');

  @override
  String get entityType => 'Teacher';

  @override
  String get role => 'Teacher';

  @override
  String getSummary() =>
      '[$employeeCode] $name | $department ($specialization) | $email';

  @override
  Map<String, String> getDisplayProfile() => {
        ...super.getDisplayProfile(),
        'Employee Code': employeeCode,
        'Department': department,
        'Specialization': specialization,
      };

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'employeeCode': employeeCode,
        'name': name,
        'email': email,
        'phone': phone,
        'department': department,
        'specialization': specialization,
      };

  factory Teacher.fromJson(Map<String, dynamic> json) {
    try {
      return Teacher(
        id: Entity.readRequiredString(json, 'id'),
        employeeCode: Entity.readRequiredString(json, 'employeeCode'),
        name: Entity.readRequiredString(json, 'name'),
        email: Entity.readRequiredString(json, 'email'),
        phone: Entity.readRequiredString(json, 'phone'),
        department: Entity.readRequiredString(json, 'department'),
        specialization: Entity.readRequiredString(json, 'specialization'),
      );
    } on AppException {
      rethrow;
    } catch (e) {
      throw JsonParsingException('Failed to parse Teacher JSON.', details: '$e');
    }
  }
}
